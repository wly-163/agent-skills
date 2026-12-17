# Preparation Steps Logic

Read the `## 验收前准备` section of the checklist. Parse each `- [ ]` line and classify by tag.

## `[AUTO]` items — one-shot command execution

1. Extract the command from backticks in the line
2. Execute via Bash
3. Success → display `✓ [description]`, continue
4. Failure → analyze and attempt fix (up to **3 rounds**)
5. Still failing → **stop entire verification**: display failure summary and exit

## `[AUTO/SERVICE]` items — long-running service management

1. Extract command and port from the line (regex: `\(port:\s*(\d+)\)`)
2. Check if port already in use → reuse existing service, skip startup
3. Port free → start in background, poll for readiness (max 30s), record PID
4. Failure → troubleshoot autonomously (up to **3 rounds**). Still failing → **stop entire verification**: display failure summary and exit

## `[MANUAL]` items — human confirmation

1. Display the preparation item description
2. `AskUserQuestion`: 「已完成」/「中止验收」

## After all preparation items

Display: "准备工作完成，开始 AI 驱动验收。"
