---
name: test-case-sdd-brainstorming
description: "测试用例生成的第一步：分析 PRD 和代码，生成测试分析文档。必须在生成测试用例之前执行。当用户要求生成测试用例、测试点、测试方案时触发此 skill。"
disable-model-invocation: true
---

# Test Case Brainstorming — Analysis Phase

## Overview

Help turn a PRD + code directory into a fully formed test analysis through collaborative dialogue. This phase focuses exclusively on **analysis** — identifying test dimensions, mapping code structure, cross-validating PRD vs implementation, and breaking down functional test points. **No test cases are generated in this phase.**

Start by checking the model, confirming code directory paths (supports 1-2 local directories), then determine intent (new or update), load global context, validate inputs (PRD and code are both mandatory), extract and confirm functional test points, analyze code by functional point (with parallel subAgent analysis for multi-directory), perform PRD-code cross-validation, then write the analysis doc.

<HARD-GATE>
在完成分析文档并获得用户确认之前，不得生成任何测试用例。本 skill 只做分析，不做用例生成。
</HARD-GATE>

## Anti-Pattern: "This Is Too Simple To Need Analysis"

Every test case generation goes through this process. Even a single form or API deserves structured analysis. "Simple" features are where unexamined assumptions cause the most missed test points.

## Checklist

You MUST create a task for each of these items and complete them in order:

0. **Model check** — detect if current model is Opus; if NOT Opus, output plain text suggestion (non-blocking: continue regardless)
1. **Confirm code directory paths** — first try reading `~/.claude/tmp/codebase_paths.md` for cached paths, then confirm or collect manually.

   **Cache hit (file exists):** parse `local_code_path_1` (and `local_code_path_2` if present). Use `AskUserQuestion` tool with:
   - **question:** "检测到已记录路径：`{local_code_path_1}`（, `{local_code_path_2}`）。是否使用该路径？⚠️ 请确保代码仓库已切换到 prod 分支，以保证分析的是生产环境代码。"
   - **option 1 label:** "使用缓存路径" — description: "直接使用已缓存的代码目录路径"
   - **option 2 label:** "输入新路径" — description: "输入本地代码仓库文件夹绝对路径，支持多个仓库（通常需要输入前、后端代码仓库所在的本地目录路径）"

   If user selects option 1, store cached values and skip to Step 2.

   **Cache miss or manual collection:** Use `AskUserQuestion` tool with:
   - **question:** "请提供本地代码目录路径（支持 1-2 个，逗号分隔）。每个路径下的 test-specs/ 目录将用于存放分析文档。⚠️ 请确保代码仓库已切换到 prod 分支，以保证分析的是生产环境代码。"
   - **option 1 label:** "{CWD}（当前工作目录）" — description: "使用当前工作目录"
   - **option 2 label:** "输入路径" — description: "手动输入本地代码仓库绝对路径"

   Parse input: first path → `{local_code_path_1}`, second (if any) → `{local_code_path_2}`. Trust user input unconditionally.

   **Check test-specs/global/ exists:** if `{local_code_path_1}/test-specs/global/` does NOT exist, display "未检测到 test-specs/global/ 目录，请先运行 `/test-case-sdd-global-init` 初始化测试上下文。" and **stop**.

   **Write cache** to `~/.claude/tmp/codebase_paths.md`:
   ```yaml
   ---
   local_code_path_1: {local_code_path_1}
   local_code_path_2: {local_code_path_2}
   updated_at: {YYYY-MM-DD}
   ---
   ```
   Omit `local_code_path_2` if only one path. Create `~/.claude/tmp/` if needed.

2. **Determine intent** — use AskUserQuestionTool to ask: "新建测试分析" or "更新已有分析"
   - **新建测试分析**: scan `test-specs/` for existing `testcase_YYYYMMDD_*` folders with today's date, find the max sequence number, auto-generate next `testcase_YYYYMMDD_F{NNN}`, then AI generates a kebab-case topic (max 5 words) and asks user to confirm/modify via AskUserQuestionTool
   - **更新已有分析**: scan `test-specs/` for all `testcase_*` folders; if ≤4, list them as AskUserQuestionTool options; if >4, show the most recent 3-4 as options (user can input via "Other")
3. **Determine requirement type** — use AskUserQuestionTool to ask:
   - **question:** "请确认需求类型"
   - **option 1 label:** "新需求" — description: "全新功能开发，无已有代码基础"
   - **option 2 label:** "存量改动" — description: "对已有功能的修改、优化、重构"
   - Store result as `{requirement_type}` (新需求 or 存量改动)
   - This will be written to `analysis.md` header in Step 8
4. **Check existing doc** — check if `test-specs/testcase_YYYYMMDD_FNNN_topic/analysis.md` exists; if so, read it for smart-merge later
5. **Explore project context** — read `{local_code_path_1}/test-specs/global/` docs
   - Read `{local_code_path_1}/test-specs/global/architecture.md` to understand project architecture, integration topology, data flows, and middleware — these directly inform test dimensions and risk areas
   - Read `{local_code_path_1}/test-specs/global/features.md` to understand already-identified functional points and cross-module dependencies
   - Read `{local_code_path_1}/test-specs/global/test-strategy.md` to understand output norms
   - Read `{local_code_path_1}/test-specs/global/modules-index.md` to know available test rule modules
6. **Input validation + information gathering** — MUST validate both inputs before proceeding
   - **PRD is mandatory**: if not provided, ask via AskUserQuestionTool
   - **Code directory is mandatory**: verify `{local_code_path_1}` is set (collected in Step 1). If not provided, re-prompt via AskUserQuestionTool.
   - **Information gap questions**: whenever a data dictionary, external interface, enum value, config switch, or any other ambiguous information is encountered during analysis, immediately ask the user to clarify (max 2 related questions at a time via AskUserQuestionTool)
7. **Functional point extraction and confirmation** — extract functional points from PRD, cross-reference with features.md, present list to user for confirmation/modification via AskUserQuestionTool
8. **Present analysis results section by section** — if multi-directory mode, launch subAgents in parallel for code analysis first (see "Code Analysis by Functional Point"), then merge results; for each functional point, present code analysis and PRD-code cross-validation results, get user approval via AskUserQuestionTool after each section
9. **Write analysis doc** — save to `{local_code_path_1}/test-specs/testcase_YYYYMMDD_FNNN_topic/analysis.md`
   - New doc: write directly
   - Existing doc: show change summary, get confirmation via AskUserQuestionTool, then overwrite with smart-merged content
   - When `{local_code_path_2}` exists, also sync the analysis doc to `{local_code_path_2}/test-specs/testcase_YYYYMMDD_FNNN_topic/analysis.md`
10. **Termination** — output suggestion to run `/test-case-sdd-writing-plan`

## Process Flow

```dot
digraph brainstorming {
    "Model check" [shape=box];
    "Confirm code\ndirectory paths" [shape=diamond];
    "Determine intent\n(new/update)" [shape=diamond];
    "Auto-generate ID + confirm topic" [shape=box];
    "Select existing" [shape=box];
    "Check existing doc" [shape=box];
    "Explore project context\n(read global docs)" [shape=box];
    "Input validation\n(PRD + Code)" [shape=diamond];
    "Functional point\nextraction" [shape=diamond];
    "Present analysis\nsection by section" [shape=box];
    "Write analysis doc" [shape=box];
    "Termination" [shape=box];

    "Model check" -> "Confirm code\ndirectory paths";
    "Confirm code\ndirectory paths" -> "Determine intent\n(new/update)" [label="valid paths\n+ test-specs/ exists"];
    "Confirm code\ndirectory paths" -> "Confirm code\ndirectory paths" [label="missing path", style=dashed];
    "Determine intent\n(new/update)" -> "Auto-generate ID + confirm topic" [label="new"];
    "Determine intent\n(new/update)" -> "Select existing" [label="update"];
    "Auto-generate ID + confirm topic" -> "Check existing doc";
    "Select existing" -> "Check existing doc";
    "Check existing doc" -> "Explore project context\n(read global docs)";
    "Explore project context\n(read global docs)" -> "Input validation\n(PRD + Code)";
    "Input validation\n(PRD + Code)" -> "Functional point\nextraction" [label="both provided"];
    "Input validation\n(PRD + Code)" -> "Input validation\n(PRD + Code)" [label="missing input", style=dashed];
    "Functional point\nextraction" -> "Present analysis\nsection by section";
    "Present analysis\nsection by section" -> "Write analysis doc";
    "Write analysis doc" -> "Termination";
}
```

## Input Validation (Mandatory)

**Both PRD and code directory are mandatory. Neither can be skipped.**

| Detection Result | Action |
| ---------------- | ------ |
| PRD not provided | Ask via AskUserQuestionTool: "请提供 PRD/需求文档，我需要结合业务需求才能准确分析测试维度。仅提供代码无法确定测试范围。" |
| 代码目录未提供 (`{local_code_path_1}` not set) | Ask via AskUserQuestionTool: "请提供本地代码目录路径。我需要结合代码分析业务逻辑、提取精确的校验规则和分支路径，才能生成高覆盖率的测试用例。" |

## Database Operations — Use `/mysql-query` Skill

When database-related information is needed during analysis, **always use the `/mysql-query` skill** to fetch actual DDL, table structure, field types, constraints, and data字典 values from the database. Do NOT guess or assume database schema.

**When to invoke `/mysql-query`:**
- Need table DDL or column definitions
- Need to understand field constraints (NOT NULL, DEFAULT, etc.)
- Need data字典 enum values or switch field options
- Need to verify foreign key relationships
- Need to understand index structure
- Need database field type mapping to Java/Code types

**How to use:** When you encounter a database-related gap, invoke `/mysql-query` skill inline to query the actual database schema, then incorporate the results into your analysis.

---

## Information Gap Questions

During code analysis, if any of the following are encountered, immediately ask the user (max 2 at a time):

| Gap Type | Question Example |
| -------- | ---------------- |
| Data dictionary referenced but values unknown | "代码引用了数据字典 `ORDER_FILE_CONTROL`，但我无法读取该字典的具体值。请提供该字典中开关字段的可选值及其业务含义。" |
| External API called without documentation | "代码调用了外部系统接口（如 `/api/external/xxx`），但缺少该接口的行为定义。请提供接口说明或告知预期行为。" |
| Enum value without Chinese meaning | "代码中存在枚举值（如 `OrderStatus.PENDING`），但枚举注释没有说明每个值的中文业务含义。请告知每个枚举值对应的状态。" |
| Dynamic SQL field with unknown constraints | **Use `/mysql-query`** — query DDL directly instead of asking user |
| Config switch with unknown value | "代码中通过 `@Value(\"${xxx.switch}\")` 读取配置，但无法确定该配置在测试环境的值。请告知该开关的实际值及其对业务逻辑的影响。" |
| Ambiguous PRD description | "PRD 描述为'合理时间内完成审核'，但未给出具体时间要求。请确认审核时效的具体标准。" |
| Incomplete role list | "代码中包含角色权限校验（@PreAuthorize），但只看到了部分角色。请提供完整的角色列表及各角色的权限范围。" |
| Incomplete state machine | "代码中状态字段有多种取值，但我无法确定所有状态及其合法转换路径。请提供完整的状态枚举和状态机流转规则。" |

> **Core principle: anything I cannot confirm from PRD and code must be asked. Never guess or assume.**

## Functional Point Extraction

From the PRD, extract all functional test points. For each point, record:
- **Point name** (e.g., "新增订单", "订单审核")
- **Involved pages** (e.g., "新增订单页")
- **Involved APIs** (e.g., "POST /api/order")
- **Involved database tables** (e.g., "order_main")
- **Priority** (P0/P1/P2/P3)
- **Complexity** (High/Medium/Low)

Cross-reference with `{local_code_path_1}/test-specs/global/features.md` to identify overlap or gaps.

Additionally, cross-reference with `{local_code_path_1}/test-specs/global/architecture.md`:
- Identify which external systems/services (from the integration topology table) are involved in each functional point
- Identify which middleware (Redis/MQ/ES) is used by each functional point
- Flag functional points that span data flow boundaries (sync→async transitions, cross-service calls) as higher complexity

Present the full list to the user via AskUserQuestionTool for confirmation/modification.

## Code Analysis by Functional Point

For each functional point, perform targeted analysis (NOT full codebase scan).

**Single-directory mode** (only `{local_code_path_1}` provided): analyze inline as the main agent.

**Multi-directory mode** (`{local_code_path_2}` also provided): launch **two subAgents in parallel** (using the Agent tool) to analyze each directory concurrently. Each subAgent returns structured results that the main agent merges.

### SubAgent Dispatch (Multi-Directory Only)

For each directory, use the following prompt template (replacing `{local_code_path_N}` with the actual path):

> You are analyzing the codebase at `{local_code_path_N}` for the following functional points: {list of confirmed functional point names from Step 6}.
> For each functional point, analyze the code structure and record entry points, business logic, parameter constraints, conditional branches, exception handling, state transitions, external calls, and middleware usage as applicable.
> Output a structured summary per functional point.
> Do NOT interact with the user. Return results only.

### Result Merge (Multi-Directory Only)

After both subAgents return, the main agent merges results per functional point:
- Combine entry points, parameter constraints, branch paths, exception paths, state transitions, and external calls from both directories
- The main agent then performs the steps below using the merged data

### Analysis Steps (All Modes)

1. **Identify entry points**: scan Controller/Handler and routes/pages for endpoints related to this functional point
2. **Trace business logic**: from Controller → Service → DAO, record:
   - Parameter constraints (from validation annotations)
   - Conditional branches (if/else/switch)
   - Exception handling paths
   - State transitions (if applicable)
   - External service calls (identify from `{local_code_path_1}/test-specs/global/architecture.md` integration topology)
   - Middleware interactions (cache read/write, MQ publish/consume, ES index/query)
3. **Identify test dimensions**: which of the 8 test modules apply to this functional point
4. **Assess integration risk**: using `{local_code_path_1}/test-specs/global/architecture.md`, flag:
   - Cross-service data flow boundaries (sync/async transitions)
   - Middleware failure scenarios (cache miss, MQ message loss, ES index lag)
   - Idempotency requirements at integration points

## PRD-Code Cross-Validation

| Mapping Result | Meaning | Tag |
| -------------- | ------- | --- |
| ✅ PRD has, code has | Requirement implemented in code | [PRD] |
| ❌ PRD has, code missing | Requirement not implemented | [GAP] (needs confirmation) |
| ⚠️ PRD-code mismatch | Implementation differs from PRD description | [GAP] (needs clarification) |
| [CODE] Code has, PRD missing | Code has logic not mentioned in PRD | [CODE] |
| [RISK] Potential risk | Concurrency, transaction, or security concern | [RISK] |
| [ARCH] Architecture concern | Integration/middleware risk from architecture context | [ARCH] |

## Analysis Document Template

```markdown
# 测试分析: YYYYMMDD_FNNN - topic

## 需求概述
{一句话描述被测功能的业务背景}

**需求类型:** 新需求 / 存量改动

## 输入信息
- **PRD:** {文件路径或描述}（✅ 已提供 / ❌ 未提供）
- **代码目录 1:** `{local_code_path_1}`
- **代码目录 2:** `{local_code_path_2}`（如有）
- **项目:** {项目名称}

## 功能点清单

| 编号 | 功能点名称 | 涉及页面 | 涉及API | 涉及数据库表 | 关联模块/依赖 | 优先级 | 复杂度 |
|------|-----------|---------|---------|-------------|--------------|--------|--------|
| F01  | {名称}   | {页面}  | {API}   | {表名}      | {外部服务/中间件} | P0     | 高     |
| F02  | ...       | ...     | ...     | ...         | ...         | ...    | ...    |

## 测试维度矩阵

| 功能点 | 前端测试 | 接口测试 | 数据库测试 | 安全测试 | 性能测试 | 鉴权测试 | 审计日志 |
|--------|---------|---------|-----------|---------|---------|---------|---------|
| F01    | ✅      | ✅      | ✅        | ❌      | ❌      | ✅      | ✅      |

## 各功能点详细分析

### F01: {功能点名称}

#### 业务规则（来自 PRD）
1. {规则1}
2. {规则2}

#### 代码地图
- **入口点:** {组件/Controller 路径} → {调用链}
- **外部依赖:** {调用的外部服务/中间件，来自 architecture.md 集成拓扑}

**参数约束表:**

| 参数名 | 类型 | 必填 | 校验规则 | 边界值 |
|--------|------|------|---------|--------|
| {name} | String | 是 | @NotBlank, @Size(max=100) | 空/100字/101字 |

**分支路径:**
1. `if ({条件A}) → {行为X}`
2. `else if ({条件B}) → {行为Y}`

**异常路径:**
1. `catch ({XxxException}) → 错误码 {ERROR_001}`

**状态流转**（如有）:
`{DRAFT} → {PENDING} → {APPROVED} → {COMPLETED}`

#### PRD-代码交叉验证
- [PRD] 已实现: {列出PRD中已实现的点}
- [CODE] PRD未提及: {列出代码中有但PRD未描述的点}
- [GAP] 存在差异: {列出PRD与代码不一致的点，需用户确认}
- [RISK] 风险点: {列出潜在风险}
- [ARCH] 架构风险: {来自 architecture.md 的集成/中间件/数据流风险点}

### F02: {功能点名称}
...

## 信息缺口与待确认事项

1. {缺口描述1}
2. {缺口描述2}

## 适用的测试规则模块

- `shared-files/modules/前端测试.md`
- `shared-files/modules/接口测试.md`
- `shared-files/modules/数据库测试.md`
- ...

---
*最后更新: YYYY-MM-DD*
```

## Termination

When the analysis doc is written, output:

```
✅ 测试分析文档已写入 `test-specs/testcase_YYYYMMDD_FNNN_topic/analysis.md`。

**建议下一步：** 运行 `/test-case-sdd-writing-plan` 生成测试用例执行计划。
```

Do NOT commit to git. Do NOT auto-invoke the next skill.

## Key Principles

- **Model detection at start** — check model and output plain text suggestion if not Opus; non-blocking, always continue
- **Use AskUserQuestionTool for all interactions** — never use plain-text questions; always the structured tool
- **Auto-generate IDs** — date + zero-padded sequence + AI-generated topic; user confirms via AskUserQuestionTool
- **Max 2 related questions at a time** — group closely related questions, don't overwhelm
- **Multiple choice preferred** — easier to answer than open-ended when possible
- **Chinese output for analysis docs** — analysis documents written in Chinese
- **Smart merge for existing docs** — read old doc, merge new content, rewrite
- **No image generation** — test analysis does not require visual illustrations
- **No test case generation** — this is analysis only; test cases are generated in executing phase
- **YAGNI ruthlessly** — focus only on the functional points in the PRD
- **Incremental validation** — present analysis section by section, get approval before moving on
- **Be flexible** — go back and clarify when something doesn't make sense
