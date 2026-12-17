#!/usr/bin/env node
/**
 * List all Claude Code sessions for a given project directory.
 *
 * Reads directly from ~/.claude/projects/<encoded-cwd>/*.jsonl — the
 * canonical session storage. No dependency on ~/.claude/sessions/ metadata.
 *
 * Usage: node list_sessions.mjs [project-dir]
 */
import { readdir, readFile, stat } from "node:fs/promises";
import { join } from "node:path";
import { homedir } from "node:os";
import { cwd, env } from "node:process";

const PROJECTS_DIR = join(homedir(), ".claude", "projects");
const CURRENT_SESSION_ID = env.CLAUDE_CODE_SESSION_ID || "";

// ---- helpers ----

function encodeProjectPath(dir) {
  return dir.replace(/\//g, "-");
}

function formatTimestamp(tsMs) {
  if (!tsMs) return "unknown";
  try {
    const dt = new Date(tsMs);
    const y = dt.getFullYear();
    const mo = String(dt.getMonth() + 1).padStart(2, "0");
    const d = String(dt.getDate()).padStart(2, "0");
    const h = String(dt.getHours()).padStart(2, "0");
    const mi = String(dt.getMinutes()).padStart(2, "0");
    return `${y}-${mo}-${d} ${h}:${mi}`;
  } catch {
    return String(tsMs);
  }
}

function isSlashCommandNoise(text) {
  return /^<command-message>/.test(text)
      || /^<command-name>/.test(text)
      || /^<local-command-caveat>/.test(text);
}

// ---- data extraction ----

async function extractMetaFromJsonl(jsonlPath) {
  const previews = [];
  let sessionId = "";
  let firstMsgTs = null;

  try {
    const content = await readFile(jsonlPath, "utf-8");
    const lines = content.split("\n");

    for (const line of lines) {
      if (!line.trim()) continue;
      let msg;
      try { msg = JSON.parse(line); } catch { continue; }

      // Capture session ID from the first message that has one
      if (!sessionId && msg.sessionId) sessionId = msg.sessionId;

      // Capture earliest timestamp
      if (!firstMsgTs && msg.timestamp) firstMsgTs = msg.timestamp;

      // Build previews from user messages
      if (previews.length >= 3) continue;
      if (msg.type !== "user") continue;

      let text = "";
      const mc = msg.message?.content;
      if (typeof mc === "string") {
        text = mc;
      } else if (Array.isArray(mc)) {
        text = mc.filter((p) => typeof p === "object" && p.text)
                 .map((p) => p.text)
                 .join(" ");
      }
      if (!text.trim()) continue;
      if (isSlashCommandNoise(text)) continue;

      const preview = text.slice(0, 100).replace(/\n/g, " ");
      previews.push(text.length > 100 ? preview + "..." : preview);
    }
  } catch {
    // file unreadable — return empties
  }

  return { sessionId, previews, firstMsgTs };
}

async function getFileSizeMB(path) {
  try { return (await stat(path)).size / (1024 * 1024); } catch { return 0; }
}

async function getFileMtimeMs(path) {
  try { return (await stat(path)).mtimeMs; } catch { return null; }
}

async function countMessages(jsonlPath) {
  try {
    const content = await readFile(jsonlPath, "utf-8");
    return content.split("\n").filter((l) => l.trim()).length;
  } catch { return 0; }
}

// ---- main ----

async function listSessions(projectDir) {
  const encoded = encodeProjectPath(projectDir);
  const projectDir2 = join(PROJECTS_DIR, encoded);
  const sessions = [];

  let dirents;
  try {
    dirents = await readdir(projectDir2, { withFileTypes: true });
  } catch {
    // project directory doesn't exist yet — no sessions
    return sessions;
  }

  for (const ent of dirents) {
    if (!ent.isFile() || !ent.name.endsWith(".jsonl")) continue;

    const jsonlPath = join(projectDir2, ent.name);
    const sessionIdFromFile = ent.name.replace(/\.jsonl$/, "");

    const [meta, fileSize, msgCount, mtimeMs] = await Promise.all([
      extractMetaFromJsonl(jsonlPath),
      getFileSizeMB(jsonlPath),
      countMessages(jsonlPath),
      getFileMtimeMs(jsonlPath),
    ]);

    const sessionId = meta.sessionId || sessionIdFromFile;
    const isCurrent = CURRENT_SESSION_ID && sessionId === CURRENT_SESSION_ID;

    sessions.push({
      sessionId,
      isCurrent,
      startedAt: formatTimestamp(meta.firstMsgTs || mtimeMs),
      previews: meta.previews,
      fileSizeMB: Math.round(fileSize * 100) / 100,
      messageCount: msgCount,
      jsonlPath,
    });
  }

  // Sort: current session last, rest by startedAt desc
  sessions.sort((a, b) => {
    if (a.isCurrent && !b.isCurrent) return 1;
    if (!a.isCurrent && b.isCurrent) return -1;
    return (b.startedAt || "").localeCompare(a.startedAt || "");
  });

  return sessions;
}

// --- CLI ---
const projectDir = process.argv[2] || cwd();
const sessions = await listSessions(projectDir);
console.log(JSON.stringify(sessions, null, 2));