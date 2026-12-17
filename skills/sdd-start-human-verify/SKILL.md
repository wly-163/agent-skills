---
name: sdd-start-human-verify
description: "AI 驱动的验收执行"
disable-model-invocation: true
argument-hint: [spec-human-verify.md path]
---

# Start Human Verify

## Step 1: File Selection

- If path argument provided: use it directly
- If not: scan `spec/feature_*/spec-human-verify.md`, present 3 most recent (by mtime) via `AskUserQuestion`
- Not found → display "未找到 spec-human-verify.md 文件。请先运行 `/sdd-plan-human-verify` 生成验收清单。" and stop

## Step 2: Checkpoint Recovery Detection

Parse all verification item titles using regex: `^####\s+-\s+\[([ x!])\]\s+(\d+\.\d+)\s+(.+)$`

This matches: `#### - [ ] 1.1 名称` (pending), `#### - [x] 1.1 名称` (passed), `#### - [!] 1.1 名称` (failed).

Build an item list with: index, number, name, status.

### Recovery logic

- **Partial completion** (some `[x]` or `[!]`):
  Display: "已完成 N/Total 项（通过: X, 不通过: Y），从 [number] [name] 继续。"
  Skip to that item in Step 4.

- **Fully completed** (all `[x]` or `[!]`):
  Display summary (same as Step 5) and stop.
  Suggest: "所有验收项已完成。如需重新验收，请手动将 `[x]`/`[!]` 改回 `[ ]` 后重新运行。"

- **Fresh start** (all `[ ]`):
  Display: "共 N 个验收项，开始 AI 驱动验收。"
  Proceed to Step 3.

## Step 3: Preparation Steps

Read [preparation-logic](references/preparation-logic.md) and execute.

## Step 4: AI-Driven Verification Loop

Read [verification-loop](references/verification-loop.md) and execute.

## Step 5: Final Summary

Display completion stats:

- 通过: X 项 (其中修复后通过: R 项)
- 不通过: Y 项
- 跳过: Z 项
- 总计: N 项
- 自动执行步骤: A 个 / 人工确认步骤: H 个

If failed items → table: 序号 | 验收项 | 失败步骤 | 备注

If skipped items → "有 Z 个跳过的验收项，可重新运行 `/sdd-start-human-verify` 继续验收。"

If all passed → "所有验收项全部通过！建议下一步：运行 `/sdd-archive` 将此 feature 归档到全局知识库。"

## Rules

- **AI-driven execution** — AI autonomously runs [A] steps; human is oracle for [H] steps only (yes/no). On conflict, human takes precedence
- **No git operations** — no branch, commit, merge, or push
- **Chinese output, English instructions**
- **Immediate file writes** — update spec-human-verify.md after EACH item for checkpoint recovery
- **Only modify spec-human-verify.md** — do not touch spec-plan.md or other files
- **Three-state checkboxes** — `[x]` passed, `[!]` failed, `[ ]` pending; never re-process `[x]` or `[!]` items
- **Early exit on persistent failure** — any step failing after 3 fix rounds stops the entire verification. Display failure summary for all items processed so far, update file, and exit
