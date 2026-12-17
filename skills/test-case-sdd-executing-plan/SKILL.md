---
name: test-case-sdd-executing-plan
description: "测试用例生成的第三步：按计划逐个 Task 执行，生成测试用例文件。支持断点续执行。当用户要求执行测试计划或生成测试用例时触发此 skill。"
disable-model-invocation: true
---
# Test Case Executing Plans — Execution Phase

## Overview

Load a test-plan.md, execute all Tasks in order to completion, verify each step, and report results. Each Task generates test cases for one functional point only, ensuring narrow scope and minimal hallucination. All `test-specs/` references use `{local_code_path_1}` as the primary working directory, with output synced to `{local_code_path_2}` if provided. **Supports multi-directory parallel code reading via subAgents.** Non-Acceptance Tasks execute in parallel via subAgents (MAX_CONCURRENT = 4), Acceptance Task runs serially after all parallel tasks complete.

**Core principle:** Autonomous execution — run all Tasks to completion without manual batch pauses.

**Announce at start:** "我正在使用 test-case-sdd-executing-plan 技能来执行此测试用例生成计划。"

## Step 0: Model Check

Check whether the current model is Opus. If IS Opus, output the following plain text message and continue immediately (non-blocking):

```
⚠️ 当前模型是 Opus，测试用例生成任务不需要 Opus 级别的推理能力，建议切换到更快的模型以提升执行效率。输入 /model 切换模型。
```

## Step 1: Confirm Code Directory Paths

### Try Reading Cache First

Attempt to read `~/.claude/tmp/codebase_paths.md`.

**Cache hit:** parse `local_code_path_1` (and `local_code_path_2` if present). Use `AskUserQuestion` tool with:

- **question:** "检测到已记录路径：`{local_code_path_1}`（, `{local_code_path_2}`）。是否使用该路径？⚠️ 请确保代码仓库已切换到 prod 分支，以保证分析的是生产环境代码。"
- **option 1 label:** "使用缓存路径" — description: "直接使用已缓存的代码目录路径"
- **option 2 label:** "输入新路径" — description: "输入本地代码仓库文件夹绝对路径，支持多个仓库（通常需要输入前、后端代码仓库所在的本地目录路径）"

If user selects option 1, store values, verify `{local_code_path_1}/test-specs/global/` exists, proceed to Step 2.

**Cache miss or option 2:** Use `AskUserQuestion` tool with:

- **question:** "请提供本地代码目录路径（支持 1-2 个，逗号分隔）⚠️ 请确保代码仓库已切换到 prod 分支，以保证分析的是生产环境代码。"
- **option 1 label:** "{CWD}（当前工作目录）" — description: "使用当前工作目录"
- **option 2 label:** "输入路径" — description: "输入本地代码仓库文件夹绝对路径，支持多个仓库（通常需要输入前、后端代码仓库所在的本地目录路径）"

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

## Step 2: Plan Selection

### If a path argument is provided

- Use it directly as the plan file path
- Read the file and proceed to Step 3

### If no path argument is provided

1. Scan `{local_code_path_1}/test-specs/` for all files matching `testcase_*/test-plan.md`
2. Sort by directory name (testcase directories contain dates, so alphabetical sort = chronological order)
3. Present the **3 most recent** plans via `AskUserQuestion`:
   - Each option shows the directory name and plan title (first heading)
   - User can also type a custom path via "Other"
4. Read the selected `test-plan.md`

After reading the plan file, the code file paths in "涉及文件" sections indicate which files to read from `{local_code_path_1}` and/or `{local_code_path_2}`.

## Step 3: Resume Detection & Pre-Execution Confirmation

### Resume Detection

After reading the plan, scan all checkbox markers (`- [ ]` and `- [x]`) in the file:

- **If any `- [x]` exists** → this is a **resumed execution**:

  - Skip Pre-Execution Confirmation entirely
  - Scan ALL Tasks and collect two lists:
    - `pending_parallel_tasks`: non-Acceptance Tasks that still contain at least one `- [ ]` step
    - `acceptance_task`: the final Task with `End-to-end verification`
  - Print: "从断点恢复执行。将并行执行 Task {numbers}（共 {count} 个），跳过已完成 Task。"
  - Proceed directly to Step 4 with these two lists
- **If all checkboxes are `- [ ]`** → this is a **fresh execution**, proceed with Pre-Execution Confirmation below.

### Pre-Execution Confirmation (fresh execution only)

Display a summary:

- **Feature name** (from plan title)
- **Total Tasks** (count of Task sections)
- **并行 Task**: list non-Acceptance Tasks (e.g., "Task 1-5")
- **串行 Task**: Acceptance Task
- **Key files** to be created or modified

Use `AskUserQuestion` with options:

- "开始执行" — proceed to execution
- "取消" — abort

Only proceed if user selects "开始执行".

## Step 4: Parallel Execution Loop

Execute non-Acceptance Tasks **in parallel** using subAgents, then run Acceptance Task inline.

**MAX_CONCURRENT = 4**

### 4A. Task Classification

Scan the plan file and categorize all Tasks:

- `completed_tasks`: Tasks where ALL checkboxes are `- [x]` → skip
- `pending_parallel_tasks`: Non-Acceptance Tasks with at least one `- [ ]` → parallel subAgent
- `acceptance_task`: The final Task with `End-to-end verification` → serial, after all parallel tasks

Print: "并行执行: Task {numbers} ({count} subAgents)，跳过已完成: Task {numbers}"

### 4B. Parallel Dispatch (全量并行)

For each Task in `pending_parallel_tasks`:

1. Build a self-contained subAgent prompt (see SubAgent Prompt Template below)
2. Launch all subAgents simultaneously using multiple Agent tool calls in a **single message**
3. If `pending_parallel_tasks` > MAX_CONCURRENT, split into batches:
   - Batch 1: first MAX_CONCURRENT Tasks → launch, wait for ALL to return
   - Batch 2: remaining Tasks → launch, wait for ALL to return
   - Repeat until all dispatched

Each subAgent:

- Reads its own analysis section, code files, rule modules independently
- Generates test cases and writes to its own output file
- Performs self-check verification internally (max 5 retries)
- Returns structured result (see Return Format below)

**SubAgent Prompt Template:**

Construct each subAgent prompt with this structure:

```
You are executing Task {N}: {功能点名称} of a test case generation plan.

## Task Scope
- Feature point: {功能点名称}
- Analysis section: Read section F0{N} from `{analysis.md absolute path}`
- Source code files (READ ONLY THESE — never full codebase scan):
  - {file_path_1}
  - {file_path_2}
  - ...
- Rule modules to apply:
  - {module_path_1}
  - {module_path_2}
  - ...
- Output file: `{local_code_path_1}/test-specs/testcase_*/testcases/Task{N}_*.md`
- {If local_code_path_2 exists:} Sync output to: `{local_code_path_2}/test-specs/testcase_*/testcases/Task{N}_*.md`

## Execution
1. Read the F0{N} section from analysis.md — note [ARCH], [GAP], [RISK] tags
2. Read ONLY the listed source code files (narrow scope)
3. Read and apply the listed rule modules
4. Generate functional test cases:
   - Functional test style (user operation perspective)
   - 22-column format (all 22 columns present)
   - [ARCH] items → integration failure test scenarios
   - [GAP] items → expected behavior test cases
   - Tag: [PRD], [CODE], [GAP], [RISK], [ARCH]
5. Write test cases to the output file
6. {If local_code_path_2:} Copy output to sync path

## Self-Check (max 5 retry rounds)
{For each check step from the Task's 检查步骤:}
- {check description}
If any check fails → analyze, fix, rewrite. Max 5 rounds.

## Return Format (mandatory)
Return EXACTLY this format at the end:
TASK_RESULT: COMPLETED | BLOCKED
TASK_NUMBER: {N}
OUTPUT_FILE: {absolute path}
TEST_CASE_COUNT: {number}
CHECKS_PASSED:
- {check 1}
- {check 2}
CHECKS_FAILED:
- {none, or list if BLOCKED}
ERROR_MESSAGE: {empty if COMPLETED, description if BLOCKED}

Do NOT interact with the user. Return results only.
```

### 4C. Result Collection & Plan File Update

After ALL subAgents return:

1. Parse each subAgent's structured result
2. For each COMPLETED task:
   - Update ALL checkboxes (执行步骤 + 检查步骤) for that Task to `- [x]`
   - Record: `{output file path}` and `{test case count}`
3. For each BLOCKED task:
   - Update checkboxes for steps that passed → `- [x]`
   - Leave failed check step checkboxes as `- [ ]`
   - Record blocking info

⚠️ **Only the main agent writes to the plan file.** SubAgents never touch it — this avoids all concurrent write conflicts.

### 4D. Blocking Check

If ANY subAgent returned BLOCKED:

1. Print blocking info for each blocked Task
2. Skip Acceptance Task entirely
3. Proceed directly to Step 6 (Resource Cleanup)

### 4E. Acceptance Task (Serial)

If ALL parallel tasks completed successfully:

1. Execute Acceptance Task inline (main agent, sequential)
2. Process each `- [ ]` step under `执行步骤:` and `End-to-end verification:` in order
3. After completing each step, **immediately** update the plan file: change `- [ ]` to `- [x]`
4. **Skip** steps already marked `- [x]` (resumed execution scenario)
5. Handle check failures: analyze, fix, re-run (max 5 retry rounds)
6. If blocked → proceed to Step 6
7. If completed → proceed to Step 7

### Execution step specifics (Test Case Generation)

Each execution step produces test cases following these rules:

1. **Narrow scope reading**: only read the code files specified in the Task's "涉及文件" section. Never do a full codebase scan.

   **Multi-directory code reading:** When a Task's "涉及文件" spans both `{local_code_path_1}` and `{local_code_path_2}`, include files from both directories in the subAgent prompt. The subAgent handles reading from both paths independently.

   **Single-directory:** read all files as specified in the Task.
2. **Read rule modules**: load the modules referenced in the Task (e.g., `shared-files/modules/前端测试.md`)
3. **Read analysis context**: read the relevant section from `analysis.md`. Pay attention to `[ARCH]` tags (architecture/integration risks), the "外部依赖" row in the code map, and the "关联模块/依赖" column in the functional point table — these indicate integration points, middleware dependencies, and cross-service boundaries that need dedicated test scenarios.
4. **Generate functional test cases**: write test cases in the 22-column format with **functional test style** (user operation perspective, not API call perspective). For items tagged `[ARCH]`, ensure test cases cover integration failure scenarios (e.g., middleware unavailability, cross-service timeout, async message loss).
5. **Write to file**: save to `testcases/TaskN_功能点名称.md`. After writing, if `{local_code_path_2}` exists, sync the testcase file to `{local_code_path_2}/test-specs/` (mirror the same relative path).
6. **Update checkpoint**: immediately mark the step as `- [x]` in the plan file (main agent only)

## Step 5: Blocking → Immediate Stop

When blocked (5 retries exhausted on any verification item):

1. **Stop entire execution immediately** — do NOT skip to the next Task
2. Proceed directly to Step 6

## Step 6: Resource Cleanup

**Always runs — whether execution completed successfully or was blocked.**

Terminate all background services started during execution (e.g., dev servers, databases). Also terminate any still-running subAgents if execution was blocked early. During execution, implicitly track PIDs of any background processes started by this skill.

Use escalating kill strategy for each process:

1. `kill $PID` (SIGTERM)
2. Wait 2 seconds, check with `kill -0 $PID`
3. If still alive → `kill -9 $PID` (SIGKILL)
4. If port still occupied → `fuser -k PORT/tcp`

**Only clean up processes started by this skill** — never touch pre-existing services.

Output one-line summary: `已清理 N 个进程。` or `无需清理。` On partial failure, append: `（N 个未能清理，请手动处理）`

## Step 7: Execution Summary

Print a concise summary after completion or blocking.

**Read requirement type:** Before printing the summary, read the `analysis.md` file from the current testcase directory and look for `**需求类型:**` in the header to determine the requirement type.

```
## 执行摘要
- 任务: X 完成 / Y 总计
- 并行执行: Task {1}-{N-1} ({count} subAgents) | 串行执行: Acceptance Task
- 新建文件: [列表]
- 修改文件: [列表]
- 🧹 资源清理: 已清理 N 个进程 | 无需清理 | （N 个未能清理，请手动处理）
```

**Next step suggestion based on requirement type:**

- If **需求类型: 存量改动** → `- 💡 **建议下一步：** 运行 \`/test-case-sdd-regression\` 生成回归测试用例`
- If **需求类型: 新需求** or not found → `- 💡 **建议下一步：** 运行 \`/test-case-sdd-plan-human-verify\` 生成人工验收清单`

If blocked, also include:

```
## 阻塞信息
- 任务: [Task 编号和名称]
- 验证项: [失败的检查项]
- 最后错误: [简要描述]
```

## Functional Test Style Enforcement

Throughout execution, enforce this rule strictly:

**Correct (Functional Test Style) Example:**

```
【1】进入增值服务-装卸服务单页面
【2】点击【导入】按钮，打开导入弹框
【3】上传装卸服务模板文件
【4】点击【提交】
```

**Incorrect (API Test Style — DO NOT USE):**

```
【1】发送 POST /api/order/import 请求
【2】请求体包含 templateFile 字段
【3】验证返回状态码 200
```

When generating test cases, always frame test steps from the user's perspective (what they click, type, see), even when validating backend logic.

## 22-Column Output Format

Every generated test case file MUST use this exact format:

| 序号 | ID | *用例标题 | 前置条件 | *测试步骤 | *预期结果 | 优先级 | *用例目录 | *用例类型 | *执行方式 | 关联故事编号 | 来源共享用例 | 关联史诗编号 | 描述 | 标签 | 编写方式 | 关联自动化脚本数 | 所属项目 | 更新人 | 更新时间 | 创建人 | 创建时间 |
| ---- | -- | --------- | -------- | --------- | --------- | ------ | --------- | --------- | --------- | ------------ | ------------ | ------------ | ---- | ---- | -------- | ---------------- | -------- | ------ | -------- | ------ | -------- |

All 22 columns must be present. Empty columns use `| |`.

**Cell line-break rule:** 前置条件、测试步骤、预期结果列中，每个步骤（【1】…【2】…）之间必须用 `<br>` 分隔，确保渲染时每步独占一行。

**Example row:**
| 1 | | 导入装卸服务单 | 已登录系统<br>已进入增值服务页面 | 【1】进入增值服务-装卸服务单页面<br>【2】点击【导入】按钮，打开导入弹框<br>【3】上传装卸服务模板文件<br>【4】点击【提交】 | 【1】弹出导入弹框<br>【2】显示上传区域<br>【3】文件上传成功<br>【4】提示导入成功 | P1 | | 功能测试 | 手工 | | | | | [PRD] | | | | | | | |

**Column 15 (标签) usage:** Use tags from PRD-code cross-validation to classify test cases: `[PRD]`, `[CODE]`, `[GAP]`, `[RISK]`, `[ARCH]`. The `[ARCH]` tag marks test cases derived from architecture/integration risks identified in `analysis.md`. A test case may carry multiple tags.

## Rules

- **Model check at start** — if Opus is detected, output plain text suggestion to switch to a faster model; non-blocking, always continue
- **No external skill dependencies** — this skill is fully self-contained
- **No batch-review pauses** — run all Tasks continuously
- **No git operations** — no branch, commit, merge, or push
- **Follow plan steps exactly as written**
- **Never skip verifications**
- **Stop when blocked, don't guess**
- **Two-state checkboxes only**: `- [ ]` (pending) and `- [x]` (completed)
- **Narrow scope reading** — never scan code files outside the Task's specified scope
- **Functional test style** — all test steps must be user operation perspective
- **22-column format** — all output files must use the full 22-column template
- **Cell line breaks** — 前置条件、测试步骤、预期结果列中多步骤之间必须使用 `<br>` 换行
- **Checkpoint via file state** — plan file's checkbox state serves as resume mechanism
- **Parallel execution** — non-Acceptance Tasks run as parallel subAgents (MAX_CONCURRENT = 4 per batch)
- **SubAgents never write the plan file** — only the main agent updates checkboxes after collecting all results
- **Acceptance Task is always serial** — runs inline after all parallel tasks complete

## Termination

When execution completes (or is blocked):

Output to the user (in Chinese):

If completed:
"✅ 测试用例生成完成。共生成 N 条用例，保存在 `{local_code_path_1}/test-specs/.../testcases/` 目录下，合并文件为 `{local_code_path_1}/test-specs/.../测试用例_完整.md`。"

If blocked:
"⚠️ 测试用例生成被阻塞。已完成 X/Y 个 Task。阻塞信息见上方摘要。"

Always suggest next step based on requirement type (read `analysis.md` header for `**需求类型:**`):

- If **存量改动** → suggest `/test-case-sdd-regression`
- If **新需求** or not found → suggest `/test-case-sdd-plan-human-verify`
