---
name: test-case-sdd-regression
description: "回归用例生成：针对存量改动类需求，分析代码改动影响范围，独立生成回归测试用例并与已有功能用例合并去重。触发场景：回归用例、存量改动、回归测试、影响范围分析、改动回归。"
disable-model-invocation: true
---

# Test Case Regression — 回归用例生成

## Overview

针对"存量改动"类需求，在功能测试用例已生成的基础上，通过 git diff 分析代码改动、深度评估影响范围，独立生成回归测试用例，并与已有功能用例合并去重，补全测试覆盖。

**前置条件：** 已完成 `/test-case-sdd-executing-plan`，功能测试用例已生成到 `testcases/` 目录。

**核心原则：** 回归用例必须独立生成，不参考已有功能测试用例，最大限度补充覆盖。

**Announce at start:** "我正在使用 test-case-sdd-regression 技能来生成回归测试用例。"

## Checklist

You MUST create a task for each of these items and complete them in order:

0. **Model check** — detect if current model is Opus; if NOT Opus, output plain text suggestion (non-blocking: continue regardless)
1. **Confirm code directory paths** — first try reading `~/.claude/tmp/codebase_paths.md` for cached paths, then confirm or collect manually.

   **Cache hit (file exists):** parse `local_code_path_1` (and `local_code_path_2` if present). Use `AskUserQuestion` tool with:
   - **question:** "检测到已记录路径：`{local_code_path_1}`（, `{local_code_path_2}`）。是否使用该路径？⚠️ 请确保代码仓库已切换到 prod 分支，以保证分析的是生产环境代码。"
   - **option 1 label:** "使用缓存路径" — description: "直接使用已缓存的代码目录路径"
   - **option 2 label:** "输入新路径" — description: "输入本地代码仓库文件夹绝对路径，支持多个仓库"

   If user selects option 1, store cached values and proceed.

   **Cache miss or manual collection:** Use `AskUserQuestion` tool with:
   - **question:** "请提供本地代码目录路径（支持 1-2 个，逗号分隔）⚠️ 请确保代码仓库已切换到 prod 分支，以保证分析的是生产环境代码。"
   - **option 1 label:** "{CWD}（当前工作目录）" — description: "使用当前工作目录"
   - **option 2 label:** "输入路径" — description: "手动输入本地代码仓库绝对路径"

   Parse input: first path → `{local_code_path_1}`, second (if any) → `{local_code_path_2}`.

2. **Locate testcases directory** — scan `{local_code_path_1}/test-specs/` for the most recent `testcase_*` directory that contains a `testcases/` subdirectory. Confirm with user via `AskUserQuestion` if multiple exist.

3. **Collect change information** — determine how to obtain change details:

   Use `AskUserQuestion` with:
   - **question:** "请选择改动信息的来源方式"
   - **option 1 label:** "Git 分支对比" — description: "提供 feature 分支名，通过 git diff 对比 base 分支获取改动（推荐）"
   - **option 2 label:** "文字描述 / 设计文档" — description: "直接提供改动说明或详细设计文档"

   **If Git 分支对比 selected:**
   - Use `AskUserQuestion` with:
     - **question:** "请确认用于对比的 base 分支名称（通常是 prod/release/main）"
     - **option 1 label:** "main" — description: "使用 main 分支作为 base"
     - **option 2 label:** "输入分支名" — description: "手动输入 base 分支名称"
   - Store result as `{base_branch}`
   - Execute `git diff {base_branch}...HEAD` in the code directory to collect all changes
   - Store diff output for analysis

   **If 文字描述 selected:**
   - Ask user to provide change description or design document path
   - Store description for analysis

4. **Impact analysis (parallel subAgents)** — launch two subAgents in parallel to analyze change impact:

   **subAgent 1 (Code Analysis):**
   > You are analyzing code changes for regression impact assessment.
   >
   > Code directory: `{local_code_path_1}`
   >
   > Diff/Change information: {paste git diff output or user description}
   >
   > For each changed file, analyze:
   > 1. What business logic does this file implement?
   > 2. What is the call chain from this file (upstream callers + downstream callees)?
   > 3. Which other modules/services depend on this file's functionality?
   > 4. What are the implicit side effects of the change (e.g., shared state, cache invalidation, event propagation)?
   >
   > Output a structured analysis per changed file with: file path, business context, call chain, dependent modules, side effects.
   > Do NOT interact with the user. Return results only.

   **subAgent 2 (Architecture + Feature Analysis):**
   > You are analyzing cross-module impact of code changes based on architecture and feature definitions.
   >
   > Code directory: `{local_code_path_1}`
   > Read: `{local_code_path_1}/test-specs/global/architecture.md` and `{local_code_path_1}/test-specs/global/features.md`
   >
   > Changed files: {list of changed file paths from diff}
   >
   > Analyze:
   > 1. Which modules in the integration topology are affected by changes to these files?
   > 2. Which upstream/downstream services could be impacted?
   > 3. Which functional points from features.md involve the changed files?
   > 4. Are there hidden dependencies not obvious from the code (e.g., shared database tables, message queue topics, cached data)?
   > 5. What cross-boundary data flows are affected?
   >
   > Output a structured cross-module impact report.
   > Do NOT interact with the user. Return results only.

   **Merge results:** Main agent combines both subAgent reports into a structured impact analysis report and presents key findings to user for confirmation via `AskUserQuestion`.

5. **Regression test brainstorming** — based on the impact analysis report, independently brainstorm regression test scenarios:

   - Do NOT reference existing functional test cases
   - Focus on: edge cases triggered by the change, integration failure scenarios, data consistency risks, cross-module side effects, backward compatibility, state transition edge cases
   - Write a regression plan to `{testcase_dir}/regression-plan.md` with:
     ```markdown
     # 回归测试计划

     ## 改动概述
     {简要描述本次改动内容}

     ## 影响范围
     {来自影响分析的关键发现}

     ## 回归测试场景

     ### RS01: {场景名称}
     - **触发条件:** {什么情况下需要测试此场景}
     - **涉及功能点:** {关联的功能点编号}
     - **预期覆盖:** {应覆盖的测试维度}
     - **优先级:** P0/P1/P2

     ### RS02: ...
     ```
   - Present plan to user via `AskUserQuestion` for confirmation/modification

6. **Execute regression test case generation** — for each regression scenario in the plan:
   - Generate test cases using the 22-column format (same as executing-plan)
   - Use functional test style (user operation perspective)
   - Add `[REGRESSION]` tag in the 标签 column
   - Write to temporary file: `{testcase_dir}/testcases/TaskN_regression_功能点_TEMP.md`
   - If `{local_code_path_2}` exists, sync to `{local_code_path_2}/test-specs/`

7. **Merge final test cases** — combine regression cases with existing functional cases:
   - Read all existing test case files in `{testcase_dir}/testcases/` (functional test cases from executing-plan)
   - Read all TEMP regression test case files (from Step 6)
   - **Deduplication:** compare by test case title + test step similarity. Remove regression cases that are substantially identical to existing functional cases.
   - Write merged results:
     - `{testcase_dir}/testcases/TaskN_regression_功能点.md` (final regression cases, TEMP suffix removed)
     - `{testcase_dir}/testcases/测试用例_完整.md` (functional + regression merged)
   - Delete TEMP files

8. **Output summary** — print execution summary:
   ```
   ## 回归用例生成摘要
   - 影响分析: 识别 X 个受影响模块，Y 个潜在风险点
   - 回归场景: Z 个场景
   - 生成回归用例: N 条（去重后 M 条）
   - 合并用例: 测试用例_完整.md 共 P 条
   - 💡 **建议下一步：** 运行 `/test-case-sdd-plan-human-verify` 生成人工验收清单
   ```

## Process Flow

```dot
digraph regression {
    "Model check" [shape=box];
    "Confirm code\ndirectory paths" [shape=diamond];
    "Locate testcases\ndirectory" [shape=box];
    "Collect change info\n(git diff or description)" [shape=diamond];
    "Impact analysis\n(parallel subAgents)" [shape=box];
    "Regression test\nbrainstorming" [shape=box];
    "Execute regression\ntest generation" [shape=box];
    "Merge final\ntest cases" [shape=box];
    "Output summary" [shape=box];

    "Model check" -> "Confirm code\ndirectory paths";
    "Confirm code\ndirectory paths" -> "Locate testcases\ndirectory";
    "Locate testcases\ndirectory" -> "Collect change info\n(git diff or description)";
    "Collect change info\n(git diff or description)" -> "Impact analysis\n(parallel subAgents)";
    "Impact analysis\n(parallel subAgents)" -> "Regression test\nbrainstorming";
    "Regression test\nbrainstorming" -> "Execute regression\ntest generation";
    "Execute regression\ntest generation" -> "Merge final\ntest cases";
    "Merge final\ntest cases" -> "Output summary";
}
```

## Git Diff Guidelines

**CRITICAL: Never assume the base branch name.**

- Always ask the user to confirm the base branch via `AskUserQuestion`
- Common base branches include `main`, `master`, `prod`, `release/*`, `develop` — but never default to any of these
- Execute `git diff {base_branch}...HEAD` (three dots) to get changes since branching point
- If the command fails (branch not found), report the error and ask user to re-confirm
- Work within the user's code directory `{local_code_path_1}` for all git operations (read-only: diff only)

## Impact Analysis Report Template

```markdown
# 改动影响范围分析报告

## 改动概述
{git diff 或用户描述的改动内容摘要}

## 受影响文件清单

| 文件路径 | 改动类型 | 业务模块 | 影响链路 |
|---------|---------|---------|---------|
| {path} | 修改/新增/删除 | {模块名} | {调用链} |

## 跨模块影响

| 影响模块 | 影响方式 | 风险等级 | 说明 |
|---------|---------|---------|------|
| {模块名} | 数据流/接口调用/共享状态 | 高/中/低 | {说明} |

## 隐式关联
- {共享数据库表、MQ Topic、缓存 Key 等非代码层面的关联}

## 风险点
1. {风险描述及影响范围}
2. ...
```

## 22-Column Output Format

Every generated test case file MUST use this exact format (same as executing-plan):

| 序号 | ID | *用例标题 | 前置条件 | *测试步骤 | *预期结果 | 优先级 | *用例目录 | *用例类型 | *执行方式 | 关联故事编号 | 来源共享用例 | 关联史诗编号 | 描述 | 标签 | 编写方式 | 关联自动化脚本数 | 所属项目 | 更新人 | 更新时间 | 创建人 | 创建时间 |
| ---- | -- | --------- | -------- | --------- | -------- | ------ | --------- | --------- | --------- | ------------ | ------------ | ------------ | ---- | ---- | -------- | ---------------- | -------- | ------ | -------- | ------ | -------- |

All 22 columns must be present. Empty columns use `| |`.

**Column 15 (标签) usage:** Regression test cases use `[REGRESSION]` tag, combined with existing tags: `[PRD]`, `[CODE]`, `[GAP]`, `[RISK]`, `[ARCH]`. A test case may carry multiple tags.

## Functional Test Style Enforcement

Same rule as executing-plan — all test steps from user operation perspective:

**Correct:**
```
【1】进入增值服务-装卸服务单页面
【2】点击【导入】按钮，打开导入弹框
```

**Incorrect (DO NOT USE):**
```
【1】发送 POST /api/order/import 请求
```

## Rules

- **Model check at start** — if Opus is detected, output plain text suggestion; non-blocking, always continue
- **Independent generation** — regression test cases must be generated independently, without referencing existing functional test cases
- **TEMP file pattern** — regression cases are first written to `*_TEMP.md`, then merged and renamed
- **Ask user for base branch** — never assume main/master, always confirm via AskUserQuestion
- **Read-only git operations** — only `git diff`, never commit/push/merge
- **Parallel subAgent analysis** — code analysis and architecture analysis must run in parallel
- **Deduplication on merge** — remove regression cases substantially identical to existing functional cases
- **22-column format** — all output files must use the full 22-column template
- **Functional test style** — all test steps from user operation perspective
- **[REGRESSION] tag** — all regression test cases carry this tag in the 标签 column
- **No external skill dependencies** — this skill is self-contained

## Termination

When regression generation completes:

Output to the user (in Chinese):

"✅ 回归测试用例生成完成。共生成 N 条回归用例（去重后 M 条），已合并到 `{testcase_dir}/testcases/测试用例_完整.md`。"

Always suggest next step: `/test-case-sdd-plan-human-verify` (if that skill exists) or manual review.
