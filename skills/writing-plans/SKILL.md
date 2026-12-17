---
name: writing-plans
description: Use when you have a spec or requirements for a multi-step task, before touching code
---

# Writing Plans

## Overview

Read a `spec-design.md` document and generate a single deliverable:

**`spec-plan.md`** — step-by-step execution plan. Each Task contains execution steps and a corresponding verification checklist.

Plans are saved to the same directory as the source `spec-design.md`.

Principles: DRY, YAGNI. Keep plans concise — describe intent and key logic, not boilerplate.

**Announce at start:** "我正在使用 writing-plans 技能来创建执行和验证计划。"

## Step 0: Model Check

Check whether the current model is Opus. If not Opus, output the following plain text message and continue immediately (non-blocking):

```
⚠️ 当前模型不是 Opus，建议切换到 Opus 以获得最佳计划生成质量。输入 /model 切换模型。
```

## Startup & Feature Discovery

### Prerequisite

A `spec-design.md` file **must** exist before this skill can run.

### Locating the spec-design

1. If the user provides a path (e.g. `/writing-plans spec/feature_xxx/spec-design.md`), use it directly.
2. Otherwise, scan `spec/` for all directories matching `feature_*/spec-design.md`. Sort by modification time (newest first) and present the **3 most recent** via `AskUserQuestion` for the user to choose (they may also type a custom path).
3. Read the selected `spec-design.md` as input context.

## Process Checklist

0. **Model check** — detect if current model is Opus (check system prompt for model info); if NOT Opus, output plain text suggestion (non-blocking: continue regardless).
1. **Announce** skill activation.
2. **Locate & read** `spec-design.md` (see Startup & Feature Discovery).
3. **Explore project context** — scan relevant source files, existing patterns, and conventions to inform the plan.
4. **Generate all plans at once** — draft execution steps and matching verification items for all Tasks in a single pass, **including a final acceptance Task with end-to-end verification scenarios derived from the spec**. Do NOT ask the user to confirm each Task individually.
5. **Final review** — output the two Markdown tables defined in Final Review Format as a plain message, then use `AskUserQuestion` with two options (Confirm / Request changes). Only after user confirms, proceed to write file.
6. **Write file** — save `spec-plan.md` to the same directory as `spec-design.md`.

## Spec Plan Template

````markdown
# [功能名称] 执行计划

**目标:** [一句话描述]

**技术栈:** [关键技术/库]

**设计文档:** [spec-design.md 的相对路径]

---

### Task N: [组件/模块名称]

**涉及文件:**
- 新建: `exact/path/to/file.ts`
- 修改: `exact/path/to/existing.ts`

**执行步骤:**
- [ ] [描述意图：做什么，为什么]
  - 关键代码或逻辑说明
- [ ] [下一步意图]
  - ...

**检查步骤:**
- [ ] 检查描述
  - `可执行的验证命令`
  - 预期: 预期输出描述
- [ ] 另一个检查
  - `curl/grep/script 命令`
  - 预期: 一句话描述预期输出

---

### Task [last]: [Feature Name] Acceptance

**Prerequisites:**
- Start command: `exact start command`
- Test data setup: `setup command or steps`
- Other environment preparation...

**End-to-end verification:**

1. [场景描述]
   - `curl/script 验证命令`
   - Expected: expected result description
   - On failure: check Task N [related module name]

2. [另一个场景]
   - `curl/script 验证命令`
   - Expected: expected result description
   - On failure: check Task N [related module name]

3. [Next scenario]
   - ...
````

## Check Step Guidelines

所有检查步骤必须是可通过 CLI/curl/脚本自动执行的命令。
不要使用 `[HUMAN]` 标签 — 需要人工验证的场景由 plan-human-verify 技能单独处理。

Every check step MUST include an executable command and expected result:

```
- [ ] 检查描述
  - `可执行的验证命令`
  - 预期: 预期输出描述
```

Examples:
```
- [ ] 验证 API 返回正确的用户信息
  - `curl -s http://localhost:3001/api/auth/me -H 'Authorization: Bearer TOKEN' | jq .userCode`
  - 预期: 返回 "chenwx57"

- [ ] 验证前端构建无错误
  - `cd key-portal/web && npm run build 2>&1 | tail -5`
  - 预期: 输出包含 "built in" 且无 error
```

## Final Review Format

Before writing file, output the following two Markdown tables as a plain message for the user to review.

**Summary table** (single row):

| 功能 | Task 数量 | 新增文件数 | 修改文件数 |
|------|-----------|------------|------------|
| [spec title] | N | X | Y |

> File counts must be deduplicated — a file touched by multiple Tasks is counted only once.

**Task list table**:

| Task | 名称 | 执行概要 | 验收概要 |
|------|------|----------|----------|
| 1 | [name] | ≤30 char summary | ≤30 char summary |
| 2 | ... | ... | ... |
| **N** | **[Feature Name] Acceptance** | **End-to-end verification** | **N scenarios** |

After outputting the tables, use `AskUserQuestion` with two options:

- **确认写入** — proceed to write `spec-plan.md`
- **需要修改** — user provides feedback; revise and re-display the tables

## Remember

- **Model detection at start** — check model and output plain text suggestion if not Opus; non-blocking, always continue
- Exact file paths always
- Reference relevant skills with @ syntax
- Plan files are written in Chinese (中文)
- Do NOT confirm each Task individually — generate all Tasks in one pass, confirm once before writing file
- Deduplicate file counts — a file touched by multiple Tasks is counted only once in the summary table
- **Acceptance Task** — the last Task must be end-to-end acceptance, dynamically named "[Feature Name] Acceptance"; includes prerequisites, executable verification commands, and failure triage pointers (referencing related Tasks); scenarios are derived automatically from `spec-design.md`
- Execution steps use `- [ ]` checkbox format (not numbered lists)
- Execution steps and check steps are independent lists, no 1:1 pairing required
- **No [HUMAN] tags** — all check steps must be automatable via CLI/curl/script; human verification is handled separately by plan-human-verify skill

## Termination

When all Tasks are confirmed and file is written:

1. Display a summary: number of Tasks, path to `spec-plan.md`.
2. Do **not** create a git commit.
3. Do **not** invoke any other skill automatically.
4. Output to the user (in Chinese): "✅ 执行计划已写入 `spec/.../spec-plan.md`，共 N 个 Task。\n\n**建议下一步：** 运行 `/executing-plans` 自动执行计划。"
