---
name: sdd-executing-plans
description: "自动执行 spec-plan.md 实施计划，包含验证与重试逻辑"
disable-model-invocation: true
argument-hint: "[spec-plan.md path]"
---

# Executing Plans

## Arguments Handling

If `$ARGUMENTS` is non-empty, use it as the plan file path. If empty, proceed with plan selection flow in Phase 1.

## Phases

Execute each phase in order:

### Phase 1 — Plan Loading

Read [plan-loading](references/plan-loading.md) and execute.

### Phase 2 — Execution

Read [execution-loop](references/execution-loop.md) and execute.

### Phase 3 — Completion

Read [completion](references/completion.md) and execute.

## Core Rules

- **No git operations** — no branch, commit, merge, or push
- **Never skip verifications** — every check step must run
- **Stop when blocked** — don't guess, halt execution immediately

## Completion Message

After cleanup, output to the user with the actual plan path:

    ✅ 执行完成，详见摘要。

    **建议下一步：**
    1. `/clear`
    2. `/sdd-plan-human-verify "path/to/spec-plan.md"`

Replace `path/to/spec-plan.md` with the actual plan file path.
