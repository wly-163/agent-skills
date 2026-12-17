---
name: batch-tasks-generator
description: Generate batch task JSON files for the queue-runner from unexecuted spec plans. Use when the user wants to batch-execute multiple feature plans, generate queue tasks, create batch tasks, or prepare plans for automated execution. Triggers on "批量任务", "batch tasks", "生成任务队列", "queue generator", or any request to batch-run SDD plans.
disable-model-invocation: true
---

# Batch Tasks Generator

## Overview

Scan `spec/` for incomplete feature plans (spec-plan.md with unchecked items), let the user select which features to batch-execute, assign models per feature, and generate a task JSON file for the queue-runner.

Each selected feature produces 3 sequential tasks:
1. Execute the plan (`/sdd-executing-plans`)
2. Generate human verification checklist (`/sdd-plan-human-verify`)
3. AI-driven acceptance execution (`/sdd-start-human-verify`)

**Announce at start:** "我正在使用 batch-tasks-generator 技能来生成批量任务文件。"

## Step 0: Model Check

Check whether the current model is Opus. If it IS Opus, output the following plain text message and continue immediately (non-blocking):

```
⚠️ 当前模型是 Opus，生成批量任务文件不需要 Opus 级别的推理能力，建议切换到更快的模型以提升效率。输入 /model 切换模型。
```

## Step 1: Scan for Feature Plans

1. Scan `spec/` for all directories matching `feature_*/spec-plan.md`
2. **Exclude** `spec/archive/` and `spec/global/`
3. For each found plan file:
   - Read the file content
   - Count all checkboxes: unchecked `- [ ]` and checked `- [x]`
   - Calculate completion percentage: `checked / (checked + unchecked) * 100`
   - Extract the plan title (first `#` heading in the file)
   - Classify:
     - **100% complete** (all `- [x]`) → "已完成"
     - **0% complete** (all `- [ ]`) → "未执行"
     - **Mixed** → "进行中 (XX%)"
4. Sort results by directory name (alphabetical = chronological)

### Edge case: no plans found

Display: "未找到任何 feature 计划。`spec/` 下没有 `feature_*/spec-plan.md` 文件。"
Stop.

### Edge case: all plans are 100% complete

Display: "所有 feature 计划均已完成（100%），无需生成批量任务。"
Stop.

## Step 2: Present Features and Let User Select

Display a summary table of all found features:

```
## 扫描结果

| # | Feature | 计划标题 | 状态 | 完成度 | 总步骤 | 已完成 | 未完成 |
|---|---------|----------|------|--------|--------|--------|--------|
| 1 | feature_20260325_F001_xxx | [标题] | 未执行 | 0% | 20 | 0 | 20 |
| 2 | feature_20260326_F002_yyy | [标题] | 进行中 | 60% | 15 | 9 | 6 |
| 3 | feature_20260326_F003_zzz | [标题] | 已完成 | 100% | 12 | 12 | 0 |
```

Then use `AskUserQuestion` to let the user select which features to include.

### Selection rules

- **1-4 incomplete features**: list each as an option label (e.g., "1. feature_xxx (未执行 0%)"), plus "全部选择（排除已完成）"
- **5+ incomplete features**: list "全部选择（排除已完成）" and the 3 most recent incomplete features; user specifies additional ones via "Other" (comma-separated numbers from table, e.g., "1,2,4")
- **100% complete features** appear in the table for context but are NOT offered as selectable options

### Handling "全部选择"

Select all incomplete features (exclude 100% complete ones).

### Handling custom selection via "Other"

Parse comma-separated numbers (e.g., "1,3,5"). Validate each against the table. If any number is invalid or points to a 100% complete feature, report the error and re-ask.

## Step 3: Assign Models per Feature

Use `AskUserQuestion` with options:
- **"全部使用默认模型 (claude-haiku-4-5-20251001)"** — apply default to all, proceed to Step 4
- **"逐个指定模型"** — enter per-feature assignment flow below

### Per-feature model flow

For each selected feature, use `AskUserQuestion` with options:
- "claude-haiku-4-5-20251001 (推荐)"
- "claude-sonnet-4-6"
- "claude-opus-4-6"
- User can type a custom model ID via "Other"

The selected model applies to all 3 tasks of that feature — the tasks are sequential stages and should use a consistent model.

## Step 4: Generate Task JSON

### Task ID format

Sequential plan number starting from `001`, with suffix per task type:

| Feature # | Task type | Task ID |
|-----------|-----------|---------|
| 1st | exec | `plan-001-exec` |
| 1st | verify | `plan-001-verify` |
| 1st | human-verify | `plan-001-human-verify` |
| 2nd | exec | `plan-002-exec` |
| 2nd | verify | `plan-002-verify` |
| 2nd | human-verify | `plan-002-human-verify` |

### Task name format

- `{feature_dir} 执行计划`
- `{feature_dir} 生成验收清单`
- `{feature_dir} AI驱动验收`

### Prompt format

Each prompt must provide full context for a headless `claude -p` session: skill invocation with the exact file path, the feature identity, isolation scope, and explicit rules for handling all interactive confirmation points.

**Task 1 — exec:**
```
/sdd-executing-plans spec/{feature_dir}/spec-plan.md
Feature: {feature_dir}
```

**Task 2 — verify:**
```
/sdd-plan-human-verify spec/{feature_dir}/spec-plan.md
Feature: {feature_dir}
```

**Task 3 — human-verify:**
```
/sdd-start-human-verify spec/{feature_dir}/spec-human-verify.md
Feature: {feature_dir} | [H] 步骤和 [MANUAL] 步骤跳过并记录
```

**Path rules:**
- Task 1 & 2 path: `spec/{feature_dir}/spec-plan.md` (the plan file)
- Task 3 path: `spec/{feature_dir}/spec-human-verify.md` (the human-verify file generated by Task 2)
- All paths are project-relative (not absolute)

### Workdir

Set `workdir` to the current working directory (absolute path) for all tasks.

### Task ordering

Group by feature: Feature A's 3 tasks → Feature B's 3 tasks → ...

### Output structure

```json
{
  "tasks": [
    {
      "id": "plan-001-exec",
      "name": "feature_xxx 执行计划",
      "prompt": "/sdd-executing-plans spec/feature_xxx/spec-plan.md\nFeature: feature_xxx",
      "model": "claude-haiku-4-5-20251001",
      "workdir": "/absolute/path/to/project"
    },
    {
      "id": "plan-001-verify",
      "name": "feature_xxx 生成验收清单",
      "prompt": "/sdd-plan-human-verify spec/feature_xxx/spec-plan.md\nFeature: feature_xxx",
      "model": "claude-haiku-4-5-20251001",
      "workdir": "/absolute/path/to/project"
    },
    {
      "id": "plan-001-human-verify",
      "name": "feature_xxx AI驱动验收",
      "prompt": "/sdd-start-human-verify spec/feature_xxx/spec-human-verify.md\nFeature: feature_xxx | [H] 步骤和 [MANUAL] 步骤跳过并记录",
      "model": "claude-haiku-4-5-20251001",
      "workdir": "/absolute/path/to/project"
    }
  ]
}
```

## Step 5: Preview and Confirmation

Before writing, display a preview:

```
## 批量任务预览

**文件:** tasks/batch-YYYYMMDD-HHMMSS.json
**Feature 数量:** N
**任务总数:** N × 3 = M

| # | 任务 ID | 名称 | 模型 | Prompt |
|---|---------|------|------|--------|
| 1 | plan-001-exec | feature_xxx 执行计划 | haiku | /sdd-executing-plans spec/feature_xxx/spec-plan.md |
| 2 | plan-001-verify | feature_xxx 生成验收清单 | haiku | /sdd-plan-human-verify spec/feature_xxx/spec-plan.md |
| 3 | plan-001-human-verify | feature_xxx AI驱动验收 | haiku | /sdd-start-human-verify spec/feature_xxx/spec-human-verify.md |
```

Use `AskUserQuestion` with options:
- **"确认生成"** — write the file
- **"重新选择 Feature"** — go back to Step 2
- **"重新指定模型"** — go back to Step 3
- **"取消"** — abort

## Step 6: Write Task File

### Filename

`tasks/batch-YYYYMMDD-HHMMSS.json` using current timestamp.

### Write process

1. Ensure `tasks/` directory exists (create if needed via Bash `mkdir -p`)
2. Write the JSON with 2-space indentation
3. Validate by re-reading and parsing the written file

### Post-write output

```
✅ 批量任务文件已生成

📁 文件路径: tasks/batch-YYYYMMDD-HHMMSS.json
📊 Feature 数量: N
📋 任务总数: M
📝 任务列表:
  - plan-001: feature_xxx (claude-haiku-4-5-20251001)
    exec → verify → human-verify
  - plan-002: feature_yyy (claude-sonnet-4-6)
    exec → verify → human-verify

💡 运行方式: 输入 /digital-superman 来执行批量任务
```

## Rules

- **Model check at start** — if Opus detected, suggest switching; non-blocking, always continue
- **No external skill dependencies** — this skill generates task files that *reference* other skills but does not invoke them
- **No git operations** — no branch, commit, merge, or push
- **Chinese output** — all user-facing messages in Chinese
- **English instructions** — SKILL.md internal logic in English
- **AskUserQuestion for all interactions** — never use plain text questions
- **Do NOT execute tasks** — only generate the JSON file; execution is handled by the queue-runner
- **Validate before write** — always preview and get user confirmation before writing
- **Absolute workdir paths** — use absolute paths for the `workdir` field
- **Exact file paths in prompts** — always point to the specific file (`spec-plan.md` or `spec-human-verify.md`), never just the directory
- **Automation context in prompts** — each prompt must include: feature identity, step number (N/3), directory isolation boundary, and explicit rules for all interactive points (confirmations, `[H]` steps, `[MANUAL]` steps)
- **`[H]` and `[MANUAL]` handling** — task 3 prompt must explicitly instruct the skill to skip (not wait on) `[H]` verification steps and `[MANUAL]` preparation items in batch mode
- **Relative prompt paths** — prompt paths use project-relative paths (e.g., `spec/feature_xxx/spec-plan.md`)
- **Respect completion state** — do not offer 100% complete features for selection
- **3 tasks per feature, strictly ordered** — exec → verify → human-verify; never reorder or skip
- **Unique task IDs** — `plan-NNN-{exec|verify|human-verify}` format ensures uniqueness
- **JSON validation after write** — re-read and parse the written file to confirm correctness
