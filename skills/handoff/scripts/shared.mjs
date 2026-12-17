/**
 * Shared utilities for handoff scripts.
 * Extract skill invocation intent and detect system noise from CC messages.
 */

/**
 * Extract the real user intent from a skill-invocation message.
 * Skill messages are polluted with SKILL.md content injected by CC.
 * We extract just the command name + user arguments.
 *
 * Returns the condensed user action string, or null if not a skill message.
 */
export function extractSkillAction(text) {
  if (!/^<command-message>/.test(text)) return null;

  const cmdMatch = text.match(/<command-name>(.+?)<\/command-name>/);
  if (!cmdMatch) return null;
  const cmd = cmdMatch[1];

  const xmlArg = text.match(/<command-args>([\s\S]+?)<\/command-args>/);
  const lineArg = text.match(/^ARGUMENTS:\s*(.+)$/m);
  const args = xmlArg ? xmlArg[1].trim() : (lineArg ? lineArg[1].trim() : "");

  if (args) {
    const preview = args.length > 80 ? args.slice(0, 80) + "..." : args;
    return `${cmd} ${preview}`;
  }
  return cmd;
}

/**
 * True if the message is pure system noise with no user input.
 * Skill invocations are NOT noise — they carry real user intent.
 */
export function isPureNoise(text) {
  return /^<local-command-caveat>/.test(text)
      || /^Base directory for this skill/.test(text);
}

/**
 * Extract text content from a message's content field.
 * Handles string, array-of-objects, and mixed array formats.
 */
export function extractTextContent(content) {
  if (!content) return "";
  if (typeof content === "string") return content;
  if (!Array.isArray(content)) return "";

  return content
    .map((part) => {
      if (typeof part === "string") return part;
      if (typeof part === "object" && part.text) return part.text;
      return "";
    })
    .filter((s) => s.trim())
    .join("\n");
}