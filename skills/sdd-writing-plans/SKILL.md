---
name: sdd-writing-plans
description: "从 spec-design.md 生成执行计划"
model: opus
disable-model-invocation: true
argument-hint: "[spec-design.md path]"
---

# Writing Plans

## Step 1: Locate spec-design.md

1. If the user provides a path argument (e.g. `/sdd-writing-plans spec/feature_xxx/spec-design.md`), use it directly.
2. Otherwise, use the Glob tool with pattern `spec/feature_*/spec-design.md` in the project root directory to find all existing design docs. Sort results by modification time (newest first) and present the **3 most recent** via `AskUserQuestion` for the user to choose (they may also type a custom path).
3. Use the Read tool to read the selected `spec-design.md` as input context.

## Step 2: Load Project Context and Deep Code Analysis

### 2a: Load Global Context

1. Use the Skill tool to invoke `sdd-global-read` to load project architecture, tech stack, constraints, and conventions.

### 2b: Read Referenced Files

2. Extract file paths mentioned in spec-design.md, then use the Read tool to read each referenced source file and understand existing patterns and implementation details. If a path is a directory, use the Glob tool to list its contents first.

### 2c: Deep Code Analysis

3. For each file that will be **modified** (not just referenced), perform deep analysis:
   - Identify all public methods/functions that will be changed or added
   - Use Grep to find call sites of those methods across the codebase — understand who calls them and how
   - Trace downstream dependencies — what does this method call, and what side effects does it have
   - Record parameter types, return types, and error handling patterns in use
   - Note existing test files for the modules being modified

4. Understand the project's test infrastructure and conventions.

5. When the spec-design.md contains conditional or ambiguous descriptions (e.g., "if X exists, reuse it; otherwise create new"), read the code and docs to confirm the actual state, so the plan can contain only definitive instructions.

## Step 3: Generate Plan (Incremental)

Read [template](references/template.md) for the plan structure and generation guide. Read [step-format-rules](references/step-format-rules.md) for execution and check step formatting rules.

### Phase A: Outline + File Initialization

1. Based on spec-design.md and the deep code analysis from Step 2c, generate a **Task outline list** — each Task has only: title, one-line description, and list of files involved. This outline covers all functional Tasks (not Task 0 or Acceptance).
2. Create `spec-plan.md` in the same directory as `spec-design.md`, writing only the file header:
   - 功能名称, 目标, 技术栈, 设计文档路径

### Phase B: Sub-agent Serial Expansion (Task 1 ~ Task N)

For each functional Task in the outline (excluding Task 0 and Acceptance), sequentially launch one **general-purpose Agent** to expand and write it:

**Sub-agent prompt must include:**
1. The path to `spec-design.md` (sub-agent reads it to understand full requirements)
2. The complete Task outline list (for global context and dependency awareness)
3. The current Task's outline entry (title + description + files involved)
4. The current Task's number (e.g., "This is Task 3") — sub-agent uses this for the markdown heading `### Task N: [name]`
5. Paths to `references/template.md` and `references/step-format-rules.md` (sub-agent reads them for format rules)
6. The path to `spec-plan.md` (sub-agent appends directly to this file)
7. Key rules that the sub-agent must follow:
   - Plan content must be written in **Chinese** (中文)
   - Task titles (`### Task N: [名称]`) must be in Chinese
   - Use definitive, precise instructions — specify file path, method name, insertion point, and key logic/pseudocode for each step
   - No conditional language ("如果...则...", "若...则...", "如需要...") — confirm actual code state and write concrete instructions
   - No git operations

**Sub-agent responsibilities:**
1. Read the source files involved in this Task and perform deep analysis (Grep call sites, trace dependency chains, record parameter types, etc.)
2. When the spec contains conditional language, confirm the actual code state and write definitive instructions
3. Expand into complete execution steps, check steps, and unit tests — following template and step-format-rules
4. Include a "背景" (Background) section at the beginning of the Task
5. Append the complete Task content (with `---` separator) to `spec-plan.md`

**Sub-agent must return:** A summary line for this Task — name, files involved, and brief execution/test/acceptance summary (2-3 lines).

**Main agent behavior after each sub-agent completes:**
- Retain the returned summary line in context
- Output progress: `✅ Task K/N: [name] 已写入 spec-plan.md`

### Phase C: Finalization

After all functional Tasks are written:

1. Generate the **Acceptance Task** (based on all Task summaries collected), append to `spec-plan.md`. The first verification item should run the full test suite.
2. Generate **Task 0: 环境准备** (verifying build/test toolchain), insert into `spec-plan.md` after the file header and before Task 1.
3. Generate **改动总览 (Change Overview)** section (3-5 lines covering: files/modules affected, Task dependencies, key design decisions), insert into `spec-plan.md` after the header's 技术栈 line and before Task 0.
4. Output progress: `✅ 收尾完成：Change Overview + Task 0 + Acceptance Task 已写入`

### Phase D: Global Review & Correction (Sub-agent)

Because each Task was written independently from a local perspective, launch a **review sub-agent** (general-purpose) with a fresh context to perform global consistency review — this provides both an independent context window and a "second pair of eyes" perspective.

**Review sub-agent prompt must include:**
1. The path to `spec-plan.md` (sub-agent reads the full file)
2. The path to `spec-design.md` (sub-agent reads it to verify coverage)
3. The path to `references/step-format-rules.md` (for format compliance check)

**Review sub-agent responsibilities:**
1. Read `spec-plan.md` in full and `spec-design.md`, then check for:
   - File conflicts: multiple Tasks modifying the same location in the same file
   - Step duplication: different Tasks doing redundant work
   - Dependency gaps: a Task references output from a prior Task that wasn't explicitly produced
   - Coverage: all requirements in spec-design.md are covered by Tasks
   - Change Overview accuracy: does it reflect actual Task content
   - Acceptance coverage: do verification scenarios cover all functional Tasks
   - Format compliance: all Tasks follow step-format-rules
2. If problems are found, directly edit `spec-plan.md` to fix them (actually fix, not just annotate)

**Review sub-agent must return:** A correction summary — either a list of fixes made (Task number + brief description of each fix) or "no issues found".

**Main agent behavior:** Output the correction summary: `🔧 全局审视修正：Task X [brief fix], Task Y [brief fix]`; or `✅ 全局审视通过，无需修正`.

## Step 4: Summary Output

Output the following review (do NOT repeat full plan content — it's already in the file):

1. **汇总表** (summary table) and **Task 列表表** (task list table) as defined in [template](references/template.md#review-output-format).
2. The termination prompt (see Termination section below).

## Rules

- Use exact file paths always — no placeholders or abbreviations
- Plan files are written in **Chinese** (中文)
- The last Task must be **Acceptance Task** — end-to-end verification with prerequisites, executable commands, and failure triage pointers referencing related Tasks
- Deduplicate file counts in summary table — a file touched by multiple Tasks is counted only once
- No git operations — do not create commits or run git commands
- Every non-Acceptance Task MUST include at least one unit test in its execution steps — test the core logic introduced or modified by that Task
- Plan steps MUST use definitive, precise instructions — specify file path, method name, insertion point, and key logic/pseudocode for each step. Avoid vague conditional phrases; when conditions exist in the spec, confirm the actual state during code analysis and write concrete instructions in the plan.

## Termination

After the review tables, output:

```
💡 如有不符合预期的地方，直接对话调整即可（删除、修改、补充均可）。

确认无误后执行：
  /clear
  /sdd-executing-plans [actual-path]
```

Replace `[actual-path]` with the actual `spec-plan.md` file path.
