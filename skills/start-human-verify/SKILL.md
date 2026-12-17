---
name: start-human-verify
description: AI-driven acceptance execution — autonomously run [A] steps, invoke human with precise micro-instructions for [H] steps
---

# Start Human Verify

## Overview

Load a spec-human-verify.md acceptance checklist and execute it with **AI as the driver**.
The AI autonomously runs all `[A]` (automated) sub-steps, and only invokes the human with
precise micro-instructions for `[H]` (human) sub-steps where the human only needs to answer yes/no.

**Announce at start:** "我正在使用 start-human-verify 技能来执行 AI 驱动验收。"

## Step 0: Model Check

Check whether the current model is Opus. If it IS Opus, output the following plain text message and continue immediately (non-blocking):

```
⚠️ 当前模型是 Opus，验收执行任务不需要 Opus 级别的推理能力，建议切换到更快的模型以提升执行效率。输入 /model 切换模型。
```

## Step 1: File Selection

### If a path argument is provided
- Use it directly as the checklist file path
- Read the file and proceed to Step 2

### If no path argument is provided
1. Scan `spec/` for all files matching `feature_*/spec-human-verify.md`
2. Sort by **modification time** (most recent first)
3. Present the **3 most recent** files via `AskUserQuestion`:
   - Each option shows the directory name and file modification date
   - User can also type a custom path via "Other"
   - All question text and options in Chinese
4. Read the selected spec-human-verify.md

### Edge case: no files found
- Display: "未找到 spec-human-verify.md 文件。请先运行 `/plan-human-verify` 生成验收清单。"
- Stop.

## Step 2: Checkpoint Recovery Detection

Parse all verification item titles in the file using this regex pattern:
```
^####\s+-\s+\[([ x!])\]\s+(\d+\.\d+)\s+(.+)$
```

This matches lines like:
- `#### - [ ] 1.1 验收项名称` → status: pending (space)
- `#### - [x] 1.1 验收项名称` → status: passed (x)
- `#### - [!] 1.1 验收项名称` → status: failed (!)

Build an item list with: index, number (e.g., "1.1"), name, status.

### Recovery logic

- **If some items are `[x]` or `[!]`** (partial completion):
  - Count completed items (passed + failed)
  - Find the first `[ ]` (pending) item
  - Display: "已完成 N/Total 项（通过: X, 不通过: Y），从 [number] [name] 继续。"
  - Skip to that item in Step 4

- **If ALL items are `[x]` or `[!]`** (fully completed):
  - Display the summary (same as Step 5) and stop
  - Suggest: "所有验收项已完成。如需重新验收，请手动将 `[x]`/`[!]` 改回 `[ ]` 后重新运行。"

- **If ALL items are `[ ]`** (fresh start):
  - Display: "共 N 个验收项，开始 AI 驱动验收。"
  - Proceed to Step 3

## Step 3: Autonomously Execute Preparation Steps

Read the `## 验收前准备` section of the checklist. Parse each `- [ ]` line and classify by tag.
Maintain a **started_services** list (entries: `{pid, port, description}`) for Step 6 cleanup.

### 3.1 `[AUTO]` items — one-shot command execution

1. Extract the command from backticks in the line
2. Execute via Bash
3. Success → display `✓ [description]`, continue to next item
4. Failure → analyze output and attempt to fix simple issues:
   - .env missing variable → auto-append the variable
   - Compilation error → show the error, attempt fix, re-compile
   - Version mismatch → report actual version, `AskUserQuestion`: 「继续」/「中止」
5. Retry after fix, up to **3 rounds**
6. Still failing after 3 rounds → `AskUserQuestion`: 「跳过」/「中止验收」

### 3.2 `[AUTO/SERVICE]` items — long-running service management

1. Extract command and port number from the line (regex: `\(port:\s*(\d+)\)`)
2. **Check port first**: run `ss -tlnp | grep :PORT` or `lsof -i :PORT`
   - Port already in use → display `✓ [description]（端口 PORT 已在使用，复用已有服务）`, skip startup
   - Port free → continue to startup
3. **Start service in background**: use Bash with `run_in_background: true`
4. **Wait for readiness**: poll port availability (max 30 seconds, check every 2 seconds)
   - Ready → display `✓ [description]（服务已启动，PID: xxx）`
   - Timeout → **do NOT simply report error**, autonomously troubleshoot:
     - Check background process output/logs
     - Analyze error cause (compilation error? missing dependency? config issue?)
     - Attempt fix and restart
     - Still failing after fix → `AskUserQuestion`: 「重试」/「跳过」/「中止」
5. **Record started service PID** in `started_services` list for Step 6 cleanup

### 3.3 `[MANUAL]` items — human confirmation

1. Display the preparation item description
2. `AskUserQuestion`: 「已完成」/「跳过」/「中止验收」

### 3.4 Legacy format compatibility (no tag)

If a preparation item has no `[AUTO]`/`[AUTO/SERVICE]`/`[MANUAL]` tag:
- Contains backtick command → treat as `[AUTO]`
- No backtick command → treat as `[MANUAL]`

### After all preparation items

Display: "准备工作完成，开始 AI 驱动验收。"

## Step 4: AI-Driven Verification Loop — Core Logic

Process each pending (`#### - [ ]`) item in order.

### 4.1 Display item overview

Show a brief overview of the acceptance item:
```
---
## [N.M] [验收项名称]
共 X 个步骤（自动: Y, 人工: Z）
---
```

### 4.2 Execute sub-steps sequentially

Parse the `**操作步骤:**` section. Each numbered step starts with `[A]` or `[H]`.

#### `[A]` steps — automated execution:

1. Extract the command from backticks in the step
2. Execute via Bash
3. Compare actual output with the expected result after `→ 期望:`
4. **Match** → display `✓ [步骤描述]`
5. **Mismatch** → analyze the cause, attempt to fix (e.g., restart service, fix config):
   - Retry the command (up to **3 rounds**)
   - If fixed → display `✓ [步骤描述]（重试后通过）`
   - Still failing after 3 rounds → record step as **failed**, display `✗ [步骤描述]` with actual vs expected output
   - Continue to next sub-step (do NOT stop the entire item)

#### `[H]` steps — invoke human with micro-instruction:

1. Display the precise micro-instruction text from the step (everything before `→`)
2. Use `AskUserQuestion` with exactly 2 options:
   - **「是」** — the observation matches expectation
   - **「否」** — the observation does not match (user can add details via "Other")
3. **「是」** → display `✓ [步骤描述]`
4. **「否」** → enter **fix-and-reverify loop**:
   a. Ask the user in plain text (do NOT use AskUserQuestion): "请描述观察到的异常情况："
   b. AI analyzes the issue based on the user's description and fixes the code
   c. After fix, display plain text reminder: "✅ 已修复，请重新刷新页面/重新操作后再次检查。"
   d. Re-display the micro-instruction text for the same step
   e. Use `AskUserQuestion` with exactly 2 options: **「是」** / **「否」**
   f. **「是」** → display `✓ [步骤描述]（修复后通过）`, break out of loop
   g. **「否」** → go back to step (a), continue loop
   h. No retry limit — user can type "跳过" via Other at any time to skip, which records the step as **failed** with `✗ [步骤描述]`

### 4.3 Determine item result

After all sub-steps of an item are processed:

- **All sub-steps passed** (including steps that passed after fix-and-reverify) → mark `#### - [x]` (passed)
  - Immediately update the file
  - Display: `✓ [N.M] [名称]`

- **Any sub-step failed** → mark `#### - [!]` (failed)
  - Immediately update the file
  - Display: `✗ [N.M] [名称]` with list of failed steps
  - If there's a **contradiction** (an `[A]` step passed but a related `[H]` step failed):
    - **Human takes precedence** — mark as failed
    - Insert a blockquote note after the title: `> **矛盾备注:** API 层验证通过但 UI 层验证失败，以人工观察为准`

### 4.4 Special handling: pure automated items (all [A])

When all sub-steps of an item are `[A]`:
- Execute all automatically, no human interaction needed
- All passed → mark `#### - [x]`, display: `✓ [N.M] [名称]（自动验证通过）`
- Any failed → mark `#### - [!]`, display: `✗ [N.M] [名称]（自动验证失败）` with details

### 4.5 Display progress

After each item, display progress:
```
[N/Total] 已处理 — 通过: X, 不通过: Y, 跳过: Z
```

### 4.6 Continue to next pending item

Repeat 4.1–4.5 for the next `#### - [ ]` item until all items are processed.

## Step 5: Final Summary

After all items have been processed (or all pending items are done):

```
## 验收执行完毕

- 通过: X 项 ✓（其中修复后通过: R 项）
- 不通过: Y 项 ✗
- 跳过: Z 项 -
- 总计: N 项
- 自动执行步骤: A 个
- 人工确认步骤: H 个
```

### If there are failed items:

```
### 不通过项目
| 序号 | 验收项 | 失败步骤 | 备注 |
|------|--------|----------|------|
| 1.2 | [名称] | [A] step 2, [H] step 3 | [备注或无] |
| ... | ... | ... | ... |
```

### If there are skipped items:

```
💡 有 Z 个跳过的验收项，可重新运行 `/start-human-verify` 继续验收。
```

### If all items passed:

```
🎉 所有验收项全部通过！
```

## Step 6: Service Cleanup

After the final summary (Step 5), clean up services started during this session:

1. Check the `started_services` list recorded in Step 3
2. If the list is empty (all services were pre-existing and reused) → skip, display nothing
3. If there are services started by this skill → terminate each one:
   - For each entry in `started_services`, kill the process by PID
   - Display: `已清理 N 个后台服务。`
4. **Only clean up processes started by this skill** — never touch services that were already running before the session

## Rules

- **AI-driven execution** — AI autonomously runs [A] steps, only invokes human for [H] steps
- **Human as oracle** — when AI ([A]) and human ([H]) results conflict, human takes precedence
- **Precise micro-instructions** — [H] steps must tell the human exactly what to look at; human only answers yes/no
- **Model check at start** — if Opus is detected, output plain text suggestion to switch to a faster model; non-blocking, always continue
- **No git operations** — no branch, commit, merge, or push
- **Chinese output** — all user-facing messages in Chinese
- **English instructions** — SKILL.md internal logic in English
- **Immediate file writes** — update spec-human-verify.md after EACH item for checkpoint recovery
- **Do NOT update spec-plan.md** — only modify spec-human-verify.md
- **Three-state checkboxes** — `[x]` passed, `[!]` failed, `[ ]` pending/skipped
- **Respect existing state** — never re-process `[x]` or `[!]` items
- **Fix-and-reverify loop for [H] steps** — when human answers "否", AI collects issue description (plain text, not AskUserQuestion), fixes the code, reminds user to re-check, and re-asks. Loop continues until human confirms or types "跳过". Steps that pass after fix are counted as "修复后通过" and treated as passed for item result
- **No external skill dependencies** — fully self-contained
