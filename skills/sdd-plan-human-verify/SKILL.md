---
name: sdd-plan-human-verify
description: 规划人类验收计划
model: opus
disable-model-invocation: true
argument-hint: [path/to/spec-plan.md]
---

# Plan Human Verify

## Step 1: Locate Feature Directory

Find the target `spec/feature_*/` directory containing spec-plan.md and spec-design.md:
- If `$ARGUMENTS` provided: use it to locate the directory
- If empty: glob `spec/feature_*/spec-plan.md`, present the 3 most recent via `AskUserQuestion`

Read both **spec-plan.md** and **spec-design.md** in full. If either is missing, output "缺少必要文档: [name]，无法生成验收清单。" and stop.

## Step 2: Extract & Classify

Plan-driven extraction — plan is the primary source, design supplements.

**From spec-plan.md (primary):**
- Extract all check steps, Acceptance tasks, concrete commands with expected results

**From spec-design.md (supplement):**
- Extract boundary scenarios → "边界与回归" scenario group
- Extract business acceptance criteria not covered by plan
- Extract non-functional constraints

**Overlap & contradiction:**
- Same concern in both → adopt plan's commands/detail, annotate dual source
- Contradiction → plan takes priority (post-execution product), add `⚠ 注意:` warning

**Classification:** tag each step as [A] or [H] per [classification-rules](references/classification-rules.md) during extraction. Default to [A]. If all items are pure [A]: inform "所有验收项均可自动化验证，无需人类参与。仍将生成清单用于自动执行。"

## Step 3: Generate Checklist

Output per [template](references/template.md). Hard requirements:
- `#### - [ ] N.M` checkbox format (sdd-start-human-verify compatibility)
- `[A]`: backtick command + match mode: `→ 期望包含:` (substring match, default) or `→ 期望精确:` (exact match)
- `[H]`: exact URL + observation point + `→ 是/否`
- Each item: `**来源:**` + `**目的:**` (≤30 chars, positive framing)
- Group by business scenario (`### 场景 N`)
- After all scenario groups, generate a `## 验收后清理` section with `[AUTO]` kill commands for each `[AUTO/SERVICE]` item from the preparation section

## Step 4: Write & Finish

Write `spec-human-verify.md` to the same directory (overwrite, no confirmation).

Display:
```
## 验收清单已生成
**文件:** `[path]`
**统计:** N 场景 | M 验收项 | [A] X 个 | [H] Y 个
```

Then display a compact summary table of ALL acceptance items:

| 序号 | 验收项 | 类型 | 关键验证点 |
|------|--------|------|-----------|
| 1.1  | name   | [A]  | brief key check |

After the table, display:
```
💡 如有不符合预期的地方，直接对话调整即可（删除、修改、补充均可）。

确认无误后执行：
  /clear
  /sdd-start-human-verify [path]
```

## Rules

- Chinese output, English instructions
- No git operations
- No runtime dependencies on other skills
- Direct write, no confirmation
