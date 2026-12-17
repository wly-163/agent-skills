---
name: test-case-sdd-writing-plan
description: "测试用例生成的第二步：根据测试分析文档生成测试用例执行计划，将测试用例生成拆分为按功能维度的 Task。当用户要求生成测试计划或执行计划时触发此 skill。"
disable-model-invocation: true
---

# Test Case Writing Plans — Planning Phase

## Overview

Read a test analysis document and generate a step-by-step execution plan with verification checklists. Each Task corresponds to one functional point, ensuring narrow scope and minimal hallucination.

Plans are saved to the same directory as the source analysis document. All `test-specs/` references are relative to the confirmed `{local_code_path_1}` (and optionally synced to `{local_code_path_2}`).

**Announce at start:** "我正在使用 test-case-sdd-writing-plan 技能来创建测试用例生成计划。"

## Step 0: Model Check

Check whether the current model is Opus. If NOT Opus, output the following plain text message and continue immediately (non-blocking):

```
⚠️ 当前模型不是 Opus，建议切换到 Opus 以获得最佳计划生成质量。输入 /model 切换模型。
```

## Step 1: Confirm Code Directory Paths

### Try Reading Cache First

Attempt to read `~/.claude/tmp/codebase_paths.md`.

**Cache hit:** parse `local_code_path_1` (and `local_code_path_2` if present). Use `AskUserQuestion` tool with:
- **question:** "检测到已记录路径：`{local_code_path_1}` 和 `{local_code_path_2}`。是否使用该路径？⚠️ 请确保代码仓库已切换到 prod 分支，以保证分析的是生产环境代码。"
     （若只有 `local_code_path_1` 无 `local_code_path_2`，省略"和 `{local_code_path_2}`"部分）
- **option 1 label:** "使用缓存路径" — description: "直接使用已缓存的代码目录路径"
- **option 2 label:** "输入新路径" — description: "输入本地代码仓库文件夹绝对路径，支持多个仓库（通常需要输入前、后端代码仓库所在的本地目录路径）"

If user selects option 1, store values, verify `{local_code_path_1}/test-specs/global/` exists, proceed to Step 2.

**Cache miss or option 2:** Use `AskUserQuestion` tool with:
- **question:** "请提供本地代码目录路径（支持 1-2 个，逗号分隔）⚠️ 请确保代码仓库已切换到 prod 分支，以保证分析的是生产环境代码。"
- **option 1 label:** "{CWD}（当前工作目录）" — description: "使用当前工作目录"
- **option 2 label:** "输入路径" — description: "手动输入本地代码仓库绝对路径"

Parse: first path → `{local_code_path_1}`, second (if any) → `{local_code_path_2}`. Trust user input unconditionally.

**Check `test-specs/global/` exists:** if `{local_code_path_1}/test-specs/global/` does NOT exist, display "未检测到 test-specs/global/ 目录，请先运行 `/test-case-sdd-global-init` 初始化测试上下文。" and **stop**.

### Path Caching

Write `~/.claude/tmp/codebase_paths.md` (create `~/.claude/tmp/` if needed):

```yaml
---
local_code_path_1: {local_code_path_1}
local_code_path_2: {local_code_path_2}
updated_at: {YYYY-MM-DD}
---
```

Omit `local_code_path_2` if only one path.

## Startup & Feature Discovery

### Prerequisite

An `analysis.md` file **must** exist before this skill can run. The `{local_code_path_1}/test-specs/global/` directory must also exist (verified in Step 1 above).

### Locating the Analysis Document

1. If the user provides a path (e.g., `/test-case-sdd-writing-plan {local_code_path_1}/test-specs/feature_xxx/analysis.md`), use it directly.
2. Otherwise, scan `{local_code_path_1}/test-specs/` for all directories matching `testcase_*/analysis.md`. Sort by modification time (newest first) and present the **3 most recent** via `AskUserQuestion` for the user to choose (they may also type a custom path).

   Read `local_code_path_1` and `local_code_path_2` from the analysis doc's '输入信息' section.

## Process Checklist

0. **Model check** — detect if current model is Opus; if NOT Opus, output plain text suggestion (non-blocking: continue regardless)
1. **Confirm code directory paths** — use `AskUserQuestion` to confirm or provide the local code directory paths; store as `{local_code_path_1}` (and optionally `{local_code_path_2}`) (see Step 1 above)
2. **Announce** skill activation
3. **Locate & read** `analysis.md` (see Startup & Feature Discovery)
4. **Explore project context** — read `{local_code_path_1}/test-specs/global/architecture.md`, `{local_code_path_1}/test-specs/global/features.md`, `{local_code_path_1}/test-specs/global/test-strategy.md`, and `{local_code_path_1}/test-specs/global/modules-index.md` for project architecture, feature context, output norms, and available rule modules
5. **Generate all plans at once** — draft execution steps and matching verification items for all Tasks in a single pass, **including a final acceptance Task with end-to-end verification scenarios derived from the analysis document and architecture context (integration topology, data flow boundaries, middleware interactions)**. When reading analysis.md, recognize `[ARCH]` tags alongside `[PRD]`/`[CODE]`/`[GAP]`/`[RISK]` and include architecture-related verification items where applicable. **Ensure "涉及文件" sections list file paths from `{local_code_path_1}` and `{local_code_path_2}`**. Do NOT ask the user to confirm each Task individually.
6. **Final review** — output the two Markdown tables defined in Final Review Format as a plain message, then use `AskUserQuestion` with two options (Confirm / Request changes). Only after user confirms, proceed to write file.
7. **Write file** — save `test-plan.md` to the same directory as `analysis.md`. If `{local_code_path_2}` exists, also sync `test-plan.md` to `{local_code_path_2}/test-specs/`.

## Test Plan Template

````markdown
# [功能名称] 测试用例生成计划

**目标:** 为 [功能] 生成完整的功能测试用例集
**分析文档:** [analysis.md 的相对路径]
**输出格式:** 22 列 Markdown 表格（功能测试风格）
**测试策略:** [test-strategy.md 的相对路径]

---

### Task N: [功能点名称] 测试用例生成

**涉及文件:**
- 分析: `analysis.md` 中 F0N 段落
- 代码: `文件路径1`, `文件路径2`, `文件路径3`
- 规则: `shared-files/modules/前端测试.md`, `shared-files/modules/接口测试.md`

**执行步骤:**
- [ ] 读取 `analysis.md` 中该功能点的分析结果和代码地图（注意 `[ARCH]` 标签标注的架构风险点和外部依赖）
- [ ] 读取指定的代码文件（仅该功能点范围，不全量扫描）
- [ ] 读取适用的规则模块（通过 `modules-index.md` 确定）
- [ ] 生成功能测试用例（用户操作视角：进入页面 → 操作 → 验证）
- [ ] 按需补充接口/数据库/安全等维度用例
- [ ] 将用例写入 `testcases/TaskN_功能点名称.md`

**检查步骤:**
- [ ] 检查 `analysis.md` 中该功能点所有分支路径均有对应用例
- [ ] 检查参数边界值全部覆盖
- [ ] 检查异常路径/错误码均有对应用例
- [ ] 检查 `[ARCH]` 标注的架构风险点和外部依赖/关联模块是否有对应测试场景
- [ ] 检查测试步骤为功能测试风格（用户操作视角，非接口调用视角）
- [ ] 检查 22 列格式完整（序号、标题、前置条件、测试步骤、预期结果、优先级等）

---

### Task [last]: [功能名称] 验收与合并

**Prerequisites:**
- 所有前序 Task 已完成
- `testcases/` 目录下已有所有 Task 的用例文件

**End-to-end verification:**

1. [场景描述]
   - 验证方式描述
   - 预期: 预期结果描述
   - On failure: check Task N [功能点名称]

2. [下一个场景]
   - ...

````

## Check Step Guidelines

All check steps must be verifiable via command or script. Do not use `[HUMAN]` tags — human verification is handled separately.

Every check step MUST include an executable description and expected result:

```
- [ ] 检查描述
  - 验证方式
  - 预期: 预期结果描述
```

## Final Review Format

Before writing file, output the following two Markdown tables as a plain message for the user to review.

**Summary table** (single row):

| 功能 | Task 数量 | 功能点数 | 预估用例数 |
|------|-----------|----------|------------|
| [spec title] | N | M | X |

**Task list table**:

| Task | 名称 | 范围概要 | 测试维度 |
|------|------|----------|----------|
| 1 | [功能点名称] | 涉及页面/API/表 | 前端✅ 接口✅ 数据库✅ |
| 2 | [功能点名称] | ... | ... |
| **N** | **[Feature Name] Acceptance** | **End-to-end verification** | **N scenarios** |

After outputting the tables, use `AskUserQuestion` with two options:

- **确认写入** — proceed to write `test-plan.md`
- **需要修改** — user provides feedback; revise and re-display the tables

## Functional Test Style Requirement

This rule MUST be included in the SKILL.md and adhered to during plan generation:

```
## 功能测试风格要求

测试步骤必须以用户操作视角编写，禁止使用接口调用视角：

✅ 正确示例（功能测试风格）:
  【1】进入增值服务-装卸服务单页面
  【2】点击【导入】按钮，打开导入弹框
  【3】上传装卸服务模板文件
  【4】点击【提交】

❌ 错误（接口测试风格，禁止）:
  【1】发送 POST /api/order/import 请求
  【2】请求体包含 templateFile 字段
  【3】验证返回状态码 200

即使验证的是接口逻辑，测试步骤也要从用户操作入手，预期结果中可以包含接口层面的验证。
```

## Rules

- **Model detection at start** — check model and output plain text suggestion if not Opus; non-blocking, always continue
- **File paths reference `{local_code_path_1}` / `{local_code_path_2}`** — all file paths in "涉及文件" sections must use paths from these directories
- **Reference relevant skills with @ syntax**
- **Plan files written in Chinese (中文)**
- **Do NOT confirm each Task individually** — generate all Tasks in one pass, confirm once before writing file
- **Deduplicate file counts** — a file touched by multiple Tasks is counted only once in the summary table
- **Acceptance Task** — the last Task must be end-to-end acceptance, dynamically named "[Feature Name] Acceptance"; includes prerequisites, executable verification scenarios, and failure triage pointers (referencing related Tasks); scenarios are derived from `analysis.md` (functional points, `[ARCH]` tagged items) and `architecture.md` (integration topology, data flow boundaries)
- **Execution steps use `- [ ]` checkbox format** (not numbered lists)
- **Execution steps and check steps are independent lists** — no 1:1 pairing required
- **No [HUMAN] tags** — all check steps must be automatable via command/script; human verification is handled separately
- **No git operations** — no branch, commit, merge, or push
- **Chinese-language output** — all user-facing messages in Chinese

## Termination

When all Tasks are confirmed and file is written:

1. Display a summary: number of Tasks, path to `test-plan.md`
2. Do **not** create a git commit
3. Do **not** invoke any other skill automatically
4. Output to the user (in Chinese): "✅ 测试用例生成计划已写入 `{local_code_path_1}/test-specs/.../test-plan.md`，共 N 个 Task。" If `{local_code_path_2}` exists, also mention: "已同步至 `{local_code_path_2}/test-specs/`。" Then: "\n\n**建议下一步：** 运行 `/test-case-sdd-executing-plan` 自动执行计划。"
