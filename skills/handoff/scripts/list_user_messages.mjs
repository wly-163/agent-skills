#!/usr/bin/env node
/**
 * List all user messages from a session JSONL.
 * Output: JSON array of {index, turn, time, preview}.
 *
 * `index` is a sequential display number (1, 2, 3...) shown to the user.
 * `turn` is the raw turn number in the JSONL, used by --start-turn in
 * extract_conversation.mjs.
 *
 * Usage: node list_user_messages.mjs <session.jsonl>
 */
import { readFile } from "node:fs/promises";
import { extractSkillAction, isPureNoise, extractTextContent } from "./shared.mjs";

function fmtTime(ts) {
  if (!ts) return "";
  try { return new Date(ts).toLocaleTimeString("zh-CN", { hour: "2-digit", minute: "2-digit" }); }
  catch { return ""; }
}

async function main() {
  const jsonlPath = process.argv[2];
  if (!jsonlPath) {
    console.error("Usage: node list_user_messages.mjs <session.jsonl>");
    process.exit(1);
  }

  let raw;
  try {
    raw = await readFile(jsonlPath, "utf-8");
  } catch (err) {
    console.error(`读取文件失败: ${err.message}`);
    process.exit(1);
  }

  const messages = [];
  let turn = 0;
  let index = 0;
  let lastTs = null;

  for (const line of raw.split("\n")) {
    if (!line.trim()) continue;
    let msg;
    try { msg = JSON.parse(line); } catch { continue; }

    if (msg.timestamp) lastTs = msg.timestamp;

    if (msg.type === "user") {
      turn++;
      const text = extractTextContent(msg.message?.content);
      if (!text.trim() || isPureNoise(text)) continue;

      index++;

      // Skill invocations: extract real user input from polluted message
      const skillAction = extractSkillAction(text);
      messages.push({
        index,
        turn,
        time: fmtTime(msg.timestamp || lastTs),
        preview: skillAction !== null ? skillAction : text.slice(0, 150).replace(/\n/g, " "),
      });
    }
  }

  console.log(JSON.stringify(messages, null, 2));
}

main();