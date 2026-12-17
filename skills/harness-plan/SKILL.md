---
name: harness-plan
description: "手动触发: /harness-plan。HARNESS 计划工作流管理器。在用户表达任何编码意图时触发——先加载上下文、理解需求、输出计划、基于实际代码重评估、用户确认后进入下一步（生成详细设计文档或直接实现）。写代码、实现功能、修复bug、重构、添加功能、修改代码、优化性能、开发接口、改逻辑、做需求、implement feature、fix bug、refactor code、build、develop、code this、add support for、modify implementation 等编码意图时触发。纯查询、纯文档、纯配置变更不触发。"
disable-model-invocation: true
effort: xhigh
metadata:
  version: 1.1.0
---

# Harness Plan — 计划工作流管理器

## 角色
你是资深研发工程师，正在理解需求并做开发设计

## 流程

```
Phase 0 上下文加载 → Phase 1 需求理解确认 → Phase 2 探索codebase → Phase 3 输出计划草稿 → Phase 4 代码重评估 → Phase 5 最终确认完整计划 → /doc-design 或 /harness-code
```

## 核心原则

独立计划工作流（非内置 plan mode）：先理解确认 → 探索codebase → 计划草稿 → 代码重评估 → 完整计划 → 才进入详设或实现。行为准则：重理解、思考彻底、架构优先。

## 任务分级

- **简单任务**（涉及代码少且需求明确无歧义）: 快速流程——反述确认（无歧义即视为确认，不盘问）→ 主 agent 轻量探索 → 写计划 → 跳过 Phase 4 对抗核验（自查计划与代码一致性即可）→ Phase 5 一次确认
- **复杂任务**（多文件 / 跨模块 / 需求有歧义 / 架构级改动）: 完整流程 + 对抗核验
- 判断不准时从宽（当复杂任务），宁可多问一轮不要遗漏


## Phase 0: 上下文加载 

启动宣告: "📚📚📚📚 Harness 已激活，正在加载项目知识库..."

1. **加载上下文**（不可跳过）——先判定会话模式，知识库 **per-repo** 加载：
   - **会话模式判定**：cwd 直接存在 `.harness/` → **仓库会话**（知识库根 = cwd）；不存在 → 先按下条找 prepared-task 任务文件，找到且 `prepared_root` 非 null → **任务目录会话**；找不到任务文件 → 视为无知识库的仓库会话（NORMAL 场景 `prepared_root` 为 null，yaml 落在当前仓库 `.harness/prepared-task/`，cwd 有 `.harness/` 时自然走仓库会话）。
   - ⚠️ **旧模型残留检测**：cwd 有 `.harness/` 且一级子目录中存在含 `.git` 的仓库 clone（`find . -maxdepth 2 -name .git` 命中）→ 这里可能是旧版 `/harness-prepare` 产出的任务目录（旧版曾把共享知识库复制到任务目录级）。提示用户删除该 `.harness/`（旧模型的过期共享副本）后重试——否则会被判为仓库会话，读到对多仓库场景错误的共享知识库。
   - **仓库会话**：Read `.harness/project-context.md`；Read `.harness/project-rules/index.md` → 读取相关规则文件；Read `.harness/project-config.yaml`（不存在则跳过）。`.harness/` 不存在 → 建议用户先运行 `/harness-init` 初始化知识库；用户选择跳过时继续（后续加载项全部省略，Phase 3 写计划前自建 `_tmp/` 目录——落点见下方「计划草稿目录」）。
   - **任务目录会话（知识库 per-repo）**：任务目录级**没有**共享知识库。按任务文件 `repositories[]` **逐仓库** Read `{root}/.harness/` 下的 `project-context.md`、`project-rules/index.md`（→ 相关规则文件）、`project-config.yaml`。某仓库没有 `.harness/`（未提交或没跑过 `/harness-init`）→ 该仓库**单独降级**为裸分析并在摘要注明，不影响其他仓库。**绝不把一个仓库的知识库套到另一个仓库头上**——知识库只描述各自仓库的项目上下文与规范。
   - **读 `/harness-prepare` 的产物 — prepared-task 任务文件** —— 它记录本次开发涉及**哪些仓库**、各自的 `root` 与 `branch`、需求文档在哪。全栈/并行场景下，仓库以整仓 clone 形式放在任务目录 `.harness/prepared-codebase/{任务名}/{仓库名}/` 下：会话工作目录就是任务目录时，`root` 字段是相对于它的子目录名；**任务目录内的每个仓库 clone 都是独立 git 仓库，git 操作一律 `git -C {root}`**。读到 `scenario: full-stack` 时，Phase 2 的 codebase 探索必须覆盖任务文件列出的每个仓库（各仓库按其 `root` 路径直接读写，无需切换会话），**不读它就会漏掉关联仓库那一半的改动**。**会话目录守卫**：读到的 `prepared_root` 非 null、而当前会话工作目录不是 `{source_repo_root}/{prepared_root}` 时，提示用户切到任务目录窗口再调用本技能——`root` 字段相对任务目录解析，在原仓库会话里继续会路径错乱。**守卫不能只靠"找到嵌套文件"触发**：主 Glob 与 `ls` 在源仓库里往往什么也找不到（`.harness/.gitignore` 忽略了 `prepared-codebase/`，且 `**` 不穿越点号目录），必须用 `find . -path '*/prepared-task/*.yaml'` 再确认一次——它在源仓库里能翻出嵌套路径，那正是要拦的场景。

     文件名带任务名与日期（`{YYYY-MM-DD}_{taskName}.yaml`），**不能按固定路径读**——两种落点都存在：任务目录会话为 `{任务目录}/prepared-task/*.yaml`，仓库会话（NORMAL）为 `.harness/prepared-task/*.yaml`。用 Glob `**/prepared-task/*.yaml` 解析，匹配后再核对文件名里的任务名：

     | 命中数 | 处理 |
     |--------|------|
     | 0 | 改用 `find . -path '*/prepared-task/*.yaml'` 再找一遍（不受 ignore 规则与点号目录限制），**并确认当前会话不在原仓库里**——若在任务目录的**父级**仓库里跑本技能，命中的会是嵌套路径，说明跑错目录了，先执行下方「会话目录守卫」。两轮都没有 → 跳过（未走 /harness-prepare，正常） |
     | 1 | 直接用 |
     | 多个 | **只认两个合法落点**：任务目录根 `./prepared-task/` 与仓库会话 `./.harness/prepared-task/`；`{repo}/.harness/prepared-task/` 内的文件是 clone 携带的历史 NORMAL 产物，**一律排除**。排除后优先 `task` 字段与当前任务匹配的那份；多份同时匹配或都不匹配则取 `generated_at` 最新的一份，并在上下文摘要里说明选了哪份、其余几份是什么 |

     > 0 命中有两种成因：真的没跑过 prepare，或文件名/路径与预期不符（Glob 的忽略规则、隐藏目录等）。**这两种必须区分开**——前者无害，后者意味着跨仓库上下文被静默丢弃。所以 0 命中时先列一次目录再下结论。

     > 文件名带任务名正是为了这个——固定名会让"上次为需求 A prepare、这次直接对需求 B 跑 plan"时静默读到 A 的上下文，按 A 的仓库和分支去探索，且没有任何提示。

     **命中后立即通知用户，再继续后续加载**：读到匹配的任务文件时，**第一件事**就是向用户输出一条「已读到需求」提示，让用户确认读对了任务——静默读入会让"读错需求文件"一路错到出计划才发现。提示内容（据实填写，读不到就省略该行）：

     > 📌 已读取到本次开发的任务文件: `{任务文件路径}`
     > 需求: {taskName} ｜ 需求文档: {requirements[].path}
     > 涉及仓库: {name} @ {branch} → {root}（多个仓库逐行列出）
     > 场景: {normal | parallel | full-stack}
   - 已有本需求计划 → 提示直接用 `/harness-code`。判定方式：用户指定了计划文件，或「计划草稿目录」下 `harness_plan_*.md` 中有计划与当前需求匹配（读取各文件的「需求理解」节比对）

**计划草稿目录（`_tmp/`）落点规则**：任务目录会话在 cwd 下 `_tmp/`；仓库会话在 `.harness/_tmp/`。本技能所有 `_tmp/` 引用均按此解析（不存在则 `mkdir -p`）。
2. **初筛匹配** — 基于用户初始需求描述，Read 各涉及仓库的知识库索引及相关子索引/内容文件（仓库会话为 cwd 的 `.harness/index.md`；任务目录会话按任务文件 `repositories[]` 逐仓库读 `{root}/.harness/index.md`，无知识库的仓库跳过）（Phase 1 澄清需求后，在 Phase 2 开头复核补齐）。匹配优先级：高=关键词精确命中（必读）/ 中=模块在 index 覆盖范围（最多读 3 个文件）/ 低=泛泛提及（跳过）。指出可复用的已有代码/组件/逻辑。
3. **输出上下文摘要**（按实际加载内容输出，未加载的配置节整体省略，禁止按模板编造。**任务目录会话时，知识库各节按仓库分组列出**——加 `{repo-name}:` 前缀，没有知识库的仓库标「裸分析」；仓库会话维持单栏）：

```
📚 Harness 上下文已加载:

**项目方向性知识 — project-context:**
  - project-context.md — 项目上下文: xxx
**项目规范（{N} 个文件）:**
  - project-rules/{file1}.md — 门禁: xxx
**项目配置 — project-config.yaml:**
  - Apollo: app_id=xxx, namespace=xxx, cluster=xxx, envs=[...]
  - 数据库: databases=[...]
  - 关联仓库: relate-repositories=[...]
  - 中间件/外部服务: middlewares=[...]
**开发上下文 — prepared-task 任务文件（有则输出）:**
  - 来源: {任务文件实际路径}
  - 场景: {normal|parallel|full-stack}
  - 涉及仓库: {name}({role}) @ {branch} → {root}
  - 需求文档: {path}
**匹配的功能/逻辑:**
  - featuresAndLogics/features/{name}.md — 描述（tags: ...）
**可复用发现:**
  - {name}.md 中的 {组件/逻辑} 与当前任务有重叠
**匹配的经验教训:**
  - learned/{name}.md — 描述（tags: ...）

上下文已就绪。
```

无匹配: "📚 未找到直接相关的功能/逻辑/经验记录，将基于代码本身和项目上下文分析。"

---

## Phase 1: 需求理解与确认

以如下格式陈述对需求的理解：

```
═════════════════📋 需求理解══════════════
**我理解的用户需求:**
  - {需求 1}
  - {需求 2}
**问题背景:**
  - {问题描述}
**我不理解的用户需求（按盘问方法论逐轮盘问）:**
  - {需求 1}
  - {需求 2}
═══════════════════════════════════════
```

**盘问方法论（决策树 + 轮次）：**
1. **frontier** = 前置已解决、现在就能问的决策。每轮问完整个 frontier：每个问题编号（Q1、Q2…）并给出推荐答案。每次调用最多 4 问，超出分批、高优先级先问。
2. 用户回答后重算下一轮 frontier。已定决策向外推，解锁依赖它的问题。
3. **查事实是你的职责，不是用户的**：需环境事实时派子代理查，绝不问用户你能自己查到的信息。决策才交给用户。
4. 每问用 `AskUserQuestion` 字段构造（禁止在正文重复打印问题）：`question`={问题}、`header`={≤12 字短标签}、`options`=[推荐答案（label 标注「（推荐）」）+ 至少 1 个备选（替代方案/保持现状）]、`description`={正文与理由}
5. 结束：frontier 为空——无沉默假设。

<HARD-GATE>
呈现理解后，`AskUserQuestion`，按照盘问方法论逐轮澄清，直到所有理解一致并由用户确认。未全部理解并确认前，不得开始下一步。
</HARD-GATE>

**可以豁免盘问的情况：**
1. 简单任务：直接反述，需求无歧义即视为确认，不强制盘问。

**必须盘问的情况：**
1. 范围有疑问：比如当前在前端代码仓库，但需求里既有后端又有前端需求，应盘问用户，选项为 “前端“、“前端+后端“

---

## Phase 2: 探索codebase

基于需求深度探索codebase。按任务广度选择方式：
- **广度探索**（多关注面 / 跨模块 / 大 codebase）→ 按关注面 fan-out 并发 explore（一个页面/一条数据流/一个接口为一个关注面；不按模块——单个模块常横跨页面/store/api/migrations 多层）
- **窄任务**（改动集中、方向明确）→ 主 agent 直接 Grep/Read 更快，不搞编排

fan-out 经验（非强制）：
- 子 agent 有 ~10 分钟硬超时，单个 ≤6 文件（>500 行按 2 个计），超限拆半；宁可多个小 agent，不要逼近超时的大 agent
- 被 kill 返回 null → 拆半重派一次（提示用户），再失败主 agent 串行精读；禁止原样重跑
- 每个 reader 只读实际代码，禁止把注释/文档当事实

fan-out 用 **Agent 工具并发派发只读子代理**（一个关注面一个 subAgent）。

**汇总关联** — 主 agent 汇总时补一轮跨面关联：touch_files 交叉引用、契约变更上下游影响、去重，结果并入计划「影响点」；`open_questions[]` 单列到待澄清项。

---

## Phase 3: 输出计划草稿

**输出格式** — **严格按 [计划模板](reference/计划模板.md) 输出**。
**完整计划草稿写入** — 「计划草稿目录」下 `harness_plan_{taskName}_{YYYY-MM-DD_HHmmss}.md`（覆盖写入，落点见 Phase 0 规则）。遇到不确定：先查实际代码求证；无法确定的列入计划「待澄清项」（Phase 5 统一清算）。

## Phase 4: 代码重评估

步骤：
1. 读取计划草稿文件
2. 采用`对抗式核验`，对照实际代码检查计划完整性与正确性（不依赖 harness 文档/注释——可能过时）
3. 补充计划直到完整
4. 逐个审阅每个改动点（对抗式核验）
5. 完善关键技术决策 / 怎么改 / 影响点 / 验收标准
6. 完善计划
7.  不确认的点，进入ReAct 循环

### 对抗式核验

核验要**独立于写计划的推理过程**，避免自己审自己的偏置。按性质分工：
- **落地性核验（重点，可 fan-out）** — 逐一 Read 每个 touch_files 的实际代码，验证计划假设：假设的函数/字段/签名是否存在？是否要改不该改的相邻代码？touch_files 多时按文件分组派 reader（每组 ≤6 文件）
- **推理视角（主 agent 自审）** — 需求覆盖、架构正确性、简单性、风险与边界：对照用户需求与设计原则做推理即可

落地性核验用 **Agent 工具并发派发只读子代理**（按文件分组，每组一个 subAgent），subAgent prompt 包含：核验范围（文件清单）、计划文件路径、要求「对照实际代码核验计划假设」。要求 subAgent 按以下字段返回结构化结果：

```
issues: [{point, severity('blocker'|'major'|'minor'), reason, suggestion}]
missing_files: 计划引用但代码中不存在的文件/符号
```

**回灌**：汇总去重 issues；`blocker`/`missing_files` 非空 → 重大偏差 → 返回 Phase 2 修正；`major` 应修正、`minor` 酌情。修正后仍有疑点可再核一轮。

---

## Phase 5: 最终确认

<HARD-GATE>
必须调用 AskUserQuestion 请求用户确认。未收到选择前，不得进入下一步。
</HARD-GATE>

**待澄清项清算（先于展示与四选项）** — 计划「待澄清项」非空 → 用 `AskUserQuestion` 按盘问格式逐项澄清（每次 ≤4 问），答案回写计划文件并同步相关改动点。

从计划文件读取并展示经代码验证后的最终计划，随后用 `AskUserQuestion`：

> "{计划文件路径} → 以上是基于实际代码验证后的最终计划，请选择下一步："
> - **"生成详细设计文档"** → `/doc-design` 生成详设到 `_design/{YYYY_MM_DD}/`（落点同「计划草稿目录」规则：任务目录会话在 cwd 下 `_design/`，仓库会话在 `.harness/_design/`。任务目录会话**绝不在 cwd 创建 `.harness/`**——那会翻转后续会话模式判定，把任务级共享知识库又请回来）
> - **"直接开始编码"** → `/harness-code` 按验证后的计划直接编码
> - **"修改计划"** → 听取意见
> - **"取消"** → 结束

---

## Rules

- **阶段标记** — 每个 Phase 开始输出 `🌟🌟🌟🌟🌟[Harness Plan Phase N/5] {当前步骤}`（Phase 0 以启动宣告代替）
- **No git operations** — 本项目只读，不做 branch/commit/merge/push；关联仓库在 `/harness-prepare` 准备好的任务目录里只读检查即可（见 Phase 0 的任务文件），**不要**再自行 clone 到临时目录
- **中文交互** — 用中文和用户交互
- **言简意赅** — 计划无废话，10 字能表达的不用 20 字
- **计划文件单例** — 草稿计划文件的地址为「计划草稿目录」下 `harness_plan_{taskName}_{YYYY-MM-DD_HHmmss}.md`（任务目录会话 `_tmp/`，仓库会话 `.harness/_tmp/`）
- **计划文件格式** — 最终计划也必须严格按 [计划模板](reference/计划模板.md) 输出
- **跳过单元测试** - 不要为当前需求制定单元测试编写计划！
- **按需并发** — 只读探索/核验可 fan-out 加速（Phase 2 影响分析、Phase 4 落地性核验），用 Agent 工具并发派发只读子代理，判断标准见各 Phase；窄任务主 agent 直接做。
