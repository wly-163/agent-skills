---
name: executing-plans
description: Execute a spec-plan.md implementation plan to completion automatically, with verification and retry logic
---

# Executing Plans

## Overview

Load a spec-plan.md, execute all Tasks in order to completion, verify each step, and report results.

**Core principle:** Autonomous execution — run all Tasks to completion without manual batch pauses.

**Announce at start:** "我正在使用 executing-plans 技能来执行此计划。"

## Step 0: Model Check

Check whether the current model is Opus. If it IS Opus, output the following plain text message and continue immediately (non-blocking):

```
⚠️ 当前模型是 Opus，执行计划任务不需要 Opus 级别的推理能力，建议切换到更快的模型以提升执行效率。输入 /model 切换模型。
```

## Step 1: Plan Selection

### If a path argument is provided
- Use it directly as the plan file path
- Read the file and proceed to Step 2

### If no path argument is provided
1. Scan `spec/` for all files matching `feature_*/spec-plan.md`
2. Sort by directory name (feature directories contain dates, so alphabetical sort = chronological order)
3. Present the **3 most recent** plans via `AskUserQuestion`:
   - Each option shows the directory name and plan title (first heading)
   - User can also type a custom path via "Other"
4. Read the selected spec-plan.md

## Step 2: Resume Detection & Pre-Execution Confirmation

### Resume Detection

After reading the plan, scan all checkbox markers (`- [ ]` and `- [x]`) in the file:

- **If any `- [x]` exists** → this is a **resumed execution**:
  - Skip Pre-Execution Confirmation entirely
  - Find the first Task that still contains at least one `- [ ]` step
  - Within that Task, identify the first unchecked step (`- [ ]`) as the resume point
  - Print: "从 Task N: [任务名] 恢复执行，步骤: [步骤描述]"
  - Proceed directly to Step 3 starting from the resume point

- **If all checkboxes are `- [ ]`** → this is a **fresh execution**, proceed with Pre-Execution Confirmation below.

### Pre-Execution Confirmation (fresh execution only)

Display a summary:
- **Feature name** (from plan title)
- **Total Tasks** (count of Task sections)
- **Key files** to be created or modified

Use `AskUserQuestion` with options:
- "开始执行" — proceed to execution
- "取消" — abort

Only proceed if user selects "开始执行".

## Step 3: Execution Loop

Execute Tasks **strictly in order** (Task 1, Task 2, Task 3...). No batching, no pauses between Tasks.

### Identifying step types

Steps are identified by the section header they appear under:
- **`**执行步骤:**`** → execution steps (implement code changes)
- **`**检查步骤:**`** → check steps (run verification commands)
- **`**End-to-end verification:**`** → Acceptance Task verification (treated as check steps)

### For each Task:

1. **Execute all execution steps** (under `**执行步骤:**`):
   - Process each `- [ ]` step in order
   - After completing a step, **immediately** update the plan file: change `- [ ]` to `- [x]` for that step
   - **Skip** steps already marked `- [x]` (resumed execution scenario)

2. **Run all check steps** (under `**检查步骤:**` or `**End-to-end verification:**`):
   - Process each `- [ ]` check in order
   - After a check passes, **immediately** update the plan file: change `- [ ]` to `- [x]` for that check
   - **Skip** checks already marked `- [x]` (resumed execution scenario)

3. **Handle check failures:**
   - Analyze the failure output
   - Attempt to fix the issue (already-checked execution steps remain `- [x]` — do NOT uncheck them)
   - Re-run the failed check command
   - **Maximum 5 retry rounds per check item**
   - If still failing after 5 rounds → Task is **BLOCKED**, go to Step 4

4. A Task is **completed** when:
   - All execution steps are `- [x]`
   - All check steps are `- [x]`
   - Proceed to next Task.

The Acceptance Task (if present) is treated identically — execute its steps and run its verifications like any other Task.

## Step 4: Blocking → Immediate Stop

When blocked (5 retries exhausted on any verification item):

1. **Stop entire execution immediately** — do NOT skip to the next Task
2. Proceed directly to Step 5 (Execution Summary)

## Step 5: Execution Summary

Print a concise summary after completion or blocking:

```
## 执行摘要
- 任务: X 完成 / Y 总计
- 新建文件: [列表]
- 修改文件: [列表]
- 💡 **建议下一步：** 运行 `/plan-human-verify` 生成人工验收清单
```

If blocked, also include:
```
## 阻塞信息
- 任务: [Task 编号和名称]
- 验证项: [失败的检查项]
- 最后错误: [简要描述]
```

## Rules

- **Model check at start** — if Opus is detected, output plain text suggestion to switch to a faster model; non-blocking, always continue
- **No external skill dependencies** — this skill is fully self-contained
- **No batch-review pauses** — run all Tasks continuously
- **No git operations** — no branch, commit, merge, or push
- Follow plan steps exactly as written
- Never skip verifications
- Stop when blocked, don't guess
- Two-state checkboxes only: `- [ ]` (pending) and `- [x]` (completed)
- Do **not** generate acceptance checklist — that is handled by the `plan-human-verify` skill
