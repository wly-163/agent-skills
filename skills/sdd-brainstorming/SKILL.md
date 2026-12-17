---
name: sdd-brainstorming
description: "通过协作对话将想法转化为设计方案"
model: opus
disable-model-invocation: true
argument-hint: [idea or requirement]
---

# Brainstorming Ideas Into Designs

## Arguments Handling

If `$ARGUMENTS` is non-empty, use it as initial requirement context available to all steps throughout the flow. If empty, proceed with normal questioning flow.

## Steps

Execute each step in order:

### Step 1 — Determine intent

Use AskUserQuestionTool to ask: "新建需求" or "更新已有需求". Then read [id-rules](references/id-rules.md) and follow the corresponding flow based on user's intent.

### Step 2 — Check existing doc

Use the Glob tool with pattern `spec/feature_*/spec-design.md` in the project root directory to find existing design docs. If the target `spec/feature_YYYYMMDD_FNNN_topic/spec-design.md` exists, read it with the Read tool for smart-merge later.

### Step 3 — Load project context

Use the Skill tool to invoke `sdd-global-read` and load global context.

### Step 4 — Clarifying questions

Ask 1-2 related questions at a time via AskUserQuestionTool. Continue asking until you thoroughly understand the requirement details. Prefer multiple choice when possible. Focus on: purpose, constraints, success criteria, edge cases. Move to the next step when you can clearly describe the solution's core architecture and key decisions.

### Step 5 — Propose approaches

Propose 2-3 approaches with trade-offs and your recommendation. Lead with the recommended option.

### Step 6 — Present, approve & write

Present the design in sections, scaling each to its complexity (a few sentences if straightforward, up to 200-300 words if nuanced). Use AskUserQuestionTool after each section to confirm. Be ready to go back and revise.

Once approved:

- Read [template](references/template.md) for the document template. Write to `spec/feature_YYYYMMDD_FNNN_topic/spec-design.md` in Chinese.
  - **New doc**: write directly
  - **Existing doc**: show change summary, get confirmation via AskUserQuestionTool, then overwrite with smart-merged content
- Read [image-rules](references/image-rules.md) for the two-tier trigger system, style mapping, and generation workflow. While writing the doc, insert image placeholders and collect specs. After writing, synchronously generate all images by using the Skill tool to invoke `gen-image` in sequence. Output per-image status; skip failures without blocking.

Do NOT commit to git.

## Core Principles

- **YAGNI** — Remove unnecessary features from designs ruthlessly
- **AskUserQuestionTool for all interactions** — Never use plain text questions; always use the structured tool
- **Chinese design docs** — Design documents and user-facing interactions are in Chinese
- **Flexible depth** — Scale process depth to requirement complexity; simple projects get short designs, complex ones get thorough treatment. Steps 4 and 5 may be condensed or skipped for obvious, straightforward requirements.
- **Constraint compliance** — New designs must comply with `spec/global/constraints.md` and `aspec/global/rchitecture.md`; if deviations are needed, note them explicitly in the design doc
- **Overlap detection** — After reading `fspec/global/eatures.md`, identify overlapping functionality and reusable modules; tag dependencies when proposing approaches. If a highly overlapping existing feature is found, alert the user via AskUserQuestionTool and let them decide whether to continue as new or switch to updating the existing one

## Completion Message

After all images are generated (or skipped), output to the user with the actual feature path:

    ✅ 设计文档已写入 `spec/feature_YYYYMMDD_FNNN_topic/spec-design.md`

    **建议下一步：**
    1. `/clear`
    2. `/sdd-writing-plans spec/feature_YYYYMMDD_FNNN_topic/spec-design.md`
