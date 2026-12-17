---
name: test-case-sdd-global-init
description: "Initialize the test-specs/ directory with project architecture, core features, test strategy, and modules index. Scans the codebase to build test-specific context. 触发场景：用户首次为某个项目生成测试用例时，需要先运行此 skill 初始化测试上下文。"
disable-model-invocation: true
---
# Test Case SDD Global Init — First-Time Test Spec Initialization

## Overview

Initialize the `test-specs/` knowledge base by scanning the project codebase and generating a full set of global documents (architecture, features, test-strategy, modules-index). This establishes the test-specific context that subsequent brainstorming, planning, and execution skills depend on.

**Announce at start:** "我正在使用 test-case-sdd-global-init 技能来初始化测试用例 spec。"

**Manual trigger only** — this skill is never auto-invoked.

## Step 0: Model Check

Check whether the current model is Opus (check system prompt for model info). If NOT Opus, output the following plain text message and continue immediately (non-blocking):

```
⚠️ 当前模型不是 Opus，全局测试上下文初始化需要较强的理解和摘要能力，建议切换到 Opus。输入 /model 切换模型。
```

## Step 1: Ask for Code Directory Paths

**This step always runs first — never skip it.**

Use `AskUserQuestion` to ask the user for local code directory paths:

> "请提供本地代码目录路径。支持 1-2 个路径（逗号分隔），每个路径下都会创建 test-specs/ 目录。⚠️ 请确保代码仓库已切换到 prod 分支，以保证扫描到的是生产环境代码。"

Options:

1. `{CWD}（当前工作目录）`
2. "输入本地代码仓库文件夹绝对路径，支持多个仓库（通常需要输入前、后端代码仓库所在的本地目录路径）"

Parse the user input: first local path → `{local_code_path_1}`, second local path (if provided) → `{local_code_path_2}`.

Trust user input unconditionally — no path validation.

## Step 1.5: Path Caching

Write `~/.claude/tmp/codebase_paths.md` (create `~/.claude/tmp/` if needed):

```yaml
---
local_code_path_1: {local_code_path_1}
local_code_path_2: {local_code_path_2}
updated_at: {YYYY-MM-DD}
---
```

Omit `local_code_path_2` line if only one path was provided.

## Step 2: Existence Check

Check if `{local_code_path_1}/test-specs/` exists (and `{local_code_path_2}/test-specs/` if path_2 provided).

- **If any test-specs/ exists:** Display "test-specs/ 目录已存在，无需重复初始化。如需重新初始化，请先删除 test-specs/ 目录。" and **stop**.
- **If none exist:** proceed to Step 3.

## Step 3: Scan the Project

AI scans all code directories to build a comprehensive picture focused on test-relevant architecture:

- **仓库结构与模块边界:** 顶层目录结构、子模块划分
- **API endpoints:** infer from Controller/Handler/Router files and their annotations
- **Pages/UI components:** infer from frontend routes, pages/, views/, components/
- **Database entities:** infer from Entity/Model files, migration files, SQL schemas
- **Core business modules:** infer functional domains from directory structure and naming
- **系统集成点:** 外部服务调用（HTTP Client/Feign/RestTemplate 配置）、MQ producer/consumer、RPC 接口
- **中间件使用:** Redis/缓存配置、MQ topic 配置、ES 索引配置、定时任务调度

**Multi-directory scanning:** When `{local_code_path_2}` is provided, use the Agent tool to launch **one subAgent per directory** in parallel for scanning. Main agent merges all subAgent scan results into a unified outline.

Also prompt the user for the project's name and key business context.

## Step 4: Generate Outline and Confirm with User

Present an outline of ALL documents to be generated (directory structure + core points for each document). Use `AskUserQuestion` to let the user confirm or request modifications in one go.

Outline format example:

```
📋 测试 Spec 初始化大纲

test-specs/
├── global/
│   ├── architecture.md   — 项目架构（概述、仓库结构、集成拓扑、数据流、中间件）
│   ├── features.md       — 核心功能点梳理（从代码扫描推断）
│   ├── test-strategy.md  — 通用测试策略（优先级、覆盖原则、22列模板）
│   └── modules-index.md  — 可用测试规则模块索引
```

Fill in the `...` placeholders with actual discovered information from the scan.

If user selects "需要修改", ask what to change, adjust the outline, re-confirm.

## Step 5: Generate All Documents

After user confirms the outline, generate ALL documents in one batch — no per-document confirmation.

For **each** code directory (`{local_code_path_1}`, and `{local_code_path_2}` if provided):

1. Create `{path}/test-specs/` directory
2. Create `{path}/test-specs/global/` directory
3. Write `{path}/test-specs/global/architecture.md` using the architecture template
4. Write `{path}/test-specs/global/features.md` using the features template (core feature breakdown)
5. Write `{path}/test-specs/global/test-strategy.md` using the test-strategy template (priorities, coverage, 22-column template)
6. Write `{path}/test-specs/global/modules-index.md` using the modules-index template

**Clarification on content sources:**

- `architecture.md` → inferred from scan (repo structure, integration configs, middleware configs) + user input (project name, business context)
- `features.md` → inferred from directory structure, routes, Controller/page files
- `test-strategy.md` → ported from `~/.claude/skills/test-case-sdd-executing-plan/SKILL.md` Section 五 (Common Rules) and Section 六 (Output Template)
- `modules-index.md` → references `shared-files/modules/*.md` and `~/.claude/skills/test-case-sdd-executing-plan/shared-files/projects/*.md`

## Step 6: Output Summary

Display a concise summary in Chinese, listing all directories where test-specs/ was created:

```
✅ 测试 Spec 初始化完成

📁 生成目录:
  - {local_code_path_1}/test-specs/
  - {local_code_path_2}/test-specs/（如有）
📝 每个目录下生成的文件:
  - test-specs/global/architecture.md（项目架构）
  - test-specs/global/features.md（核心功能点梳理）
  - test-specs/global/test-strategy.md（测试策略与输出模板）
  - test-specs/global/modules-index.md（规则模块索引）

如需重新初始化，请先删除 test-specs/ 目录。
如需开始生成测试用例，请运行 /test-case-sdd-brainstorming。
```

## Templates

### test-specs/global/architecture.md template

```markdown
# 项目架构

## 项目概述
- **项目名称:** {项目名}
- **项目目标:** {项目是什么、解决什么问题}
- **核心用户:** {目标用户群体及其核心需求}

## 仓库架构
- **代码目录 1:** `{local_code_path_1}`
- **代码目录 2:** `{local_code_path_2}`（如有）
- **子模块划分:**
  | 目录 | 所属代码目录 | 业务域 | 说明 |
  |------|-------------|--------|------|
  | {路径} | {local_code_path_N} | {业务域名} | {职责描述} |

## 系统集成拓扑
| 外部系统/服务 | 通信方式 | 数据格式 | 用途 | 异常时行为 |
|--------------|---------|---------|------|-----------|
| {服务名} | {REST/MQ/RPC/...} | {JSON/XML/...} | {作用} | {降级/重试/报错} |

## 核心数据流
### {业务流程名}（如：下单流程）
{用文字或箭头描述数据如何在组件间流转}
- 前端 → {服务A} → {数据库/缓存} → {MQ} → {服务B}
- 关键事务边界: {描述同步/异步切换点}
- 幂等性保障: {描述幂等策略}

## 关键中间件与存储
| 组件 | 用途 | 测试关注点 |
|------|------|-----------|
| {Redis/MQ/ES/...} | {缓存/消息/搜索/...} | {数据一致性/消息丢失/索引延迟/...} |

## 部署架构（如已知）
- **部署方式:** {K8s/Docker/VM/...}
- **环境差异:** {测试环境与生产环境的关键差异}

---
*最后更新: YYYY-MM-DD — 初始化生成*
```

### test-specs/global/features.md template

```markdown
# 核心功能点梳理

*本文件由代码扫描自动推断功能模块和功能点列表。brainstorming 阶段会结合 PRD 进一步确认和细化。*

## {模块名} (如：订单管理)

| 功能点 | 入口/页面 | 主要API | 数据库表 | 关联模块/依赖 | 复杂度 |
|--------|----------|---------|---------|--------------|--------|
| {功能点名称} | {页面路径} | {HTTP方法 API路径} | {表名} | {调用的其他模块或外部服务} | {高/中/低} |

## {模块名} (如：用户管理)
...

---
*最后更新: YYYY-MM-DD — 初始化生成*
```

### test-specs/global/test-strategy.md template

```markdown
# 通用测试策略

## 优先级标准

- **P0**：核心主流程、严重的计算/逻辑错误、数据安全卡控、实时权限生效
- **P1**：配置项生效验证、次要业务分支、并发冲突处理、异常容错、性能表现
- **P2**：UI 视觉细节、交互体验、导出功能、通用性输入校验、审计日志记录
- **P3**：日志审计、安全性脱敏、极低频异常、非功能性体验优化

## 分层覆盖策略（代码驱动时）

1. **P0 主路径覆盖** — 覆盖代码中每条正常业务主流程
2. **P0-P1 分支覆盖** — 覆盖代码中每个 if/else、switch/case 的所有分支
3. **P1 边界与校验覆盖** — 覆盖代码中每条校验规则的精确边界值
4. **P1-P2 异常路径覆盖** — 覆盖代码中每个 try/catch、自定义异常、错误码
5. **P2 集成点覆盖** — 覆盖代码中每个外部调用的成功/失败/超时路径
6. **P2-P3 并发与事务覆盖** — 覆盖代码中的并发安全和事务完整性

## 核心场景库

### 代码驱动场景（当提供代码仓库时）
1. 空值/Null 处理
2. 枚举值穷举
3. 配置开关路径
4. 错误码完整性
5. 事务回滚验证
6. 幂等性保障

### 通用场景（始终适用）
7. 数据同步与触发
8. 基础功能与接口
9. 流程流转
10. 并发与时序
11. 容错与兜底
12. 前端交互与比对

## 22 列输出模板（始终生效）

生成的测试用例必须以 Markdown 表格形式输出，表格必须包含以下全部 22 列，列顺序固定不可调整。即使某列无值，也必须保留该列（输出空单元格）。

| 列序 | 列名 | 必填 | 说明/默认值 |
| ---- | ---- | ---- | ---------- |
| 1 | 序号 | 是 | 从 1 开始的自增序号 |
| 2 | ID | 否 | 用例唯一标识（如 `TC-模块-001`），用户未指定时留空 |
| 3 | *用例标题 | 是 | 下划线分隔命名：`模块_操作_条件_预期行为`，需补充说明时用 `<br>` 换行添加副标题 |
| 4 | 前置条件 | 是 | 执行前需满足的状态，多条用 `1、` `2、` `3、` 编号并以 `<br>` 分隔 |
| 5 | *测试步骤 | 是 | 明确的操作序列，使用 `【1】` `【2】` `【3】` 编号并以 `<br>` 分隔 |
| 6 | *预期结果 | 是 | 可验证的具体结果，使用 `【1】` `【2】` `【3】` 编号并以 `<br>` 分隔，编号与测试步骤一一对应 |
| 7 | 优先级 | 是 | P0 / P1 / P2 / P3 |
| 8 | *用例目录 | 否 | 用例所属目录路径，用户未指定时留空 |
| 9 | *用例类型 | 是 | 默认填 `功能用例` |
| 10 | *执行方式 | 是 | 默认填 `手工测试` |
| 11 | 关联故事编号 | 否 | 关联的用户故事 ID，用户提供时填写，否则留空 |
| 12 | 来源共享用例 | 否 | 来源共享用例标识，用户提供时填写，否则留空 |
| 13 | 关联史诗编号 | 否 | 关联的史诗 ID，用户提供时填写，否则留空 |
| 14 | 描述 | 否 | 补充描述信息，用户提供时填写，否则留空 |
| 15 | 标签 | 否 | 用例标签（[PRD]/[CODE]/[GAP]/[RISK]），用户提供时填写，否则留空 |
| 16 | 编写方式 | 否 | 编写方式，用户提供时填写，否则留空 |
| 17 | 关联自动化脚本数 | 否 | 关联的自动化脚本数量，用户提供时填写，否则留空 |
| 18 | 所属项目 | 否 | 所属项目名称，用户提供时填写，否则留空 |
| 19 | 更新人 | 否 | 最后更新人，用户提供时填写，否则留空 |
| 20 | 更新时间 | 否 | 最后更新时间，用户提供时填写，否则留空 |
| 21 | 创建人 | 否 | 创建人，用户提供时填写，否则留空 |
| 22 | 创建时间 | 否 | 创建时间，用户提供时填写，否则留空 |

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

---
*最后更新: YYYY-MM-DD — 初始化生成*
```

### test-specs/global/modules-index.md template

```markdown
# 测试规则模块索引

## 可用测试维度模块

| 模块 | 路径 | 适用场景 |
|------|------|---------|
| 前端测试 | `shared-files/modules/前端测试.md` | PRD涉及页面交互、按钮、表单、布局、UI |
| 接口测试 | `shared-files/modules/接口测试.md` | PRD涉及API接口、请求/响应、后端服务 |
| 数据库测试 | `shared-files/modules/数据库测试.md` | PRD涉及数据库表、字段变更、数据存储 |
| 安全测试 | `shared-files/modules/安全测试.md` | PRD涉及权限控制、注入防御、越权访问 |
| 性能测试 | `shared-files/modules/性能测试.md` | PRD涉及高并发、大数据量、响应时间、TPS |
| 鉴权测试 | `shared-files/modules/鉴权测试.md` | PRD涉及Token、Session、登录态、鉴权流程 |
| 审计日志测试 | `shared-files/modules/审计日志测试.md` | PRD涉及操作日志、修改记录、审计追踪 |
| 表格筛选测试 | `shared-files/modules/表格筛选测试.md` | 图片解析表格筛选项 |

## 项目特有规则

| 项目 | 路径 | 触发关键词 |
|------|------|-----------|
| <你的项目> | `<skills>/test-case-sdd-executing-plan/shared-files/projects/<你的项目>.md` | <项目关键词，逗号分隔> |

---
*最后更新: YYYY-MM-DD — 初始化生成*
```

## Rules

- **Manual trigger only** — never auto-invoked, user must run `/test-case-sdd-global-init`
- **Always ask for code directory paths first** — Step 1 must run every time, regardless of CWD
- **Trust user input** — no path validation, no Git URL detection
- **One-time use** — if test-specs/ already exists in any provided path, refuse and stop
- **AI scans, human confirms outline** — present outline for user review before generating docs
- **All docs generated in one batch** — no per-document confirmation after outline approval
- **No image generation** — test scenarios do not require gen-image
- **No git operations** — no branch, commit, merge, or push
- **Chinese output** — all user-facing messages in Chinese
- **English internal logic** — SKILL.md internal logic in English
- **Global docs content in Chinese** — all generated document content written in Chinese
- **Proactive clarification** — always proactively ask the user when anything is unclear (project name, business context, codebase structure, etc.)
