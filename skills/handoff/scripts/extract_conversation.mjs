#!/usr/bin/env node
/**
 * Extract clean conversation history from a Claude Code session JSONL.
 *
 * Output modes:
 *   --format text   Clean conversation as readable text (for subagent)
 *   --format html   Self-contained HTML with timeline visualization (for preview)
 *   --format json   Structured event array (for programmatic use)
 *
 * Usage: node extract_conversation.mjs <session.jsonl> [--start-turn N] [--format text|html|json] [--output out.ext]
 */

import { readFile, writeFile, mkdir } from "node:fs/promises";
import { dirname, basename } from "node:path";
import { extractSkillAction, isPureNoise, extractTextContent } from "./shared.mjs";

// ---- JSONL parsing ----

function parseJsonl(content) {
  const messages = [];
  for (const line of content.split("\n")) {
    if (!line.trim()) continue;
    try { messages.push(JSON.parse(line)); } catch { /* skip */ }
  }
  return messages;
}

// ---- Message normalization ----

/**
 * Normalize a message's content into an array of typed blocks.
 * Each block: { type: "text"|"thinking"|"tool_use"|"tool_result", ... }
 */
function normalizeContent(msg) {
  const blocks = [];
  const content = msg.message?.content;
  if (!content) return blocks;

  if (typeof content === "string") {
    blocks.push({ type: "text", text: content });
    return blocks;
  }

  if (Array.isArray(content)) {
    for (const part of content) {
      if (typeof part === "string") {
        blocks.push({ type: "text", text: part });
      } else if (part.type === "text") {
        blocks.push({ type: "text", text: part.text || "" });
      } else if (part.type === "thinking") {
        blocks.push({ type: "thinking", text: part.thinking || "" });
      } else if (part.type === "tool_use") {
        blocks.push({
          type: "tool_use",
          id: part.id || "",
          name: part.name || "unknown",
          input: part.input || {},
        });
      } else if (part.type === "tool_result") {
        let resultText = "";
        const rc = part.content;
        if (typeof rc === "string") {
          resultText = rc;
        } else if (Array.isArray(rc)) {
          resultText = rc.map((p) => (typeof p === "string" ? p : p.text || "")).join("\n");
        }
        blocks.push({
          type: "tool_result",
          tool_use_id: part.tool_use_id || "",
          text: resultText,
          is_error: part.is_error || false,
        });
      }
    }
  }
  return blocks;
}

// ---- Event extraction ----

function extractEvents(messages, startTurn = 0) {
  const events = [];
  let turnIndex = 0;
  let lastUserTs = null;

  for (const msg of messages) {
    const ts = msg.timestamp || lastUserTs;
    const type = msg.type;

    if (type === "user") {
      turnIndex++;
      lastUserTs = ts;
      const text = extractTextContent(msg.message?.content);
      if (text.trim() && !isPureNoise(text)) {
        // Skill invocations: condense to just command + arguments
        const skillAction = extractSkillAction(text);
        events.push({
          turn: turnIndex,
          type: "user_text",
          content: skillAction !== null ? skillAction : text,
          timestamp: ts,
        });
      }
      continue;
    }

    if (type === "assistant") {
      const blocks = normalizeContent(msg);
      for (const block of blocks) {
        events.push({
          turn: turnIndex,
          type: block.type,
          content: block.text || "",
          tool_name: block.name,
          tool_input: block.input,
          tool_use_id: block.tool_use_id,
          is_error: block.is_error,
        });
      }
      continue;
    }

    // Skip system/metadata messages
  }

  // Filter by start turn if specified
  if (startTurn > 0) {
    return events.filter((ev) => ev.turn >= startTurn);
  }
  return events;
}

// ---- Formatters ----

function fmtTs(ts) {
  if (!ts) return "";
  try { return new Date(ts).toLocaleTimeString("zh-CN", { hour: "2-digit", minute: "2-digit" }); }
  catch { return ""; }
}

/**
 * Code-related tools whose results should be kept longer for subagent context.
 */
const CODE_TOOLS = /^(Read|Edit|Write|NotebookEdit|Bash|Agent)$/;
const CODE_TOOL_NAMES = /^(Read|Edit|Write|NotebookEdit)$/;
const CODE_OUTPUT_INDICATORS = /(^```|function\s|class\s|def\s|import\s+(?:\{|from)|export\s|const\s+\w+\s*[:=]|interface\s|type\s+\w+\s*=|=>\s*\{|async\s+function|let\s+\w+\s*=|var\s+\w+\s*=|return\s+\(|\.then\(|\.catch\(|Promise\.|require\()/;

function formatText(events, meta) {
  const lines = [];
  lines.push(`=== 会话对话历史 ===`);
  lines.push(`会话ID: ${meta.sessionId}`);
  lines.push(`消息数: ${meta.messageCount}`);
  lines.push(`时间范围: ${meta.startedAt}`);
  lines.push("");

  for (const ev of events) {
    const time = fmtTs(ev.timestamp);
    const prefix = `[${ev.turn}] ${time}`;

    switch (ev.type) {
      case "user_text":
        lines.push(`--- ${prefix} 用户 ---`);
        lines.push(ev.content);
        lines.push("");
        break;

      case "text":
        lines.push(`--- ${prefix} Claude ---`);
        lines.push(ev.content);
        lines.push("");
        break;

      case "thinking":
        lines.push(`--- ${prefix} 思考 ---`);
        // 思考过程截断：保留头部推理 + 尾部决策结论（对 CC 更有价值）
        if (ev.content.length > 1500) {
          const head = ev.content.slice(0, 1000);
          const tail = ev.content.slice(-500);
          lines.push(head + `\n... [中间 ${ev.content.length - 1500} 字符已省略] ...\n` + tail);
        } else {
          lines.push(ev.content);
        }
        lines.push("");
        break;

      case "tool_use":
        lines.push(`--- ${prefix} 工具调用 ---`);
        const args = typeof ev.tool_input === "object"
          ? JSON.stringify(ev.tool_input, null, 2)
          : String(ev.tool_input || "");
        lines.push(`  ${ev.tool_name}`);
        if (args && args !== "{}") {
          // 代码编辑类工具保留完整参数（含 before/after 代码），其他截断
          const argLimit = CODE_TOOL_NAMES.test(ev.tool_name) ? 20000 : 2000;
          const shortArgs = args.length > argLimit
            ? args.slice(0, argLimit) + "\n  ... [参数已截断]"
            : args;
          lines.push(shortArgs.split("\n").map((l) => "  " + l).join("\n"));
        }
        lines.push("");
        break;

      case "tool_result":
        if (ev.is_error) {
          lines.push(`--- ${prefix} 工具错误 ---`);
        } else {
          lines.push(`--- ${prefix} 工具结果 ---`);
        }
        let out = ev.content || "";
        // 代码文件读取结果保留更多内容，确保 subagent 能看到 before 代码
        const isCodeResult = CODE_OUTPUT_INDICATORS.test(out);
        const outLimit = isCodeResult ? 20000 : 3000;
        if (out.length > outLimit) {
          out = out.slice(0, outLimit) + `\n... [输出共 ${out.length} 字符，已截断]`;
        }
        lines.push(out);
        lines.push("");
        break;
    }
  }
  return lines.join("\n");
}

function formatJson(events, meta) {
  return JSON.stringify({ meta, events }, null, 2);
}

function formatHtml(events, meta) {
  const eventsJson = JSON.stringify(events);
  const shortId = meta.sessionId.slice(0, 8);
  const title = `会话 ${shortId} — ${meta.startedAt}`;

  return `<!DOCTYPE html>
<html lang="zh-CN">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>Handoff 预览 - ${escapeHtml(shortId)}</title>
<style>
:root {
  --primary: #1e3a5f;
  --primary-light: #2d5a87;
  --gray-50: #f9fafb;
  --gray-100: #f3f4f6;
  --gray-200: #e5e7eb;
  --gray-300: #d1d5db;
  --gray-400: #9ca3af;
  --gray-500: #6b7280;
  --gray-600: #4b5563;
  --gray-700: #374151;
  --gray-800: #1f2937;
  --shadow-sm: 0 1px 2px 0 rgba(0,0,0,0.05);
  --shadow: 0 1px 3px 0 rgba(0,0,0,0.1),0 1px 2px -1px rgba(0,0,0,0.1);
  --shadow-md: 0 4px 6px -1px rgba(0,0,0,0.1),0 2px 4px -2px rgba(0,0,0,0.1);
  --radius: 8px;
}
*{box-sizing:border-box;margin:0;padding:0}
body{
  font-family:-apple-system,BlinkMacSystemFont,"Segoe UI",Roboto,"Helvetica Neue",Arial,sans-serif;
  background:var(--gray-100);color:var(--gray-800);line-height:1.6;min-height:100vh;
}

/* header */
.header{
  background:var(--primary);color:white;padding:16px 24px;
  box-shadow:var(--shadow-md);position:sticky;top:0;z-index:100;
  display:flex;align-items:center;justify-content:space-between;
}
.header-left{display:flex;align-items:center;gap:12px}
.header-icon{
  width:32px;height:32px;background:rgba(255,255,255,0.15);
  border-radius:6px;display:flex;align-items:center;justify-content:center;font-size:16px;
}
.header-title{font-size:18px;font-weight:600}
.header-meta{font-size:12px;color:rgba(255,255,255,0.7)}
.header-badge{
  font-size:11px;background:rgba(255,255,255,0.15);padding:3px 10px;border-radius:4px;font-family:monospace;
}

/* container */
.container{max-width:1000px;margin:0 auto;padding:24px}

/* card */
.card{
  background:white;border-radius:12px;box-shadow:var(--shadow);overflow:hidden;
}
.card-header{
  padding:14px 20px;border-bottom:1px solid var(--gray-200);
  display:flex;align-items:center;justify-content:space-between;
}
.card-title{font-size:15px;font-weight:600;color:var(--gray-800)}
.card-stats{font-size:12px;color:var(--gray-500)}

/* event item */
.event-item{padding:12px 20px;border-bottom:1px solid var(--gray-50)}
.event-item:last-child{border-bottom:none}
.event-meta{
  font-size:10px;color:var(--gray-400);margin-bottom:4px;
  display:flex;align-items:center;gap:8px;
}
.event-badge{
  display:inline-block;font-size:10px;font-weight:600;padding:1px 6px;
  border-radius:3px;text-transform:uppercase;letter-spacing:0.5px;
}
.badge-user{background:#dbeafe;color:#1e40af}
.badge-assistant{background:#d1fae5;color:#065f46}
.badge-thinking{background:#fef3c7;color:#92400e}
.badge-tool-call{background:#ede9fe;color:#5b21b6}
.badge-tool-result{background:#fce7f3;color:#9d174d}
.badge-tool-error{background:#fee2e2;color:#991b1b}

/* content */
.event-content{font-size:14px;white-space:pre-wrap;word-break:break-word}
.event-user{color:var(--gray-800)}
.event-assistant{color:var(--gray-700);background:var(--gray-50);border-radius:var(--radius);padding:10px 14px}
.event-thinking{
  color:var(--gray-500);font-size:12px;font-style:italic;
  background:#fffbeb;border-left:3px solid #f59e0b;
  padding:8px 12px;border-radius:0 var(--radius) var(--radius) 0;
  max-height:120px;overflow-y:auto;cursor:pointer;
}
.event-thinking.expanded{max-height:none}

/* tool call */
.tool-call-header{
  display:flex;align-items:center;gap:8px;cursor:pointer;
  background:#f5f3ff;border:1px solid #e9d5ff;border-radius:var(--radius);padding:8px 12px;
}
.tool-call-header:hover{background:#ede9fe}
.tool-call-icon{
  width:20px;height:20px;border-radius:4px;
  background:#7c3aed;color:white;display:flex;align-items:center;justify-content:center;
  font-size:10px;font-weight:700;flex-shrink:0;
}
.tool-call-name{font-weight:600;color:#5b21b6;font-size:13px}
.tool-call-hint{font-size:10px;color:var(--gray-400);margin-left:auto}
.tool-call-args{
  display:none;margin-top:8px;
  background:#1e1e2e;color:#cdd6f4;font-family:"SF Mono",Monaco,Menlo,monospace;font-size:12px;
  padding:10px 14px;border-radius:var(--radius);
  white-space:pre-wrap;word-break:break-all;max-height:300px;overflow-y:auto;
}
.tool-call-args.open{display:block}

/* tool result */
.tool-result-box{
  background:#fdf2f8;border:1px solid #fbcfe8;border-radius:var(--radius);
  padding:8px 12px;font-family:"SF Mono",Monaco,Menlo,monospace;font-size:12px;
  color:var(--gray-600);white-space:pre-wrap;word-break:break-all;max-height:200px;overflow-y:auto;
}
.tool-result-error{background:#fef2f2;border-color:#fecaca;color:#991b1b}

/* turn separator */
.turn-separator{
  height:2px;background:linear-gradient(to right,transparent,var(--gray-300),transparent);
  margin:8px 20px;
}

/* empty state */
.empty-state{text-align:center;padding:60px 20px;color:var(--gray-400)}
.empty-state-text{font-size:14px}
</style>
</head>
<body>
<div class="header">
  <div class="header-left">
    <div class="header-icon">&#9997;</div>
    <div>
      <div class="header-title">Handoff 预览 — 会话 ${escapeHtml(shortId)}...</div>
      <div class="header-meta">${escapeHtml(meta.startedAt)}</div>
    </div>
  </div>
  <div class="header-badge">${meta.messageCount} msgs</div>
</div>

<div class="container">
  <div class="card">
    <div class="card-header">
      <div class="card-title">对话时间线</div>
      <div class="card-stats">${events.length} 个事件</div>
    </div>
    <div class="card-body"></div>
  </div>
</div>

<script>
var events = ${eventsJson};
var body = document.querySelector('.card-body');

function esc(s) {
  var d = document.createElement('div');
  d.textContent = s;
  return d.innerHTML;
}

function fmtTime(ts) {
  if (!ts) return '';
  try { return new Date(ts).toLocaleTimeString('zh-CN',{hour:'2-digit',minute:'2-digit'}); }
  catch { return ''; }
}

function renderBadge(ev) {
  switch (ev.type) {
    case 'user_text':    return '<span class="event-badge badge-user">用户</span>';
    case 'text':         return '<span class="event-badge badge-assistant">Claude</span>';
    case 'thinking':     return '<span class="event-badge badge-thinking">思考</span>';
    case 'tool_use':     return '<span class="event-badge badge-tool-call">工具调用</span>';
    case 'tool_result':
      return ev.is_error
        ? '<span class="event-badge badge-tool-error">工具错误</span>'
        : '<span class="event-badge badge-tool-result">工具结果</span>';
    default: return '';
  }
}

var prevType = '';
for (var i = 0; i < events.length; i++) {
  var ev = events[i];
  if (ev.type === 'user_text' && i > 0 && prevType !== '') {
    body.innerHTML += '<div class="turn-separator"></div>';
  }
  prevType = ev.type;

  var html = '<div class="event-item">';
  html += '<div class="event-meta">' + fmtTime(ev.timestamp) + renderBadge(ev) + '</div>';

  switch (ev.type) {
    case 'user_text':
      html += '<div class="event-content event-user">' + esc(ev.content) + '</div>';
      break;
    case 'text':
      html += '<div class="event-content event-assistant">' + esc(ev.content) + '</div>';
      break;
    case 'thinking':
      html += '<div class="event-thinking" data-action="toggle-think">' + esc(ev.content) + '</div>';
      break;
    case 'tool_use': {
      var name = ev.tool_name || 'Unknown';
      var inp = typeof ev.tool_input === 'object' ? JSON.stringify(ev.tool_input,null,2) : String(ev.tool_input || '');
      html += '<div class="tool-call-header" data-action="toggle-tool">';
      html += '<div class="tool-call-icon">&#9881;</div>';
      html += '<div class="tool-call-name">' + esc(name) + '</div>';
      html += '<div class="tool-call-hint">点击查看参数</div>';
      html += '</div>';
      html += '<div class="tool-call-args">' + esc(inp) + '</div>';
      break;
    }
    case 'tool_result': {
      var cls = ev.is_error ? 'tool-result-box tool-result-error' : 'tool-result-box';
      html += '<div class="' + cls + '">' + esc(ev.content || '(空)') + '</div>';
      break;
    }
    default:
      html += '<div class="event-content">' + esc(ev.content || '') + '</div>';
  }

  html += '</div>';
  body.innerHTML += html;
}

// Event delegation — no inline onclick, no escaping issues
body.addEventListener('click', function(e) {
  var target = e.target;

  // Toggle thinking expansion
  if (target.classList.contains('event-thinking') || target.closest('[data-action="toggle-think"]')) {
    var el = target.classList.contains('event-thinking') ? target : target.closest('.event-thinking');
    el.classList.toggle('expanded');
    return;
  }

  // Toggle tool call args
  var header = target.closest('.tool-call-header');
  if (header) {
    var args = header.nextElementSibling;
    if (args && args.classList.contains('tool-call-args')) {
      args.classList.toggle('open');
    }
    return;
  }
});
</script>
</body>
</html>`;
}

function escapeHtml(s) {
  return s.replace(/&/g, "&amp;")
          .replace(/</g, "&lt;")
          .replace(/>/g, "&gt;")
          .replace(/"/g, "&quot;");
}

// ---- main ----

async function main() {
  const args = process.argv.slice(2);
  const jsonlPath = args[0];
  if (!jsonlPath) {
    console.error("Usage: node extract_conversation.mjs <session.jsonl> [--start-turn N] [--format text|html|json] [--output out.ext]");
    process.exit(1);
  }

  const formatIdx = args.indexOf("--format");
  const format = formatIdx >= 0 ? args[formatIdx + 1] : "text";
  const outIdx = args.indexOf("--output");
  const outPath = outIdx >= 0 ? args[outIdx + 1] : null;
  const startIdx = args.indexOf("--start-turn");
  const startTurn = startIdx >= 0 ? parseInt(args[startIdx + 1], 10) || 0 : 0;

  // Read and parse
  let raw;
  try {
    raw = await readFile(jsonlPath, "utf-8");
  } catch (err) {
    console.error(`读取会话文件失败: ${err.message}`);
    process.exit(1);
  }

  const messages = parseJsonl(raw);
  let sessionId = basename(jsonlPath).replace(/\.jsonl$/, "");
  for (const msg of messages) {
    if (msg.sessionId) { sessionId = msg.sessionId; break; }
  }

  const events = extractEvents(messages, startTurn);
  const meta = {
    sessionId,
    messageCount: messages.length,
    eventCount: events.length,
    startedAt: events.length > 0 ? new Date(events[0].timestamp).toLocaleString("zh-CN") : "unknown",
  };

  // Format
  let output;
  switch (format) {
    case "html":
      output = formatHtml(events, meta);
      break;
    case "json":
      output = formatJson(events, meta);
      break;
    case "text":
    default:
      output = formatText(events, meta);
      break;
  }

  if (outPath) {
    await mkdir(dirname(outPath), { recursive: true });
    await writeFile(outPath, output, "utf-8");
    console.error(`已写入: ${outPath}`);
  } else {
    console.log(output);
  }
}

main();