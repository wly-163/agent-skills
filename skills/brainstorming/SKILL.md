---
name: brainstorming
description: "You MUST use this before any creative work - creating features, building components, adding functionality, or modifying behavior. Explores user intent, requirements and design before implementation."
---

# Brainstorming Ideas Into Designs

## Overview

Help turn ideas into fully formed designs and specs through collaborative dialogue using AskUserQuestionTool.

Start by checking the model, then determine intent (new or update), understand the current project context, ask questions (max 2 related questions at a time) to refine the idea. Once you understand what you're building, present the design and get user approval, then write the design doc.

<HARD-GATE>
Do NOT invoke any implementation skill, write any code, scaffold any project, or take any implementation action until you have presented a design and the user has approved it. This applies to EVERY project regardless of perceived simplicity.
</HARD-GATE>

## Anti-Pattern: "This Is Too Simple To Need A Design"

Every project goes through this process. A todo list, a single-function utility, a config change — all of them. "Simple" projects are where unexamined assumptions cause the most wasted work. The design can be short (a few sentences for truly simple projects), but you MUST present it and get approval.

## Checklist

You MUST create a task for each of these items and complete them in order:

0. **Model check** — detect if current model is Opus (check system prompt for model info); if NOT Opus, output plain text suggestion (non-blocking: continue regardless)
1. **Determine intent** — use AskUserQuestionTool to ask: "新建需求" or "更新已有需求"
   - **新建需求**: scan `spec/` for existing `feature_YYYYMMDD_*` folders with today's date, find the max sequence number, auto-generate next `YYYYMMDD_F{NNN}`, then AI generates a kebab-case topic (max 5 words) and asks user to confirm/modify via AskUserQuestionTool
   - **更新已有需求**: scan `spec/` for all `feature_*` folders; if ≤4, list them as AskUserQuestionTool options; if >4, show the most recent 3-4 as options (user can input via "Other")
2. **Check existing doc** — check if `spec/feature_YYYYMMDD_FNNN_topic/spec-design.md` exists; if so, read it
3. **Explore project context** — check files, docs, recent commits
4. **Ask clarifying questions** — max 2 related questions at a time via AskUserQuestionTool, understand purpose/constraints/success criteria
5. **Propose 2-3 approaches** — with trade-offs and your recommendation
6. **Present design** — in sections, get user approval for each section via AskUserQuestionTool
7. **Write design doc** — save to `spec/feature_YYYYMMDD_FNNN_topic/spec-design.md`
   - New doc: write directly
   - Existing doc: show change summary, get confirmation via AskUserQuestionTool, then overwrite

## Process Flow

```dot
digraph brainstorming {
    "Model check" [shape=box];
    "Determine intent\n(new/update)" [shape=diamond];
    "Auto-generate ID + confirm topic" [shape=box];
    "Select existing feature" [shape=box];
    "Check existing doc" [shape=box];
    "Explore project context" [shape=box];
    "Ask clarifying questions" [shape=box];
    "Propose 2-3 approaches" [shape=box];
    "Present design sections" [shape=box];
    "User approves design?" [shape=diamond];
    "Write design doc" [shape=doublecircle];

    "Model check" -> "Determine intent\n(new/update)";
    "Determine intent\n(new/update)" -> "Auto-generate ID + confirm topic" [label="new"];
    "Determine intent\n(new/update)" -> "Select existing feature" [label="update"];
    "Auto-generate ID + confirm topic" -> "Check existing doc";
    "Select existing feature" -> "Check existing doc";
    "Check existing doc" -> "Explore project context";
    "Explore project context" -> "Ask clarifying questions";
    "Ask clarifying questions" -> "Propose 2-3 approaches";
    "Propose 2-3 approaches" -> "Present design sections";
    "Present design sections" -> "User approves design?";
    "User approves design?" -> "Present design sections" [label="no, revise"];
    "User approves design?" -> "Write design doc" [label="yes"];
}
```

**The terminal state is writing the design doc to `spec/feature_YYYYMMDD_FNNN_topic/spec-design.md`.** After writing the design doc, output a plain text message to the user (in Chinese) suggesting the next step: `/writing-plans`. Do NOT commit to git automatically.

## The Process

**Model check:**
- Check system prompt for model information (e.g. "powered by the model named Opus" or model ID containing "opus")
- If not Opus: output the following plain text message and continue immediately (non-blocking):
  ```
  ⚠️ 当前模型不是 Opus，建议切换到 Opus 以获得最佳头脑风暴质量。输入 /model 切换模型。
  ```

**Determining intent and generating feature ID:**
- Use AskUserQuestionTool to ask: 新建需求 or 更新已有需求
- **新建需求流程:**
  1. Get today's date in `YYYYMMDD` format
  2. Scan `spec/` directory for folders matching `feature_YYYYMMDD_F*` (same date)
  3. Find the highest sequence number, increment by 1 (start from F001 if none exist)
  4. AI generates a kebab-case English topic tag (max 5 words) based on the user's description
  5. Use AskUserQuestionTool to present the generated ID and topic for user confirmation (e.g. "feature_20260302_F001_auth-system")
- **更新已有需求流程:**
  1. Scan `spec/` for all `feature_*` directories
  2. If ≤4 features: list all as AskUserQuestionTool options
  3. If >4 features: show the 3-4 most recent as options; user can type the full name via "Other"
  4. For updates, preserve the original `YYYYMMDD` date from the folder name
- After determining the feature folder, check if `spec/feature_YYYYMMDD_FNNN_topic/spec-design.md` already exists
- If it exists, read the existing document — you will smart-merge the old content with new brainstorming results later

**Understanding the idea:**
- Check out the current project state first (files, docs, recent commits)
- Ask questions via AskUserQuestionTool to refine the idea
- Max 2 related questions at a time — group closely related questions together
- Prefer multiple choice questions when possible, but open-ended is fine too
- Focus on understanding: purpose, constraints, success criteria

**Exploring approaches:**
- Propose 2-3 different approaches with trade-offs
- Present options conversationally with your recommendation and reasoning
- Lead with your recommended option and explain why

**Presenting the design:**
- Once you believe you understand what you're building, present the design
- Scale each section to its complexity: a few sentences if straightforward, up to 200-300 words if nuanced
- Use AskUserQuestionTool after each section to ask whether it looks right so far
- Be ready to go back and clarify if something doesn't make sense

**Writing the doc:**
- Write the design doc in Chinese to `spec/feature_YYYYMMDD_FNNN_topic/spec-design.md`
- Use the Design Doc Template below
- If updating an existing doc: present a change summary to the user first, use AskUserQuestionTool to get confirmation, then overwrite the file with the smart-merged content
- If creating a new doc: write directly
- Do NOT commit to git.
- After writing, output to the user (in Chinese): "✅ 设计文档已写入 `spec/feature_YYYYMMDD_FNNN_topic/spec-design.md`。\n\n**建议下一步：** 运行 `/writing-plans` 生成执行计划。"

## Design Doc Template

The design doc is written in **Chinese**. The "方案设计" section has no fixed sub-sections — organize dynamically based on the feature's needs (e.g., architecture, API design, data model, user scenarios, interaction flow, etc.).

```markdown
# Feature: YYYYMMDD_FNNN - topic

## 需求背景
描述当前的问题或动机，为什么需要这个 feature。

## 目标
- 核心目标 1
- 核心目标 2

## 方案设计
（根据需求项目情况，动态增加子章节，如架构设计、接口设计、数据模型、用户场景与交互流程等）

## 实现要点
关键技术决策、难点、依赖。

## 验收标准
- [ ] 标准 1
- [ ] 标准 2
```

## Key Principles

- **Model detection at start** - Check model and output plain text suggestion if not Opus; non-blocking, always continue
- **Use AskUserQuestionTool for all interactions** - Never use plain text questions; always use the structured tool
- **Auto-generate feature IDs** - Date + zero-padded sequence + AI-generated topic; user confirms via AskUserQuestionTool
- **Max 2 related questions at a time** - Group closely related questions, but don't overwhelm
- **Multiple choice preferred** - Easier to answer than open-ended when possible
- **Chinese output for design docs** - Design documents are always written in Chinese
- **Smart merge for existing docs** - Read old doc, brainstorm new content, rewrite the entire document with merged content
- **YAGNI ruthlessly** - Remove unnecessary features from all designs
- **Explore alternatives** - Always propose 2-3 approaches before settling
- **Incremental validation** - Present design section by section, get approval before moving on
- **Be flexible** - Go back and clarify when something doesn't make sense