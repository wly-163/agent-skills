# Spec Plan Template

## Generation Guide

Read a `spec-design.md` document and generate a single deliverable:

**`spec-plan.md`** — step-by-step execution plan. Each Task contains execution steps and a corresponding verification checklist.

Principles: DRY, YAGNI, Deterministic, Context-rich, Test-driven. Keep plans concise — describe intent and key logic, not boilerplate. Write definitive instructions. Every Task starts with a Background section. Every Task ends with unit tests.

## Plan Structure

Use this template to generate `spec-plan.md`. All plan content is written in Chinese.

````markdown
# [功能名称] 执行计划

**目标:** [一句话描述]

**技术栈:** [关键技术/库]

**设计文档:** [spec-design.md 的相对路径]

## 改动总览

[3-5 lines covering:
- 本次改动涉及哪些文件/模块，为什么这样分组
- 各 Task 之间的依赖关系（如 "Task 1 创建数据模型，Task 2 的服务层依赖它"）
- 关键设计决策及依据（如 "经代码分析确认 XX 方法已存在，采用修改而非新建"）]

---

### Task 0: 环境准备

**背景:**
确保构建和测试工具链在当前开发环境中可用，避免后续 Task 因环境问题阻塞。

**执行步骤:**
- [ ] 验证构建工具可用
  - [根据项目实际情况动态生成]
- [ ] 验证测试工具可用
  - [根据项目实际情况动态生成]

**检查步骤:**
- [ ] 构建命令执行成功
  - `project-specific build command`
  - 预期: 构建成功，无错误
- [ ] 测试命令可用
  - `project-specific test command (dry run or existing tests)`
  - 预期: 测试框架可用，无配置错误

---

### Task N: [组件/模块名称]

**背景:**
[业务语境] — 本 Task 实现什么用户可感知的功能或解决什么问题
[修改原因] — 当前代码状态 vs 期望状态的差距
[上下游影响] — 本 Task 的输出被哪些 Task/模块依赖，本 Task 依赖哪些前置 Task 的输出

**涉及文件:**
- 新建: `exact/path/to/file.ts`
- 修改: `exact/path/to/existing.ts`

**执行步骤:**
- [ ] [做什么] — [为什么]
  - 位置: `file:method()` (~L行号, 在 XX 之后)
  - [关键逻辑/伪代码片段]
- [ ] [下一步]
  - 位置: ...
  - ...
- [ ] 为本 Task 核心逻辑编写单元测试
  - 测试文件: `exact/path/to/test-file`
  - 测试场景:
    - [场景1]: [输入] → [预期输出/行为]
    - [场景2]: [输入] → [预期输出/行为]
  - 运行命令: `test runner command targeting this test file`
  - 预期: 所有测试通过

**检查步骤:**
- [ ] 检查描述
  - `可执行的验证命令`
  - 预期: 预期输出描述
- [ ] 另一个检查
  - `curl/grep/script 命令`
  - 预期: 一句话描述预期输出

---

### Task [last]: [功能名称] 验收

**前置条件:**
- 启动命令: `exact start command`
- 测试数据准备: `setup command or steps`
- 其他环境准备...

**端到端验证:**

1. 运行完整测试套件确保无回归
   - `project-specific full test suite command`
   - 预期: 全部测试通过
   - 失败排查: 检查各 Task 的测试步骤

2. [场景描述]
   - `curl/script 验证命令`
   - 预期: 预期结果描述
   - 失败排查: 检查 Task N [相关模块名称]

3. [另一个场景]
   - `curl/script 验证命令`
   - 预期: 预期结果描述
   - 失败排查: 检查 Task N [相关模块名称]

4. [下一个场景]
   - ...
````

## Review Output Format

After all Tasks are written to `spec-plan.md`, output these two tables for user review (do NOT repeat full plan content — it's already in the file):

**Summary table** (single row, deduplicate file counts — a file touched by multiple Tasks is counted once):

| 功能 | Task 数量 | 新增文件数 | 修改文件数 |
|------|-----------|------------|------------|
| [spec title] | N | X | Y |

**Task list table** (built from the Task summary lines retained during Phase B + Phase C):

| Task | 名称 | 执行概要 | 测试概要 | 验收概要 |
|------|------|----------|----------|----------|
| 0 | 环境准备 | Build + test toolchain | N/A | N/A |
| 1 | [name] | ≤30 char summary | [test file or "N/A"] | ≤30 char summary |
| **N** | **[功能名称] 验收** | **完整测试套件 + 端到端** | **完整套件运行** | **N 个场景** |
