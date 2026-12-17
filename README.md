# agent-skills

本仓库是本机通用 Agent Skills 的打包备份，可用于 Claude Code、DeepSeek Harness (DSH)、Codex 等支持 SKILL.md 规范的 agent 运行时。每个 skill 是一个目录，入口为 `SKILL.md`（YAML frontmatter 含 `name` 与 `description`）。

## 目录结构

```
skills/          本机通用、已脱敏的 skills（开发流程 / 文档 / 测试 / PM / 工具）
third-party/     第三方 skills（保留来源与许可证；见 third-party/README.md）
manifest.json    全部 skill 的元数据（来源、许可证、用途）
skills-inventory.md  本机 skills 全量盘点（含未打包的公司内部 skills 原因说明）
```

> 公司内部专用 skills（内部平台、内网接口、内部项目约定）**不包含**在本仓库中；仓库内 `skills-inventory.md` 只给出通用/第三方清单，未打包的内部 skills 仅保留在作者本机。

## 安装使用

把某个 skill 目录复制到对应运行时的 skills 目录即可：

| 运行时 | 目录 |
|---|---|
| Claude Code | `~/.claude/skills/<skill-name>/` |
| 跨运行时（Codex / Copilot / Gemini 等） | `~/.agents/skills/<skill-name>/` |
| DeepSeek Harness | 放在 profile/agent 的 skills 目录，或通过插件管理 |

示例（只安装 dbctl 和 web-fetch）：

```bash
git clone https://github.com/wly-163/agent-skills.git
cp -r agent-skills/skills/dbctl ~/.claude/skills/
cp -r agent-skills/skills/web-fetch ~/.claude/skills/
```

Windows PowerShell：

```powershell
git clone https://github.com/wly-163/agent-skills.git
Copy-Item -Recurse agent-skills\skills\dbctl "$HOME\.claude\skills\"
```

## skills/ 一览（本机通用 / 自写）

| skill | 分类 | 用途 |
|---|---|---|
| `ai-dev-rules` | 通用规范 | AI 协作开发规范、输出规范、代码规范、任务执行规范。 |
| `dbctl` | 开发工具 | PostgreSQL/MySQL 操作：profile 化多环境连接、写操作分级确认、schema 快照/diff、轻量 migration。 |
| `disk-cleaner` | 系统工具 | 磁盘扫描清理（系统垃圾/开发缓存/应用缓存/大文件/重复文件）与离职隐私体检，Windows PowerShell 脚本。 |
| `gen-image` | 多模态 | Nano Banana 3 文生图/图片编辑 skill 与脚本；Base URL 等需用户配置（默认地址已脱敏为占位符）。 |
| `web-fetch` | 网页工具 | 通过 npx @langgraph-js/web-fetch 抓取网页并转 markdown；已去除内部域名说明。 |
| `patent-architect` | 文档/法务 | 检索现有技术（SerpAPI/Exa，可选）并生成中文专利申请书四阶段流程。 |
| `generate-project-rules` | 文档 | 扫描项目生成架构与代码规范文档（支持 Vue/React/Angular、Node/Java/Python 等）。 |
| `handoff` | 协作 | 会话交接：生成/加载交接文档，供下一个 AI 会话继续工作。 |
| `doc-design` | 文档 | 从需求/描述出发分析项目代码，生成前后端设计文档（九章模板、接口设计规范）。 |
| `digital-superman` | 自动化 | Claude CLI 任务队列批量执行器（跨平台 queue-runner + Stop hook AI 判定）。 |
| `batch-tasks-generator` | 自动化 | 扫描未完成的 spec 计划，生成 queue-runner 批量任务 JSON。 |
| `pm-brainstorming` | PM 流程 | PM 流程第一步：通过访谈把粗糙想法整理成需求方向文档 01-direction.md。 |
| `pm-prd` | PM 流程 | PM 流程第三步：合并方向文档与源码探索报告，生成正式 PRD。 |
| `pmd-clarify` | PM 流程 | 需求澄清工作台：碎片化信息累积记录与变化检测。 |
| `pmd-prd` | PM 流程 | 需求编写工作台：引导 PM 填写信息并生成结构化 PRD。 |
| `pmd-techReview` | PM 评审 | 产品经理视角技术方案评审（五维度评审报告）。 |
| `pmd-testReview` | PM 评审 | 产品经理视角测试用例评审（七维度评审报告）。 |
| `prd-review` | PM 评审 | PRD 质量七维自检：逻辑一致性、矛盾、模糊表述、结构完整性、边界、数据流、验收可测性。 |
| `session-code-review` | 代码质量 | 对当前会话代码改动做系统化 review（主会话理解需求+Subagent 并行审查+汇总）。 |
| `session-goal` | 代码质量 | 按当前会话的用户目标逐条检查代码实现，未达标则修复并循环至目标达成。 |
| `interview` | 协作 | 基于 AskUserQuestion 的深度需求访谈（每问带推荐答案）。 |
| `commit` | Git | 根据 git status/diff/历史生成一次规范提交。 |
| `diss` | 协作 | 把一次失误提炼成教训并自然写入项目 CLAUDE.md。 |
| `plan-human-verify` | 验收 | 从 spec-plan.md 生成带 [A]/[H] 子步骤的验收清单。 |
| `start-human-verify` | 验收 | 按验收清单执行：AI 自动跑 [A] 步骤，人类只做 [H] 确认。 |
| `sdd-archive` | SDD | 归档已完成 feature spec 到全局知识库并抽取关键决策。 |
| `sdd-brainstorming` | SDD | 通过协作对话把想法转成 spec 设计方案。 |
| `sdd-executing-plans` | SDD | 自动执行 spec-plan.md 实施计划，含验证与重试。 |
| `sdd-global-change` | SDD | 修改 spec/global/ 全局知识文档。 |
| `sdd-global-init` | SDD | 首次扫描代码库初始化 spec/global/ 全局文档与图片插图。 |
| `sdd-global-read` | SDD | 读取项目全局上下文（架构/技术栈/约束/功能总览）。 |
| `sdd-plan-human-verify` | SDD/验收 | 规划人类验收计划（sdd 命名空间版本）。 |
| `sdd-start-human-verify` | SDD/验收 | 执行人类验收计划（sdd 命名空间版本）。 |
| `sdd-writing-plans` | SDD | 从 spec-design.md 生成执行计划 spec-plan.md。 |
| `test-case-sdd-brainstorming` | 测试用例 | 测试用例生成第一步：分析 PRD 和代码生成测试分析文档。 |
| `test-case-sdd-executing-plan` | 测试用例 | 测试用例生成第三步：按 test-plan.md 逐 Task 生成测试用例文件，支持断点续执行。 |
| `test-case-sdd-global-init` | 测试用例 | 初始化 test-specs/ 全局测试上下文（架构、特性、测试策略、模块索引）。 |
| `test-case-sdd-regression` | 测试用例 | 存量改动回归用例生成：分析改动影响范围并合并去重。 |
| `test-case-sdd-writing-plan` | 测试用例 | 测试用例生成第二步：把测试分析拆分为按功能维度的执行计划。 |
| `tc-verify` | 测试验证 | 基于 .xls 原始测试用例，白盒走查代码实现并输出验证报告（不限定语言）。 |
| `tc-verify-deep` | 测试验证 | tc-verify 的深度版：额外核对关联仓库/数据库/中间件/Apollo 挂链配置。 |
| `harness-code` | HARNESS | 按已评审计划执行编码，完成后引导检查与知识库更新。 |
| `harness-init` | HARNESS | 在项目根初始化 .harness/ 知识库（功能与逻辑、经验教训、项目上下文、项目规范）。 |
| `harness-plan` | HARNESS | 编码前计划工作流：加载上下文、理解需求、探索、输出计划并确认。 |
| `harness-update` | HARNESS | 更新 .harness/ 知识库的功能/逻辑/经验/上下文/规范文档。 |
| `harness-prepare` | HARNESS | 准备开发环境：普通/并行/全栈场景的物理隔离 clone 与 feature 分支。 |
| `harness-tc-verify` | HARNESS/测试验证 | 基于 .xls 测试用例与 .harness 知识库做代码走查验证。 |
| `harness-tc-verify-deep` | HARNESS/测试验证 | harness-tc-verify 深度版，含挂链对象核对。 |
| `fast-nexus-analyze` | 代码图谱 | 用 fast-nexus 为当前仓库建立代码知识图谱索引。 |
| `fast-nexus-cypher` | 代码图谱 | 通过 MCP 对代码知识图谱执行 Cypher 查询。 |
| `fast-nexus-nl2cypher` | 代码图谱 | 把自然语言代码关系问题转成 Cypher 查询。 |
| `fast-nexus-serve` | 代码图谱 | 启动 GitNexus 本地服务并打开图谱可视化 Web UI。 |
| `write-unit-test` | 测试 | Java 单元测试编写（JaCoCo/diff-cover 覆盖率管道兼容规则与模板）。 |
| `brainstorming` | 流程 | 通用头脑风暴：写 spec/feature_YYYYMMDD_FNNN_topic/spec-design.md。 |
| `executing-plans` | 流程 | 自动执行 spec-plan.md 到完成，含验证与重试。 |
| `writing-plans` | 流程 | 从 spec-design.md 生成带验证清单的 spec-plan.md。 |
| `frontend-develop-workflow` | 前端流程 | 前端开发 4 阶段工作流（需求分析→设计→任务拆分→实现），带确认门控与断点恢复。 |
| `frontend-spec-workflow` | 前端流程 | 前端开发 4 阶段工作流（规格流程版本）。 |

## third-party/ 一览

| 目录 | 来源 | 许可证 | 说明 |
|---|---|---|---|
| `superpowers/` | obra/superpowers v6.3.0（经 dsh-superpowers 打包） | MIT | 14 个开发方法论 skills |
| `archify/` | tt-a1i/archify v3.1.0 | MIT + THIRD_PARTY_NOTICES | 架构/时序/数据流/ER 等交互式 HTML 图 |
| `agent-browser/` | vercel-labs/agent-browser | Apache-2.0 | 浏览器自动化 CLI 的 skill 封装 |
| `find-skills/` | vercel-labs/skills | MIT | 发现/安装开源 skills |
| `skill-creator/` | Anthropic Claude 官方插件市场 | Apache-2.0 | 创建与优化 skills |
| `mastergo-mcp-skill/` | MasterGo 下发 | 未声明 | MasterGo 设计稿 MCP 指南 |
| `claude-search/` | claudeonline.top 社区 | 未声明 | 网页版 Claude 对话封装 |
| `workflow-canvas/` | Wasabi2575/dsh-workflow-canvas | MIT | DSH 工作流画布（需插件） |
| `dsh-bundled/feishu/` | deepseek-harness @deepseek-ai/dsh-feishu | MIT | 飞书插件内置指针 skill（需 lark-cli） |

详细来源与许可证说明见每个子目录下的 `SOURCE.md` 及 `third-party/README.md`。

## 脱敏说明

- 已移除公司内部域名、内网服务地址、内部项目规则与内部示例数据。
- 已移除测试用例示例、内部项目补充规则文件，以及硬编码的示例密钥/账号。
- 保留的占位符（如 `your-api-gateway.example.com`、`<待补充>`、`https://git.xxx.com/...`）请按需替换为你的实际环境。
- 第三方 skills 保留原文；仅 `agent-browser` 去除了内部域名说明，详细差异见其 `SOURCE.md`。

## 许可证

- `skills/` 为本机自写/本地维护的通用 skills，未声明 SPDX 许可证；如需开源请自行选择许可证。
- `third-party/` 下各 skill 的版权和许可证归各自作者，许可证文件已随附。

## 兼容性与注意事项

- 部分 skills 依赖额外工具/服务：如 `fast-nexus-*` 需要 fast-nexus/gitnexus CLI；`gen-image` 需要图像网关 API Key；`dbctl` 需要 psql/mysql 客户端与 profile 配置；`disc-cleaner`/`disk-cleaner` 仅支持 Windows PowerShell；`harness-*`/`tc-verify*` 为 Claude Code 语义编写，在 DSH 中使用时可能需要适配工具名。
- `skills/` 与 `third-party/superpowers/` 中存在同名 skill（如 `brainstorming`、`executing-plans`、`writing-plans`），安装时请择一或按目录重命名，避免冲突。
- 本仓库只做打包归档，不会自动同步上游更新。

