---
name: pm-brainstorming
description: "Product manager requirement brainstorming — the first stage in the PM pipeline. Use this skill when a PM describes a rough idea, feature request, or product need and wants to flesh it out into a clear requirement direction. Triggers on phrases like 'I have an idea', 'new feature', 'product requirement', 'brainstorm this requirement', 'help me think through this feature', 'I want to build...', 'we need a feature for...', or any rough product concept that needs structured refinement. Also trigger when the user mentions PM workflow, requirement gathering, or wants to turn a vague concept into something concrete. "
disable-model-invocation: true
---

# PM Brainstorming: From Rough Ideas to Clear Requirement Direction

## Overview

Help product managers turn rough, unstructured ideas into well-defined requirement direction documents through structured interviewing with AskUserQuestionTool.

The output is a **direction document** (`01-direction.md`) — it defines "what to build" and "why", not the "how". It lives inside a requirement folder created in the current working directory. Think of it as planting a flag: "we're going HERE", so the downstream `pm-exploration` skill knows where to point its telescope.

The core mechanic: ask focused questions via AskUserQuestionTool, progressively build understanding across several interview rounds, then synthesize into a structured direction document.

<HARD-GATE>
Do NOT skip the interview phase. Even if the PM's initial description seems clear, there are always hidden assumptions, unstated constraints, and edge cases worth surfacing. The interview is where value gets created — without it, the direction document is just a reformatted version of what the PM already said.
</HARD-GATE>

## Checklist

Create a task for each step and complete them in order:

0. **Model check** — detect if current model is Opus; if not, suggest switching (non-blocking)
1. **Get requirement name** — determine the requirement folder name (new or existing)
2. **Capture the raw idea** — let the PM dump their initial thoughts
3. **Structured interview** — progressively drill into who/what/why/how
4. **Synthesize & confirm** — present the consolidated direction, section by section
5. **Write direction doc** — save `01-direction.md` to `{需求名称}/`

## Workspace Structure

Each requirement gets its own folder directly in the current working directory:

```
./
├── user-feedback/              # Requirement folder (named by PM)
│   ├── 01-direction.md         # THIS skill's output
│   ├── 02-exploration/         # Reserved: pm-exploration skill
│   └── 03-prd.md               # Reserved: pm-prd skill
├── login-flow/
│   ├── 01-direction.md
│   └── ...
```

Do NOT pre-create `02-exploration/` or `03-prd.md` — let downstream skills create them when they run.

## Process Detail

### Step 0: Model Check

Check system prompt for model info. If not Opus, output:
```
⚠️ 当前模型不是 Opus，建议切换到 Opus 以获得最佳头脑风暴效果。输入 /model 切换模型。
```
Continue regardless — this is non-blocking.

### Step 1: Get Requirement Name

**If PM already described an idea in their initial prompt:** extract a concise kebab-case folder name from it (max 5 words, e.g., `user-feedback`, `order-export`, `login-flow`). Present it for confirmation via AskUserQuestionTool, with an "Other" option if they want a different name.

**If starting fresh:** use AskUserQuestionTool to ask the PM to briefly describe what they want to build, then generate a folder name from their answer and confirm.

**Update existing:** scan the current directory for folders that contain `01-direction.md`. If any exist and the PM seems to be revisiting a requirement, list them as AskUserQuestionTool options alongside "新建需求".

After confirming the name:
- If new: create `./{需求名称}/` folder
- If existing: read `./{需求名称}/01-direction.md` — you'll smart-merge later

### Step 2: Capture the Raw Idea

If the PM already described their idea in the initial prompt, extract it — no need to ask again. Otherwise, use AskUserQuestionTool with an open-ended question to let them dump their thoughts. Don't filter or structure yet, just absorb.

### Step 3: Structured Interview

The interview typically runs 5-8 rounds, but adapt to the situation: a straightforward feature might only need 3-4 rounds; a complex cross-system initiative might need 10+. Let the PM's answers guide the depth — when you feel you have enough to write a useful direction document, move on.

Each round: generally keep to 1-2 related questions via AskUserQuestionTool. If a topic naturally calls for 3, that's fine — the goal is "don't overwhelm", not "count to exactly 2". Prefer multiple-choice when possible (faster for PM), open-ended for nuanced topics.

Progress through these dimensions — cover what matters, skip what doesn't:

**Why & Who**
- Why does this need to exist? What problem does it solve? What happens if we don't build it?
- Who is the target user? What's their current workflow/pain point?

**What & Scope**
- What are the core scenarios? Walk through the primary user journey.
- What is explicitly OUT of scope? What should this NOT do?

**Success & Priority**
- How do we know this succeeded? What metrics or outcomes matter?
- What's the priority split? (Must-have vs nice-to-have)

**Constraints & Dependencies (if relevant)**
- Are there timeline, regulatory, or business constraints?
- Does this depend on other features or systems?

**Interview principles:**
- Build on previous answers — reference what the PM said to show you're listening
- When answers are vague, offer concrete examples as multiple-choice options
- Surface implicit assumptions: "You mentioned X — does that mean Y is also needed?"
- If two paths diverge, present both and ask which direction resonates

### Step 4: Synthesize & Confirm

Present the consolidated direction section by section. After each section, use AskUserQuestionTool to confirm or revise:

1. **Problem & Background** → confirm
2. **Target Users & Scenarios** → confirm
3. **Core Requirements** (grouped by priority) → confirm
4. **Success Criteria** → confirm
5. **Scope Boundaries** (in vs out) → confirm
6. **Exploration Pointers** (what the downstream exploration skill should look into) → confirm

If the PM wants to revise a section, iterate on it before moving forward.

### Step 5: Write Direction Document

Read `assets/01-direction-template.md` and use it as the structural skeleton. Fill in all sections with the synthesized content. Save to `./{需求名称}/01-direction.md`.

If updating: present change summary via AskUserQuestionTool, get confirmation, then overwrite.

Do NOT commit to git.

Output:
```
✅ 需求方向文档已写入 `./{需求名称}/01-direction.md`

这份文档定义了需求的方向和目标。
**建议下一步：** 使用 pm-exploration skill 基于此方向深入源码和文档，生成完整的 PRD。
```

## Gotchas

Things that tend to go wrong — read these before each session:

**PM gives vague or one-word answers.**
Don't accept "好的" or "都行" as a final answer for important dimensions. Rephrase as concrete multiple-choice: instead of "What's the success metric?", try "以下哪个最能衡量这个功能的成功？" with 3-4 specific options. If the PM is consistently terse, that's a signal to rely more on multiple-choice and less on open-ended questions.

**PM's answer contradicts something they said earlier.**
This happens more than you'd expect. Don't silently override — surface the contradiction gently: "之前您提到 X，但刚才说了 Y，这两个怎么协调？" Give them a chance to clarify rather than assuming the latest answer wins.

**Claude tries to "help" by pre-filling answers.**
When presenting AskUserQuestionTool options, the temptation is to include an option that feels obviously right based on context. Resist this — present genuinely distinct alternatives. The PM's job is to decide; your job is to ensure they have meaningful options to decide between.

**The "探索方向" section gets generic.**
This is the most important section for downstream skills, but it's also the easiest to phone in with vague pointers like "explore the user module". Be specific: name actual file patterns, API endpoints, or doc sections that the exploration skill should prioritize. If you don't know enough to be specific, that's a sign the interview needs one more round focused on technical context.

**PM wants to skip straight to "just write the requirement".**
The HARD-GATE exists for a reason, but don't be adversarial about it. Acknowledge their urgency: "理解，我们快速过几个关键问题，确保方向准确。" Then run a compressed 3-round interview focused on the highest-value dimensions (Why, What, Scope). A short interview is infinitely better than no interview.

**Updating an existing requirement — merge confusion.**
When the PM updates a requirement, read the existing `01-direction.md` carefully before the interview. During the interview, explicitly reference what's already documented: "现有文档里写的是 X，这部分需要改吗？" Don't rewrite sections the PM is happy with — only update what's changed.

## Bundled Assets

- `assets/01-direction-template.md` — Structural template for the direction document. Read it and use it as the skeleton; fill in content from the interview. Don't copy it verbatim — adapt sections to the specific requirement (remove irrelevant sections, expand important ones).

## Key Principles

- **Use AskUserQuestionTool for ALL interactions** — never use plain text questions
- **Don't overwhelm the PM** — keep questions focused and grouped; prefer multiple-choice
- **Build on answers** — each question references what the PM just said
- **Direction, not specification** — this doc defines "what and why", not "how"
- **Exploration pointers are first-class** — the "探索方向" section directly feeds `pm-exploration`
- **Chinese output** — all docs and user-facing text in Chinese
- **YAGNI** — if the PM says out of scope, believe them and move on
- **Adapt to the conversation** — interview depth and question count are guidelines, not rules; let the PM's engagement level and the requirement's complexity drive your pacing
