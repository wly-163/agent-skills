# 本机 Agent Skills 全量盘点

> 盘点时间：2026-12-17。范围：`~/.claude/skills`（84 个目录）、`~/.agents/skills`（10 个目录）、DSH 已装插件内置 skills（16 个）。合计 110 个目录。

## 一、结论速览

| 类别 | 数量 | 是否打包 | 去向 |
|---|---|---|---|
| 自写通用 skills | 58 | 是 | `skills/`（另附通用 `skills/_shared/PREFLIGHT.md`） |
| 第三方 / 插件内置 skills | 22（9 个条目，superpowers 内含 14 个） | 是（保留来源与许可证） | `third-party/` |
| 公司内部专用 skills | 26 | 否 | 仅本地保留 |
| 非 skill 辅助目录 | 4 | 否 | 仅本地保留 |

判断口径：
- **通用（自写）**：不依赖某家公司的内网域名、内部平台、内部项目约定或个人凭证，换仓库/换机器可直接使用。
- **内部专用**：内容或脚本绑定公司内部平台（内部域名、内部研发/配置/知识库平台、内部项目约定等）。公开会泄露内网信息，对外部用户也不可用 → **不打包**，只在本地保留。
- **第三方**：本地只是安装副本，上游已开源或有独立版权 → 全部打包并标注来源与许可证，放入 `third-party/`。
- **脱敏**：对打包的自写通用 skills，删除或替换了内部域名、内网地址、内部项目规则/示例、硬编码示例密钥、内部 npm 镜像地址等（详见第五节）。

## 二、逐项清单与通用性判断

列说明：分类 = 通用性归类（通用/第三方/内部专用/辅助目录）；打包位置 = 在仓库中的去向；说明 = 打包/不打包的原因。

### ~/.claude/skills（58 个已打包）

| skill | 分类 | 用途/触发场景 | 打包位置 | 说明 |
|---|---|---|---|---|
| `agent-browser` | 第三方 | Browser automation CLI for AI agents. Use when the user needs to interact with websites, including navigating pages, filling forms, clicking buttons, taking screenshot… | third-party/agent-browser | 第三方（https://github.com/vercel-labs/agent-browser，许可证：Apache-2.0），按要求打包并标注来源 |
| `batch-tasks-generator` | 通用 | Generate batch task JSON files for the queue-runner from unexecuted spec plans. Use when the user wants to batch-execute multiple feature plans, generate queue tasks, … | skills/batch-tasks-generator | 通用流程/工具 |
| `brainstorming` | 通用 | You MUST use this before any creative work - creating features, building components, adding functionality, or modifying behavior. Explores user intent, requirements an… | skills/brainstorming | 通用流程/工具 |
| `claude-search` | 第三方 | Use this skill when the user wants to chat with Claude via the claudeonline.top website. Triggers include requests to "ask Claude", "chat with Claude via claudeonline"… | third-party/claude-search | 第三方（claudeonline.top 社区服务，许可证：未声明），按要求打包并标注来源 |
| `commit` | 通用 | Create a git commit | skills/commit | 通用流程/工具 |
| `dbctl` | 通用 | PostgreSQL / MySQL 数据库操作 skill。提供 profile 化的多环境连接管理（dev/sit/uat/ver/prod）、写操作安全分级强制确认（CLAUDE.md 数据库强约束落地）、schema 快照与 diff、轻量 migration。覆盖查询、DDL、DML、备份恢复、创建库/schema/use… | skills/dbctl | 通用流程/工具 |
| `digital-superman` | 通用 | Claude CLI 任务队列批量执行器（跨平台：macOS/Linux/Windows）。当用户需要批量执行多个 Claude CLI 任务、 运行任务队列、自动化工作流时使用。触发场景：批量代码审查、批量生成、 运行已有任务队列 JSON、提及"任务队列"/"批量执行"/"queue runner"/"digital-super… | skills/digital-superman | 通用流程/工具 |
| `disk-cleaner` | 通用 | 磁盘扫描清理工具：扫描电脑储存信息与空间占用（系统垃圾、开发缓存、应用缓存、大文件排行、重复文件），确认后安全清理（回收站兜底、白名单一键清理、清理报告）；并支持离职交还电脑前的个人隐私体检（个人文件、账号凭证、浏览器/聊天/系统痕迹检测与指导清理）。 当用户提到"扫描磁盘"、"清理C盘/D盘"、"磁盘空间"、"释放空间"、"垃圾清… | skills/disk-cleaner | 通用流程/工具 |
| `diss` | 通用 | Record a lesson from a mistake and save it to CLAUDE.md | skills/diss | 通用流程/工具 |
| `doc-design` | 通用 | 设计文档生成。从需求文档或用户描述出发，分析当前项目代码，生成标准设计文档。 后端生成九章设计文档，前端生成页面/组件、路由、API 调用设计文档。 生成后需人工审核确认。当用户输入 /doc-design 或提到"写设计文档"、"接口设计"、"设计方案"、生成"详细设计"时触发。 | skills/doc-design | 通用流程/工具 |
| `executing-plans` | 通用 | Execute a spec-plan.md implementation plan to completion automatically, with verification and retry logic | skills/executing-plans | 通用流程/工具 |
| `fast-nexus-analyze` | 通用 | Use when the user wants to analyze/index a project codebase with fast-nexus. Examples: '分析项目', '索引代码', 'analyze this project', 'index the codebase', '重新分析', 'reanalyze' | skills/fast-nexus-analyze | 通用流程/工具，已脱敏 |
| `fast-nexus-cypher` | 通用 | Use when you need to run a Cypher query against the code knowledge graph — for advanced graph queries like counting symbols per file, finding orphaned functions, custo… | skills/fast-nexus-cypher | 通用流程/工具，已脱敏 |
| `fast-nexus-nl2cypher` | 通用 | Use when you need to understand code relationships — who calls a function, what imports a module, how classes inherit, where the entry points are, or what the call cha… | skills/fast-nexus-nl2cypher | 通用流程/工具，已脱敏 |
| `fast-nexus-serve` | 通用 | Use when the user wants to start the GitNexus visualization UI / web interface. Examples: '启动可视化', 'start visualization', '打开图谱浏览器', 'serve the graph', '启动 Web UI', 'o… | skills/fast-nexus-serve | 通用流程/工具，已脱敏 |
| `find-skills` | 第三方 | Helps users discover and install agent skills when they ask questions like "how do I do X", "find a skill for X", "is there a skill that can...", or express interest i… | third-party/find-skills | 第三方（https://github.com/vercel-labs/skills，许可证：MIT），按要求打包并标注来源 |
| `gen-image` | 通用 | 使用 Nano Banana 3（gemini-nano-banana-3）进行 AI 图像生成与编辑。 当用户需要生成图片、编辑图片、或调用图像 API 时使用此 skill。 触发场景： - 生成图片（文生图）：根据文字描述生成图像 - 图片编辑：对已有图片进行局部修改、背景替换、风格迁移等 - 多轮对话式图像精调 - 需要选择… | skills/gen-image | 通用流程/工具，已脱敏 |
| `handoff` | 通用 | Session handoff / context transfer between sessions. Use this skill whenever the user wants to "交接", "handoff", transfer context between sessions, continue work from a… | skills/handoff | 通用流程/工具，已脱敏 |
| `harness-code` | 通用 | HARNESS 编码执行工作流管理器。按已评审通过的计划文档执行编码——加载计划、按计划执行、完成后引导检查与知识库更新。输入是计划文件。用户表达按计划编码、执行计划、按详设编码、implement plan、code from plan、开始编码实现 等意图时触发。 | skills/harness-code | 通用流程/工具 |
| `harness-init` | 通用 | 手动触发: /harness-init。在项目根目录初始化 .harness/ 知识库结构，包含 featuresAndLogics（功能+逻辑）、learned（经验教训）、project-context（项目上下文）、project-rules（项目规范）四大模块，每个内容目录自带 index.md（project-contex… | skills/harness-init | 通用流程/工具，已脱敏 |
| `harness-plan` | 通用 | 手动触发: /harness-plan。HARNESS 计划工作流管理器。在用户表达任何编码意图时触发——先加载上下文、理解需求、输出计划、基于实际代码重评估、用户确认后进入下一步（生成详细设计文档或直接实现）。写代码、实现功能、修复bug、重构、添加功能、修改代码、优化性能、开发接口、改逻辑、做需求、implement featu… | skills/harness-plan | 通用流程/工具 |
| `harness-prepare` | 通用 | 手动触发: /harness-prepare。HARNESS 开发准备器。输入一个或多个需求文档路径，判定普通 / 并行 / 全栈三种场景并以物理隔离方式准备代码：全栈在 .harness/prepared-codebase/{任务名}/ 下 clone 当前仓库与关联仓库并统一切 feature 分支；并行为每个需求建独立任务目录… | skills/harness-prepare | 通用流程/工具，已脱敏 |
| `harness-tc-verify` | 通用 | 手动触发: /harness-tc-verify。基于原始测试用例（.xls）对代码实现进行验证，检查代码是否符合测试要求、提升代码质量。流程：读取 .xls 用例 → 结合 .harness 知识库剔除不可验证用例 → 用户确认 → 派发 subAgents 按原子化模块并行验证 → 输出验证报告。当用户说验证测试用例、核对代码与… | skills/harness-tc-verify | 通用流程/工具 |
| `harness-tc-verify-deep` | 通用 | 手动触发: /harness-tc-verify-deep。基于原始测试用例（.xls）对代码实现做深度验证——是 harness-tc-verify 的升级版。不但在本仓库代码里走查用例实现，还顺着 .harness/project-config.yaml 挂链到关联仓库、数据库、中间件、Apollo 配置做更深的静态核对。流程：… | skills/harness-tc-verify-deep | 通用流程/工具 |
| `harness-update` | 通用 | 手动触发: /harness-update。独立更新 .harness/ 知识库中的功能文档、逻辑文档、经验教训、项目上下文或项目规范。也可被 harness 技能在编码完成后调用。当用户说更新harness、记录这个功能、记下这个坑、更新规范、补充项目上下文、add to harness、update harness、record… | skills/harness-update | 通用流程/工具 |
| `interview` | 通用 | Interview me about my requirements | skills/interview | 通用流程/工具 |
| `patent-architect` | 通用 | Automatically searches prior art via SerpAPI and generates Chinese patent application forms. This skill should be used when the user wants to generate Chinese patent a… | skills/patent-architect | 通用流程/工具 |
| `plan-human-verify` | 通用 | Generate an acceptance checklist with [A]/[H] sub-steps from a completed spec-plan.md, covering all verification items for AI-driven acceptance | skills/plan-human-verify | 通用流程/工具 |
| `pm-brainstorming` | 通用 | Product manager requirement brainstorming — the first stage in the PM pipeline. Use this skill when a PM describes a rough idea, feature request, or product need and w… | skills/pm-brainstorming | 通用流程/工具 |
| `pm-prd` | 通用 | Generate a formal PRD from direction + exploration reports — the third and final stage in the PM pipeline (pm-brainstorming → pm-exploration → pm-prd). Use this skill … | skills/pm-prd | 通用流程/工具 |
| `pmd-clarify` | 通用 | 需求澄清工作台 — 帮助产品经理持续收集碎片化信息、提炼用户痛点、追踪认知变化。支持跨会话累积式录入，每次补充后自动做变化检测。当用户提到需求澄清、收集痛点、整理需求、沟通记录时触发。 | skills/pmd-clarify | 通用流程/工具，已脱敏 |
| `pmd-prd` | 通用 | 需求编写工作台 — 引导产品经理提供完整信息，生成结构化 PRD 文档。支持基于已有澄清记录或从零开始编写。当用户提到写需求、写PRD、需求文档、产品需求时触发。 | skills/pmd-prd | 通用流程/工具，已脱敏 |
| `pmd-techReview` | 通用 | 产品经理视角技术方案评审 — Conduct structured PM-level technical design review. Triggers when a PM provides both a PRD (需求文档/产品需求文档) and a technical design document (技术方案/技术设计文档) … | skills/pmd-techReview | 通用流程/工具 |
| `pmd-testReview` | 通用 | 产品经理视角测试用例评审 — Conduct structured PM-level test case review. Triggers when a PM provides both a PRD (需求文档/产品需求文档) and test cases (测试用例) and asks for review, evaluation… | skills/pmd-testReview | 通用流程/工具 |
| `prd-review` | 通用 | PRD（产品需求文档）质量评审助手。用于帮助产品经理在正式评审前对自己的 PRD 进行全面的自检和质量把关。 覆盖逻辑一致性、前后矛盾检测、模糊表述识别、结构完整性、边界条件、数据流一致性、验收标准可测性等维度。 当用户提到以下任何场景时触发本技能：PRD评审、需求文档检查、需求自检、PRD质量检查、需求评审、 产品需求文档审核、需… | skills/prd-review | 通用流程/工具 |
| `sdd-archive` | 通用 | Archive a completed feature spec to the global knowledge base. Extracts key decisions, updates constraints and domain indexes, then moves the feature directory to spec… | skills/sdd-archive | 通用流程/工具 |
| `sdd-brainstorming` | 通用 | 通过协作对话将想法转化为设计方案 | skills/sdd-brainstorming | 通用流程/工具 |
| `sdd-executing-plans` | 通用 | 自动执行 spec-plan.md 实施计划，包含验证与重试逻辑 | skills/sdd-executing-plans | 通用流程/工具 |
| `sdd-global-change` | 通用 | Manual trigger: /sdd-global-change <requirements> | skills/sdd-global-change | 通用流程/工具 |
| `sdd-global-init` | 通用 | Manual trigger: /sdd-global-init | skills/sdd-global-init | 通用流程/工具 |
| `sdd-global-read` | 通用 | Load project global context from spec/global/. Triggers when the user asks about project architecture, tech stack, global constraints, or existing features overview. | skills/sdd-global-read | 通用流程/工具 |
| `sdd-plan-human-verify` | 通用 | 规划人类验收计划 | skills/sdd-plan-human-verify | 通用流程/工具 |
| `sdd-start-human-verify` | 通用 | AI 驱动的验收执行 | skills/sdd-start-human-verify | 通用流程/工具 |
| `sdd-writing-plans` | 通用 | 从 spec-design.md 生成执行计划 | skills/sdd-writing-plans | 通用流程/工具 |
| `session-code-review` | 通用 | 会话代码审查工具 — 对当前会话的代码实现进行系统化 review。当用户提到审查、review、代码审查、检查代码、review 代码、会话审查、session review、代码评审时触发。审查当前会话中的代码改动和实现质量。 | skills/session-code-review | 通用流程/工具 |
| `session-goal` | 通用 | 会话代码实现工具 — 对当前会话的代码实现进行系统化 review。当用户提到要求、目标、需求达成、需求实现时触发。根据当前会话中的代码实现和用户的需求&目标进行循环检查，直到目标实现。 | skills/session-goal | 通用流程/工具 |
| `skill-creator` | 第三方 | Create new skills, modify and improve existing skills, and measure skill performance. Use when users want to create a skill from scratch, edit, or optimize an existing… | third-party/skill-creator | 第三方（Anthropic Claude Code 官方插件市场，许可证：Apache-2.0），按要求打包并标注来源 |
| `start-human-verify` | 通用 | AI-driven acceptance execution — autonomously run [A] steps, invoke human with precise micro-instructions for [H] steps | skills/start-human-verify | 通用流程/工具 |
| `tc-verify` | 通用 | 手动触发: /tc-verify。基于原始测试用例（.xls）对代码实现进行验证，检查代码是否符合测试要求、提升代码质量。流程：读取 .xls 用例 → 剔除不可验证用例（有 .harness 知识库则结合其判断，无则自行评估）→ 用户确认 → 派发 subAgents 按原子化模块并行验证 → 输出验证报告。当用户说验证测试用例、… | skills/tc-verify | 通用流程/工具 |
| `tc-verify-deep` | 通用 | 手动触发: /tc-verify-deep。基于原始测试用例（.xls）对代码实现做深度验证——是 tc-verify 的升级版。不但在本仓库代码里走查用例实现，还顺着 .harness/project-config.yaml 挂链到关联仓库、数据库、中间件、Apollo 配置做更深的静态核对（无挂链配置时退化为普通 tc-veri… | skills/tc-verify-deep | 通用流程/工具 |
| `test-case-sdd-brainstorming` | 通用 | 测试用例生成的第一步：分析 PRD 和代码，生成测试分析文档。必须在生成测试用例之前执行。当用户要求生成测试用例、测试点、测试方案时触发此 skill。 | skills/test-case-sdd-brainstorming | 通用流程/工具 |
| `test-case-sdd-executing-plan` | 通用 | 测试用例生成的第三步：按计划逐个 Task 执行，生成测试用例文件。支持断点续执行。当用户要求执行测试计划或生成测试用例时触发此 skill。 | skills/test-case-sdd-executing-plan | 通用流程/工具，已脱敏 |
| `test-case-sdd-global-init` | 通用 | Initialize the test-specs/ directory with project architecture, core features, test strategy, and modules index. Scans the codebase to build test-specific context. 触发场… | skills/test-case-sdd-global-init | 通用流程/工具，已脱敏 |
| `test-case-sdd-regression` | 通用 | 回归用例生成：针对存量改动类需求，分析代码改动影响范围，独立生成回归测试用例并与已有功能用例合并去重。触发场景：回归用例、存量改动、回归测试、影响范围分析、改动回归。 | skills/test-case-sdd-regression | 通用流程/工具 |
| `test-case-sdd-writing-plan` | 通用 | 测试用例生成的第二步：根据测试分析文档生成测试用例执行计划，将测试用例生成拆分为按功能维度的 Task。当用户要求生成测试计划或执行计划时触发此 skill。 | skills/test-case-sdd-writing-plan | 通用流程/工具 |
| `web-fetch` | 通用 | PREFERRED tool for fetching web content. Always use this skill first when retrieving content from URLs, before considering WebFetch or agent-browser. Use when the user… | skills/web-fetch | 通用流程/工具，已脱敏 |
| `write-unit-test` | 通用 | 编写 Java 单元测试 —— 生成能被 JaCoCo/diff-cover 覆盖率管道采集的单元测试。当用户在 Java 项目中提到写单测、单元测试、写测试、test、覆盖率、单测覆盖率、帮我写测试、这个类怎么测、补测试、补充单测时触发。也适用于用户打开一个 Java 源码文件后让你"给它写个测试"或"补充测试覆盖率"的场景。只要… | skills/write-unit-test | 通用流程/工具，已脱敏 |
| `writing-plans` | 通用 | Use when you have a spec or requirements for a multi-step task, before touching code | skills/writing-plans | 通用流程/工具 |

### ~/.agents/skills（6 个已打包）

| skill | 分类 | 用途/触发场景 | 打包位置 | 说明 |
|---|---|---|---|---|
| `ai-dev-rules` | 通用 | AI协作开发规范、输出规范、代码规范、任务执行规范。当用户需要查看或应用AI开发协作规范时使用。Use when the user wants to apply or reference the AI collaboration development standards. | skills/ai-dev-rules | 通用流程/工具 |
| `archify` | 第三方 | Create validated architecture, workflow, sequence, data-flow, lifecycle/state, entity-relationship, class/interface, tree, timeline, and execution waterfall diagrams a… | third-party/archify | 第三方（https://github.com/tt-a1i/archify v3.1.0，许可证：MIT），按要求打包并标注来源 |
| `frontend-develop-workflow` | 通用 | 系统化的前端开发工作流程管理。当用户说"完成需求"、"创建需求文档"、"请继续"，或上下文中出现 progress.md 相关内容，或发起任何前端开发任务时使用此技能。该技能引导完成结构化的 4 阶段流程：需求分析 → 设计文档 → 任务拆分 → 实现,每个阶段之间需要用户确认。支持从任意阶段恢复工作流程。对于在整个前端开发生命周期… | skills/frontend-develop-workflow | 通用流程/工具，已脱敏 |
| `frontend-spec-workflow` | 通用 | 系统化的前端开发工作流程管理。当用户说"完成需求"、"创建需求文档"或发起任何前端开发任务时使用此技能。该技能引导完成结构化的 4 阶段流程：需求分析 → 设计文档 → 任务拆分 → 实现,每个阶段之间需要用户确认。对于在整个前端开发生命周期中保持一致的开发实践和全面的文档至关重要。 | skills/frontend-spec-workflow | 通用流程/工具，已脱敏 |
| `generate-project-rules` | 通用 | 生成全面规范的项目架构与代码规范文档。当用户需要为项目创建开发规范、编码标准、架构文档、技术规范时使用此技能。触发关键词：项目规范、代码规范、开发规范、架构文档、编码标准、项目文档、技术规范、团队开发指南。支持前端（Vue/React/Angular）、后端（Node/Java/Python）、全栈等各类项目。 | skills/generate-project-rules | 通用流程/工具，已脱敏 |
| `mastergo-mcp-skill` | 第三方 | MasterGo MCP 工具使用指南与代码生成规范。核心内容：详解如何使用 getDsl、getComponentLink 等工具获取设计数据；深度解析 DSL 结构含义；规定基于 DSL 生成代码时必须遵守的严格规则。适用于从 MasterGo 设计稿还原前端代码的场景，确保像素级精准还原。触发关键词:"MasterGo"、"设… | third-party/mastergo-mcp-skill | 第三方（MasterGo 下发，许可证：未声明（版权归 MasterGo）），按要求打包并标注来源 |

### DSH 插件 dsh-superpowers（14 个）（14 个已打包）

| skill | 分类 | 用途/触发场景 | 打包位置 | 说明 |
|---|---|---|---|---|
| `brainstorming` | 第三方 | You MUST use this before any creative work - creating features, building components, adding functionality, or modifying behavior. Explores user intent, requirements an… | third-party/superpowers | 第三方（https://github.com/obra/superpowers v6.3.0（经 dsh-superpowers 打包），许可证：MIT），按要求打包并标注来源 |
| `dispatching-parallel-agents` | 第三方 | Use when facing 2+ independent tasks that can be worked on without shared state or sequential dependencies | third-party/superpowers | 第三方（https://github.com/obra/superpowers v6.3.0（经 dsh-superpowers 打包），许可证：MIT），按要求打包并标注来源 |
| `executing-plans` | 第三方 | Use when you have a written implementation plan to execute in a separate session with review checkpoints | third-party/superpowers | 第三方（https://github.com/obra/superpowers v6.3.0（经 dsh-superpowers 打包），许可证：MIT），按要求打包并标注来源 |
| `finishing-a-development-branch` | 第三方 | Use when implementation is complete, all tests pass, and you need to decide how to integrate the work | third-party/superpowers | 第三方（https://github.com/obra/superpowers v6.3.0（经 dsh-superpowers 打包），许可证：MIT），按要求打包并标注来源 |
| `receiving-code-review` | 第三方 | Use when receiving code review feedback, before implementing suggestions, especially if feedback seems unclear or technically questionable - requires technical rigor a… | third-party/superpowers | 第三方（https://github.com/obra/superpowers v6.3.0（经 dsh-superpowers 打包），许可证：MIT），按要求打包并标注来源 |
| `requesting-code-review` | 第三方 | Use when completing tasks, implementing major features, or before merging to verify work meets requirements | third-party/superpowers | 第三方（https://github.com/obra/superpowers v6.3.0（经 dsh-superpowers 打包），许可证：MIT），按要求打包并标注来源 |
| `subagent-driven-development` | 第三方 | Use when executing implementation plans with independent tasks in the current session | third-party/superpowers | 第三方（https://github.com/obra/superpowers v6.3.0（经 dsh-superpowers 打包），许可证：MIT），按要求打包并标注来源 |
| `systematic-debugging` | 第三方 | Use when encountering any bug, test failure, or unexpected behavior, before proposing fixes | third-party/superpowers | 第三方（https://github.com/obra/superpowers v6.3.0（经 dsh-superpowers 打包），许可证：MIT），按要求打包并标注来源 |
| `test-driven-development` | 第三方 | Use when implementing any feature or bugfix, before writing implementation code | third-party/superpowers | 第三方（https://github.com/obra/superpowers v6.3.0（经 dsh-superpowers 打包），许可证：MIT），按要求打包并标注来源 |
| `using-git-worktrees` | 第三方 | Use when starting feature work that needs isolation from current workspace or before executing implementation plans - ensures an isolated workspace exists via native t… | third-party/superpowers | 第三方（https://github.com/obra/superpowers v6.3.0（经 dsh-superpowers 打包），许可证：MIT），按要求打包并标注来源 |
| `using-superpowers` | 第三方 | Use when starting any conversation - establishes how to find and use skills, requiring skill invocation before ANY response including clarifying questions | third-party/superpowers | 第三方（https://github.com/obra/superpowers v6.3.0（经 dsh-superpowers 打包），许可证：MIT），按要求打包并标注来源 |
| `verification-before-completion` | 第三方 | Use when about to claim work is complete, fixed, or passing, before committing or creating PRs - requires running verification commands and confirming output before ma… | third-party/superpowers | 第三方（https://github.com/obra/superpowers v6.3.0（经 dsh-superpowers 打包），许可证：MIT），按要求打包并标注来源 |
| `writing-plans` | 第三方 | Use when you have a spec or requirements for a multi-step task, before touching code | third-party/superpowers | 第三方（https://github.com/obra/superpowers v6.3.0（经 dsh-superpowers 打包），许可证：MIT），按要求打包并标注来源 |
| `writing-skills` | 第三方 | Use when creating new skills, editing existing skills, or verifying skills work before deployment | third-party/superpowers | 第三方（https://github.com/obra/superpowers v6.3.0（经 dsh-superpowers 打包），许可证：MIT），按要求打包并标注来源 |

### DSH 插件 dsh-feishu（1 个）（1 个已打包）

| skill | 分类 | 用途/触发场景 | 打包位置 | 说明 |
|---|---|---|---|---|
| `feishu` | 第三方 | Feishu (飞书) and Lark through the bundled lark-cli: documents and wiki, Base, sheets, slides, Drive files, messages and group chats, calendar, video meetings and minute… | third-party/dsh-bundled/feishu | 第三方（deepseek-harness @deepseek-ai/dsh-feishu 0.2.3-alpha.3，许可证：MIT），按要求打包并标注来源 |

### DSH 插件 dsh-workflow-canvas（1 个）（1 个已打包）

| skill | 分类 | 用途/触发场景 | 打包位置 | 说明 |
|---|---|---|---|---|
| `workflow-canvas` | 第三方 | Workflow canvas (画布/工作流/预设/条件分支/回环/注释): inspect, switch presets, toggle, draw, edit, annotate, run or cancel a DSH subagent graph. Load before using canvas_inspect, ca… | third-party/workflow-canvas | 第三方（https://github.com/Wasabi2575/dsh-workflow-canvas v1.7.5，许可证：MIT），按要求打包并标注来源 |

## 三、未打包的内部专用目录

本仓库只打包通用与第三方 skills；另有 26 个公司内部专用 skills 与 4 个非 skill 辅助目录仅保留在作者本机，未包含在公开仓库中（也不在此列出其名称与内网细节）。

## 四、打包仓库说明

- 仓库：https://github.com/wly-163/agent-skills
- `skills/`：58 个自写通用 skill 目录 + 通用 `_shared/`；`third-party/`：9 个条目（合计 22 个 skill，含 superpowers 14 个）。
- 来源、许可证见 `third-party/README.md`、各子目录 `SOURCE.md` 与 `LICENSE`；结构化元数据见 `manifest.json`。
- 已知依赖/冲突提示：
  - `pm-brainstorming` / `pm-prd` 在流程里会提及 `pm-exploration`（该 skill 因含内部系统信息未打包），需要时请自备或改用其他源码探索方式。
  - `skills/brainstorming`、`executing-plans`、`writing-plans` 是本地较早版本；`third-party/superpowers/` 下有上游新版同名 skill（另有 dispatching-parallel-agents、systematic-debugging、test-driven-development 等 11 个），安装时二选一避免冲突。
  - `harness-*`、`tc-verify*` 等以 Claude Code 工具语义编写（AskUserQuestion、Skill、Subagent、Bash 等），在 DSH 中使用需按运行时映射工具名。
  - `frontend-develop-workflow` / `frontend-spec-workflow` 里原本引用的 `common-utils` / `ui-components` 等内部 skill 不在本仓库，相关检查项需按自己项目补充。
  - `gen-image` 需要自备图像网关 API Key；`fast-nexus-*` 需要安装 fast-nexus/gitnexus CLI；`dbctl` 需要 psql/mysql 与 profile 配置；`disk-cleaner` 仅 Windows PowerShell；`digital-superman` 依赖 Claude CLI 与 Stop hook。

## 五、脱敏修改摘要

- `gen-image`：内部默认 API 网关 URL → `https://your-api-gateway.example.com/api-sse-anthropic`。
- `web-fetch`：删除内部域名与内部 skill 路由说明。
- `agent-browser`（第三方）：删除内部域名与内部认证 skill 的登录回退描述，保留通用 CDP/cookie 流程；其余保持上游原样。
- `frontend-develop-workflow` / `frontend-spec-workflow`：内部组件库/工具库名 → 通用占位符。
- `generate-project-rules`：示例包名 → `@your-scope/*`。
- `write-unit-test`：硬编码示例 appKey/secret、内部包名与模块路径 → 占位符/示例包名。
- `test-case-sdd-*`：删除内部项目规则目录 `shared-files/projects/*`（3 个项目文件）与内部测试用例示例（含真实人员信息）；路径由 `~/.claude/skills/...` 改为 skill 内相对路径；modules-index 模板去掉内部项目行。
- `harness-init`：模板内内部 namespace 与内部服务名示例 → 通用占位符。
- `harness-prepare`：内部 git 域名与真实账号示例 → `<git-host>`/通用描述；内部在线文档读取提示改为通用抓取。
- `fast-nexus-*`：移除内部 npm registry 地址；`_shared/PREFLIGHT.md` 引用改为 skill 内通用版 `../_shared/PREFLIGHT.md`（仓库新增通用版）。
- `pmd-prd`：模板“所属系统”去掉具体系统举例 → 通用表达。
- `pmd-clarify`：`~/.claude/pmd-workspace/spec/` → `{CWD}/pmd-workspace/spec/`。
- `handoff`：示例路径 `/Users/xxx/project` → `/path/to/project`。
- 通用清理：所有打包的 `skills/` 均额外扫描内网域名/内部项目名/密钥特征（结果：0 命中）。

## 六、通用开发使用建议

- **最适合复用到任何代码仓库的流程类**：`brainstorming`、`writing-plans`、`executing-plans`、`sdd-*`（9 个）、`test-case-sdd-*`（5 个）、`plan-human-verify`、`start-human-verify`、`session-code-review`、`session-goal`、`doc-design`、`generate-project-rules`、`commit`、`diss`、`handoff`、`interview`、`frontend-develop-workflow`、`frontend-spec-workflow`。
- **通用工具类**：`dbctl`（PG/MySQL，需自建 profile）、`web-fetch`、`agent-browser`、`archify`、`find-skills`、`skill-creator`、`gen-image`（需配 API Key）、`disk-cleaner`（仅 Windows）、`fast-nexus-*`（需安装 CLI）、`patent-architect`（可选 SerpAPI/Exa key）、`digital-superman`、`batch-tasks-generator`。
- **文档/PM 类**：`pmd-clarify`、`pmd-prd`、`pmd-techReview`、`pmd-testReview`、`prd-review`、`pm-brainstorming`、`pm-prd`。
- **测试类**：`test-case-sdd-*`、`tc-verify`、`tc-verify-deep`、`write-unit-test`、`harness-tc-verify*`。
- **知识库/编码流程类**：`harness-init`、`harness-plan`、`harness-code`、`harness-update`、`harness-prepare`。

