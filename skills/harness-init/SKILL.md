---
name: harness-init
description: "手动触发: /harness-init。在项目根目录初始化 .harness/ 知识库结构，包含 featuresAndLogics（功能+逻辑）、learned（经验教训）、project-context（项目上下文）、project-rules（项目规范）四大模块，每个内容目录自带 index.md（project-context.md 为单一文件无需索引）。"
disable-model-invocation: true
effort:max
metadata: 
  version:1.0.0
---
# Harness Init — 初始化项目知识库

在项目根目录创建 `.harness/` 知识库完整结构。一次性操作，为 `harness` 技能提供数据基础。

**本技能遵循计划模式：先检查现有状态 → 展示创建计划 → 用户确认 → 再执行。**

## Process Flow

```dot
digraph harness_init {
    rankdir=TB;
    node [fontname="Helvetica"];

    "Check .harness/\nexists?" [shape=diamond];
    "Show current\nstructure (ls -R)" [shape=box];
    "User choose\naction" [shape=diamond];
    "Repair missing\ndirs + index.md" [shape=box];
    "Regenerate all\nindex.md only" [shape=box];
    "Show creation\nplan" [shape=box];
    "User confirm?" [shape=diamond];
    "mkdir -p\n(all directories)" [shape=box];
    "Write 5\nindex.md files" [shape=box];
    "Scan source\ncode thoroughly" [shape=box];
    "Show outline\nAskUserQuestion" [shape=box];
    "Generate all\ncontent docs" [shape=box];
    "Update all\nindexes" [shape=box];
    "Done" [shape=box];

    "Check .harness/\nexists?" -> "Show current\nstructure (ls -R)" [label="exists"];
    "Check .harness/\nexists?" -> "Show creation\nplan" [label="not found"];
    "Show current\nstructure (ls -R)" -> "User choose\naction";
    "User choose\naction" -> "Repair missing\ndirs + index.md" [label="repair"];
    "User choose\naction" -> "Regenerate all\nindex.md only" [label="regenerate"];
    "User choose\naction" -> "Done" [label="cancel"];
    "Repair missing\ndirs + index.md" -> "Done";
    "Regenerate all\nindex.md only" -> "Done";
    "Show creation\nplan" -> "User confirm?";
    "User confirm?" -> "Done" [label="cancel"];
    "User confirm?" -> "mkdir -p\n(all directories)" [label="confirm"];
    "mkdir -p\n(all directories)" -> "Write 5\nindex.md files";
    "Write 5\nindex.md files" -> "Scan source\ncode thoroughly";
    "Scan source\ncode thoroughly" -> "Show outline\nAskUserQuestion";
    "Show outline\nAskUserQuestion" -> "Done" [label="cancel"];
    "Show outline\nAskUserQuestion" -> "Generate all\ncontent docs" [label="confirm"];
    "Generate all\ncontent docs" -> "Update all\nindexes";
    "Update all\nindexes" -> "Done";
}
```

**启动宣告:** "我正在使用 harness-init 技能来初始化项目知识库。"

## Step 1: 检查现有 Harness

检查当前工作目录下是否已存在 `.harness/` 目录。

- **已存在:** 用 `ls -R .harness/` 展示当前结构，然后用 `AskUserQuestion`：
  - **"仅修复缺失目录和 index.md"** — 补充缺失的子目录和空 index.md，不触碰已有内容文件
  - **"重新生成全部 index.md"** — 扫描所有已有内容文件，基于实际内容重建所有 index.md（不修改内容文件本身）
  - **"取消"** — 停止
- **不存在:** 继续 Step 2。

## Step 2: 确认创建计划

展示即将创建的结构：

```
📋 即将在项目根目录创建:

.harness/
├── .gitignore                            # 忽略 _tmp/ 、prepared-codebase/、prepared-task/
├── index.md                              # 知识总索引
├── featuresAndLogics/
│   ├── features/
│   │   └── index.md                      # 功能索引
│   └── logics/
│       └── index.md                      # 逻辑索引
├── learned/
│   └── index.md                          # 经验教训索引
├── project-context.md                    # 项目上下文
├── project-rules/
│   └── index.md                          # 项目规范索引
└── project-config.yaml                   # 项目挂链查询清单（Apollo / 数据库 / 关联仓库 / 中间件）
```

用 `AskUserQuestion` 确认： **["确认创建", "取消"]**。

## Step 2.5: 生成 `project-config.yaml`

内容模板，参考 ./references/project-config-temp.yaml

- **丰富的注释**：`project-config.yaml` 中需要提供丰富的注释，以方便用户理解和后续手动填入。
- 顶层 4 键对应 4 类挂链对象：`apollo`（配置）/ `databases`（数据库，列表支持同类型多实例）/ `relate-repositories`（关联仓库）/ `middlewares`（中间件与外部服务）。
- 定位：code review 阶段「挂链查询」依据——改动接口/字段/配置时，顺着清单追到关联仓库调用方、数据库表、Apollo key、下游服务。

## Step 3: 创建目录结构

```bash
mkdir -p .harness/featuresAndLogics/features \
         .harness/featuresAndLogics/logics \
         .harness/learned \
         .harness/project-rules
```

## Step 3.5: 创建 .harness/.gitignore

在 `.harness/` 内写入 `.gitignore`，忽略临时目录与本地配置（避免把本机敏感配置/中间产物提交进版本库）：

```gitignore
_tmp/
prepared-codebase/
prepared-task/
```

> 已存在时不覆盖。

## Step 4: 创建所有 index.md

按以下顺序创建索引文件。

### `.harness/index.md` — 总索引

```markdown

# Harness Index — 项目知识总索引

> 最后更新: {当前日期 YYYY-MM-DD}

---

## Features & Logics — 功能与逻辑

功能需求到代码位置的映射，以及核心逻辑流程文档。

| 类型 | 名称 | 文档 | 核心路径 / 描述 |
|------|------|------|----------------|
| - | - | - | - |

→ 详见 [featuresAndLogics/features/index.md](featuresAndLogics/features/index.md)
→ 详见 [featuresAndLogics/logics/index.md](featuresAndLogics/logics/index.md)

---

## Learned — 经验教训

开发过程中踩过的坑、关键问题的解决方案。

| 名称 | 文件 | tags |
|------|------|------|
| - | - | - |

→ 详见 [learned/index.md](learned/index.md)

---

## Project Rules — 项目规范

开发门禁、编码规范、实现规范、技术规范、字段规范。

| 名称 | 文件 | 类别 |
|------|------|------|
| - | - | - |

→ 详见 [project-rules/index.md](project-rules/index.md)

---

project-context.md — 项目上下文，单一文件无需索引。

## 快速参考

| 目录 | 用途 | 文件命名 |
|------|------|---------|
| `featuresAndLogics/features/` | 功能→代码映射 | `{feature-name}.md` |
| `featuresAndLogics/logics/` | 核心逻辑文档 | `{logic-name}.md` |
| `learned/` | 经验教训 | `{topic-name}.md` |
| `project-context.md` | 项目方向性知识（目标、架构、设计原则、核心约束） | - |
| `project-rules/` | 项目规范（门禁、编码规范） | `{rule-name}.md` |

> 所有文件名使用 kebab-case。非 index 文件必须有 frontmatter: name, 摘要, tags。

---
*由 harness-init 创建于 {当前日期 YYYY-MM-DD}*
```

### `.harness/featuresAndLogics/features/index.md`

```markdown
# Features 功能索引

> 最后更新: {当前日期 YYYY-MM-DD}

| 名称 | 文件 | 状态 | 核心代码路径 | 迭代记录 | tags |
|------|------|------|------------|---------|------|
| - | - | - | - | - | - |
```

### `.harness/featuresAndLogics/logics/index.md`

```markdown
# Logics 逻辑索引

> 最后更新: {当前日期 YYYY-MM-DD}

| 名称 | 文件 | 描述 | 相关功能 | 迭代记录 | tags |
|------|------|------|---------|---------|------|
| - | - | - | - | - | - |
```

### `.harness/learned/index.md`

```markdown
# Learned 经验教训索引

> 最后更新: {当前日期 YYYY-MM-DD}

| 名称 | 文件 | tags |
|------|------|------|
| - | - | - |
```

### `.harness/project-rules/index.md`

```markdown
# Project Rules 项目规范索引

> 最后更新: {当前日期 YYYY-MM-DD}

| 名称 | 文件 | 类别 | tags |
|------|------|------|------|
| - | - | - | - |

**类别说明:**
- **门禁** — 禁止做的事情，触犯即阻塞
- **编码规范** — 代码风格、命名、注释等
- **实现规范** — 设计模式、架构约束、性能策略（如不能默认用 limit 限制查询）
- **技术规范** — 技术选型、版本要求、中间件使用
- **字段规范** — 数据库字段、API 字段、枚举定义
```

## Step 5: 基于源码生成完整项目知识库

**核心原则：代码注释和项目文档可能严重落后，所以绝对不要相信代码注释和项目的文档！所有逻辑和事实必须以代码实现为准。**

**init 必须产出完整的 .harness/ 文档**，不只是骨架。内容填充逻辑：深度扫描源码实现 → 生成详细的内容生成计划 → 用户确认 → 批量生成所有文档。

### Step 5 编排总览（Workflow 工具 / ultracode）

```
5.1 深度源码扫描           5.2 生成大纲           5.3 批量生成            5.4 重建索引
parallel 多模块 reader  →  汇总落盘大纲       →  用户确认后 pipeline  →  重建叶子+总索引
+ completeness critic      _tmp/harness_init_     每篇文档走              （遵循 harness-update）
phase('scan-complete')      plan.md              读码→起草→自校
落盘 _tmp/harness_init_                          phase('docs-done')
scan.md
                            ⬇ HARD-GATE（截断）
                            用户确认大纲
```

**门控铁律**：5.1 必须在 5.2 HARD-GATE 之前 `phase('scan-complete')` 收口 + 落盘 `_tmp/harness_init_scan.md`；5.3 pipeline **只能在 5.2 用户确认后启动**。Workflow 不得与 HARD-GATE 交叉。运行时不支持 Workflow 工具 → 各阶段退回逐个 spawn Explore subAgent 或主 agent 串行，落盘与门控规则不变。

### 5.1 深度源码扫描

**从代码实现中提取（拒绝从注释/文档推导）：**

| 维度 | 提取方法 |
|------|---------|
| 技术栈 | 从 `dependencies` / `devDependencies` 推导实际使用的框架和库 |
| 模块划分 | 从目录结构 + `import` 语句推导模块边界和依赖关系 |
| 路由/API | 从路由定义代码中提取实际的端点列表 |
| 数据模型 | 从 `interface`/`type`/`struct` 定义中提取核心实体和字段 |
| 业务流程 | 从入口 → 路由 → handler → 数据层的实际调用链推导 |
| 功能 | 项目中已实现的功能 |
| 外部集成 | 从依赖列表和配置文件中推导数据库、缓存、消息队列等 |

#### 5.1 编排：parallel 多模块 reader + completeness critic（Workflow 工具）

**何时用**：项目含 ≥2 个顶层模块时启用。**简单项目豁免**：单模块/小项目 → 主 agent 自行扫描，不启动 Workflow。

**用什么模式**：`parallel` reader panel——**按顶层模块切（不是按维度切，维度是每个 reader 内部都要覆盖的提取项）**；末尾加一个 completeness critic 卡覆盖度。reader 全程只读实际代码，**拒绝从注释/文档推导**。

**脚本骨架**：
```js
phase('scan')
const scan = (await parallel(topLevelModules.map(m => () =>
  agent(`只读扫描模块 ${m}，按上面维度表逐项提取，拒绝依赖代码注释/项目文档推导事实`,
    { schema: {
        module: 'string',
        tech_stack: 'string[]',
        entry_files: 'string[]',
        routes_api: 'string[]',
        entities: 'object[]',          // [{name, fields[]}]
        data_flow: 'string',
        features: 'string[]',
        external_integrations: 'string[]',
        open_unknowns: 'string[]'      // 代码中无法确定的维度
      } })))).filter(Boolean)

// completeness critic：核验入口/路由/数据模型/外部集成是否漏扫
const check = await agent(
  `核验扫描覆盖度。已扫模块:${scan.map(s=>s.module).join(',')}。是否漏了入口/路由层/数据模型/外部集成？默认 complete=false`,
  { schema: { complete: 'boolean', missing: 'string[]', reason: 'string' } })
// check.complete===false → 对 missing 再起一轮 reader 扫描，再 critic（loop-until-budget，至多 2 轮）
```

**结果如何回灌门控**：
1. critic 通过后 `phase('scan-complete')`，把全部 scan 结果落盘到 `.harness/_tmp/harness_init_scan.md`——这是 5.2 大纲的**唯一数据源**。
2. `open_unknowns[]` → 对应文档字段填 `（待补充）`，对接现有「代码中无法确定的填（待补充）」规则。
3. scan 全程只读，不触碰 5.2 HARD-GATE；落盘完成 → 进入 5.2。

### 5.2 生成完整文档大纲

基于 5.1 的源码扫描结果，整理所有将要创建的文档大纲。**必须包含功能文档和逻辑文档，不只是 project-context 和 project-rules。**

**规模指南：**
- 输出所有的功能文档
- 输出所有的逻辑文档

**大纲要求：**
- 每个功能/逻辑文档条目写一行摘要，说明从代码中发现了什么
- 大纲中已发现的模块名/逻辑名不用占位符，写实际名称
- 功能/逻辑数量超 5 个时，按模块分组列出

### 大纲输出方式：写入临时文件

**为节省上下文 token，完整大纲写入临时文件，对话中仅输出摘要。**

1. 将完整大纲写入 `.harness/_tmp/harness_init_plan.md`（覆盖写入），格式如下：

```
📋 .harness/ 知识库初始化大纲

project-context.md（每次编码强制加载的项目方向性知识）:
  — 项目概述（目标、架构、设计原则、核心约束）
project-config.yaml（项目挂链查询清单，code review 阶段追关联对象）:
  - Apollo 配置 / 数据库 / 关联仓库 / 中间件与外部服务
project-rules/（每次编码强制加载的项目规范）:
  - {rules-1}.md — 基础开发规范

featuresAndLogics/features/（功能→代码映射）:
  - {feature-1}.md — {从代码中发现的功能模块}
  - {feature-2}.md — ...
  （功能数量取决于项目规模）

featuresAndLogics/logics/（核心逻辑流程）:
  - {logic-1}.md — {从代码中发现的核心逻辑}
  （逻辑数量取决于项目规模）

learned/（经验教训）:
  （初始为空，后续通过 harness-update 补充）
```

2. 在对话中仅输出大纲摘要：各类文档数量、关键模块名列表（不超过 10 行）

用 `AskUserQuestion` 确认大纲：

> "以上是基于源代码分析生成的 .harness/ 知识库初始化大纲（完整大纲见 `.harness/_tmp/harness_init_plan.md`）。请确认："
>
> 选项：
> - **"确认创建"** → 按大纲批量生成所有文档
> - **"调整大纲"** → 用 `AskUserQuestion` 提供调整方向选项：增删文档、合并拆分、修改重点

### 5.3 批量生成所有文档

**用户确认大纲后，一次性生成所有文档，不逐文件确认。**

#### 5.3 编排：pipeline 每篇文档独立走 读码→起草→自校（Workflow 工具）

**何时用**：大纲文档数 > 3 时启用 pipeline。**文档数 ≤ 3** → 主 agent 串行生成，不启动 Workflow（对齐 harness-update 的 ≤3 不并行）。

**启动前置**：5.2 HARD-GATE 必须已通过；pipeline 严禁在用户确认前启动。

**用什么模式**：`pipeline`，每篇文档 = 一个 item，独立走 3 stage（无屏障，A 篇在校验时 B 篇已在起草）。

**脚本骨架**：
```js
phase('generate-docs')
await pipeline(outlineDocs,
  // stage1：精读该文档涉及的代码，只抽事实
  d => agent(`精读 ${d.target_files} 抽取事实，用于生成 ${d.path}`, { schema: { facts: 'object' } }),
  // stage2：按对应模板起草，只允许用 stage1 的 facts，不许编造
  d => agent(`按 ${d.template} 模板起草 ${d.path}，仅使用上一步 facts`, { schema: { content: 'string' } }),
  // stage3：自校——frontmatter 齐全 / 代码路径真实存在 / 无编造
  d => agent(`自校 ${d.path}：frontmatter(name/摘要/tags)齐全？代码路径在文件系统真实存在？无编造？`,
    { schema: { ok: 'boolean', fixes: 'string[]' } }))
```

**结果如何回灌门控**：
1. stage3 `ok===false` → 按返回的 `fixes[]` 重走该 item 的 stage2/stage3（pipeline 内自愈，不中断其它文档）。
2. `ok===true` → 该篇内容落盘到对应 `.harness/{path}/{name}.md`。
3. `phase('docs-done')` 收口（全部文档落盘）→ 进入 5.4 索引重建。
4. 运行时不支持 Workflow → 按「生成顺序」主 agent 串行生成，自校准则不变。

#### 生成顺序：

1. `project-context.md`
2. `project-config.yaml`
3. `project-rules/{name}.md`
4. `featuresAndLogics/features/{name}.md` × N
5. `featuresAndLogics/logics/{name}.md` × N

#### 各文档内容要求（严格以代码实现为准）：

**project-context.md：**
- 以 ./references/project-context-temp.md 的内容格式为标准

**project-rules/{rule-name}.md：**
- 以 ./references/project-rules-temp.md 的内容格式为标准

**featuresAndLogics/features/{name}.md：**
- 以 ./references/feature-temp.md 的内容格式为标准

**featuresAndLogics/logics/{name}.md：**
- 以 ./references/logic-temp.md 的内容格式为标准

**生成规范：**
- 所有文件名使用 kebab-case
- 所有文件必须包含 frontmatter（name, 摘要, tags）
- 代码中无法确定的维度填 `（待补充）`，不编造
- 所有代码路径从实际文件系统获取，不用占位符

### 5.4 更新所有索引

按 harness-update 的"重建而非追加"原则，更新：

1. **重建叶子索引** `.harness/project-rules/index.md`、`.harness/featuresAndLogics/features/index.md`、`.harness/featuresAndLogics/logics/index.md` — `ls` 列出文件 → 逐一 Read 提取 frontmatter 和关键正文字段 → 按各索引的列定义重建表格 → 写入（project-context.md 是单一文件，无需索引）
2. **重建总索引** `.harness/index.md` — 将四类内容分别录入对应的子表 → 写入

## Step 6: 完成摘要

```
✅ Harness 知识库初始化完成

📁 已创建的目录结构:

.harness/
├── .gitignore                            # 忽略 _tmp/ 与 prepared-codebase/  与 prepared-task/
├── index.md                              # 总索引
├── featuresAndLogics/
│   ├── features/
│   │   ├── index.md                      # 功能索引
│   │   ├── {feature-1}.md                # ...
│   │   └── {feature-2}.md                # ...
│   └── logics/
│       ├── index.md                      # 逻辑索引
│       └── {logic-1}.md                  # ...
├── learned/
│   └── index.md                          # 经验教训索引
├── project-context.md                    # 项目概述、架构、核心逻辑、设计方向等
├── project-rules/
│   ├── index.md                          # 项目规范索引
│   └── {rule-name}.md                    # {rule-name}规范
└── project-config.yaml                   # 项目挂链查询清单（Apollo / 数据库 / 关联仓库 / 中间件）

📝 共创建 4 个目录、5 个 index.md、1 个 .gitignore、1 个 project-context.md、1 个 project-config.yaml、{N} 个内容文件

📊 内容覆盖:
  - project-context: 1 个（项目概述）
  - project-rules: N 个（项目局规范）
  - features: {N} 个
  - logics: {N} 个
  - project-config: 1 个（Apollo / 数据库 / 关联仓库 / 中间件）

💡 下一步: 使用 /harness 进行编码工作。project-context.md 和 project-rules 的全部文件会在每次 /harness 运行时强制加载；project-config.yaml 会在 Phase 0 加载、Phase 5 验证阶段使用。

📌 {从代码中无法确定的维度列表，建议用户后续通过 /harness-update 补充}
```

## Rules

- **计划模式** — 先展示创建计划 → 用户确认 → 再执行，不跳过确认步骤
- **代码实现为准**：代码注释和项目文档可能严重落后，所以绝对不要相信代码注释和项目的文档！所有逻辑必须要以代码实现为准！
- **必须深度扫描源码** — Step 5 不可跳过，必须逐一 Read 入口文件、路由、数据模型、核心业务模块的实现代码，从代码中提取事实而非从注释或文档
- **必须产出完整文档** — init 不只是建索引骨架，必须基于源码分析产出 project-context、project-rules、features、logics 四类内容文件
- **大纲确认后批量生成** — Step 5.2 展示大纲让用户确认 → Step 5.3 一次性生成所有文档，不逐文件确认
- **代码中无法确定的填（待补充）** — 不从代码推导的信息不编造，标记（待补充）并提示用户
- **遵循 harness-update 模板** — 所有内容文件按 harness-update 定义的模板格式生成
- **No git operations** — 不做 branch、commit、merge、push
- **中文输出** — 所有用户可见信息用中文
- **不覆盖已有内容文件** — 仅 index.md 可在用户明确选择时重新生成
- **每个目录必须含 index.md** — 初始化时全部创建
- **文件命名** — 全部 `{具体名称}.md`（kebab-case），index.md 除外
- **project-config.yaml 一并生成** — init 时必须在 `.harness/` 内生成该文件，注释需要丰富，提醒用户手动维护；已存在时不覆盖用户已填内容
- **`.harness/.gitignore` 一并生成** — init 时必须在 `.harness/` 内生成该文件，忽略 `_tmp/` 与 `prepared-codebase/` 以及 `prepared-task/`；已存在时不覆盖
- **索引重建而非追加** — 更新索引时 `ls` 全量 → 逐一提取 → 重建完整表格
- **计划写入临时文件** — 完整大纲写入 `.harness/_tmp/harness_init_plan.md`，对话中仅输出摘要，节省上下文 token
- **充分利用并发** — 优先用 Workflow 工具（ultracode）替代临场 spawn：5.1 用 `parallel` 多模块 reader + completeness critic 扫源码、5.3 用 `pipeline` 让每篇文档独立走 读码→起草→自校。所有 fan-out 必带 `{schema}` 强制结构化输出。**门控铁律**：5.1 scan 必须 `phase('scan-complete')` 收口 + 落盘 `_tmp/harness_init_scan.md` 后才进 5.2 HARD-GATE；5.3 pipeline 必须在 5.2 用户确认后启动。文档数 ≤ 3 / 单模块小项目豁免。运行时不支持 Workflow 工具 → 退回逐个 spawn Explore subAgent 或主 agent 串行，落盘与门控规则不变。
