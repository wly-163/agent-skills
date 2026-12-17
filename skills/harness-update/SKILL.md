---
name: harness-update
description: "手动触发: /harness-update。独立更新 .harness/ 知识库中的功能文档、逻辑文档、经验教训、项目上下文或项目规范。也可被 harness 技能在编码完成后调用。当用户说更新harness、记录这个功能、记下这个坑、更新规范、补充项目上下文、add to harness、update harness、record this 时触发。"
metadata:
  version: 1.1.0
---

# Harness Update — 更新知识库

独立更新 `.harness/` 知识库。支持五种更新类型，每种类型有对应的文档模板和索引更新路径。也可被 `harness` 技能在编码工作流完成后调用。

**本技能遵循计划模式：先输出更新计划到临时文件 → 用户确认 → 再执行。禁止黑盒直接写入 .harness/ 内容。**

## 目标知识库根（per-repo）

知识库是 **per-repo** 资产——本技能所有 `.harness/` 路径都相对一个**目标知识库根（KB root）**解析，Phase 1 开始前先判定，**一次只更新一个仓库的知识库**：

| 场景 | 判定方式 | KB root |
|------|---------|---------|
| 仓库会话 | cwd 直接存在 `.harness/` | cwd（现状行为不变） |
| 任务目录会话（`prepared-codebase/{slug}/`） | cwd 无 `.harness/` → `ls -d */.harness` 扫描一级子目录 | 按下方规则选一个 |

任务目录会话的选择规则：

- **0 个**子目录有 `.harness/` → 没有可更新的知识库：说明情况，建议在对应仓库先跑 `/harness-init` 并把 `.harness/` 提交进仓库，结束
- **1 个** → 先校验该仓库是否有实际改动（`git -C {repo} status --porcelain` 非空）：有 → 直接用，向用户输出一行「目标: {repo}/.harness/」；无 → `AskUserQuestion` 确认目标（用户想更新的可能是没有 `.harness/` 的那个仓库——那只能先在该仓库补知识库，**别把记录写进未改动的仓库**）
- **多个** → `AskUserQuestion` 列出让用户选（被 `/harness-code` 等上游调用且已指明目标仓库时，直接用指明的那个）

判定后，下文所有 `.harness/xxx` 路径（含 `.harness/_tmp/` 计划文件）一律读作 `{KB root}/.harness/xxx`。

## Process Flow

```dot
digraph harness_update {
    rankdir=TB;
    node [fontname="Helvetica"];

    "Phase 1\nChoose type\n+ collect info" [shape=box];
    "Fast path?\n(harness-code Phase 3)" [shape=diamond];
    "Extract from\nharness-code context" [shape=box];
    "Phase 2\nWrite plan to\n_tmp/update_plan_{taskName}_{YYYY/MM/DD:timeStamp}.md" [shape=box];
    "Phase 3\nUser confirm" [shape=diamond];
    "Execute:\nWrite + Update\nindexes" [shape=box];
    "Phase 4\nSummary" [shape=box];
    "Done" [shape=box];

    "Phase 1\nChoose type\n+ collect info" -> "Fast path?\n(harness-code Phase 3)";
    "Fast path?\n(harness-code Phase 3)" -> "Extract from\nharness-code context" [label="yes"];
    "Fast path?\n(harness-code Phase 3)" -> "Phase 2\nWrite plan to\n_tmp/update_plan_{taskName}_{YYYY/MM/DD:timeStamp}.md" [label="no"];
    "Extract from\nharness-code context" -> "Phase 2\nWrite plan to\n_tmp/update_plan_{taskName}_{YYYY/MM/DD:timeStamp}.md";
    "Phase 2\nWrite plan to\n_tmp/update_plan_{taskName}_{YYYY/MM/DD:timeStamp}.md" -> "Phase 3\nUser confirm";
    "Phase 3\nUser confirm" -> "Phase 1\nChoose type\n+ collect info" [label="modify", style=dashed];
    "Phase 3\nUser confirm" -> "Done" [label="cancel"];
    "Phase 3\nUser confirm" -> "Execute:\nWrite + Update\nindexes" [label="confirm"];
    "Execute:\nWrite + Update\nindexes" -> "Phase 4\nSummary";
    "Phase 4\nSummary" -> "Done";
}
```

**启动宣告:** "📝 正在启动 Harness 知识库更新（计划模式）..."

---

## Phase 1: 选择类型与收集信息

```
📝📝📝📝[Harness Update Phase 1/4] 选择类型与收集信息
```

### 快速路径（harness-code Phase 3 触发）

当 harness-update 被 `/harness-code` 技能的 Phase 3 调用时，harness-code 已经拥有关于本次改动的完整上下文。此时跳过 Phase 1 的 `AskUserQuestion`，直接从 harness-code 传递的上下文中提取信息。**Phase 2（输出计划）和 Phase 3（用户确认）不可跳过。**

| 信息 | 来源 |
|------|------|
| 更新类型 | harness-code 明确告知（feature/logic/learned/project-rules/project-context/project-config） |
| 内容范围 | harness-code 的改动摘要 + Phase 1 执行的实际代码变更 |
| 文件名 | 从 harness-code 上下文推断（kebab-case） |
| 目标知识库根 | harness-code 指明的目标仓库（任务目录会话下有多个 clone 时必须指明；多仓库改动时它会逐仓库多次调用本技能）；未指明按「目标知识库根」规则判定 |

✅ Phase 1 完成 → 进入 Phase 2

### 正常路径（用户直接调用 /harness-update）

先按「目标知识库根」一节完成 KB root 判定（含必要的 AskUserQuestion），再收集更新内容。

用 `AskUserQuestion` 一次性收集类型和全部内容信息：

> "你想更新哪种类型的 Harness 文档？请在备注中一并说明具体内容。"
>
> 选项：
> - **"功能文档 (feature)"** — 功能需求到代码位置的映射。请说明：功能解决什么问题？核心入口代码在哪？涉及哪些关键文件？
> - **"逻辑文档 (logic)"** — 核心逻辑/算法/流程。请说明：主流程分几步？关键边界条件？涉及哪些代码文件？
> - **"经验教训 (learned)"** — 踩坑记录。请说明：遇到了什么问题？根因是什么？怎么解决的？如何避免？
> - **"项目上下文 (project-context)"** — 设计目标/架构/核心流程。请说明：要补充/修改项目的哪个维度？具体内容是什么？
> - **"项目规范 (project-rules)"** — 门禁/编码/实现/技术/字段规范。请说明：具体禁止/要求什么？不合规会导致什么？适用范围？
> - **"项目配置 (project-config)"** — 更新 `.harness/project-config.yaml`（Apollo app_id/namespace、数据库连接信息、上下游仓库链接）。请说明：要改哪个维度、具体内容是什么？

根据用户回答推断文件名（kebab-case），规则：
- feature: `.harness/featuresAndLogics/features/{name}.md`
- logic: `.harness/featuresAndLogics/logics/{name}.md`
- learned: `.harness/learned/{name}.md`
- project-context: `.harness/project-context.md`（固定路径）
- project-rules: `.harness/project-rules/{name}.md`
- project-config: `.harness/project-config.yaml`（固定路径，不经过 .harness 索引链）

---

## Phase 2: 输出更新计划

```
📝📝📝📝[Harness Update Phase 2/4] 输出更新计划
```

**此为新增的关键步骤。在做出任何修改之前，先将完整的更新计划写入临时文件，让用户审查。**

### Step 2.1 — 检查当前状态

在生成计划前，检查目标文件和相关索引的当前状态：

1. 检查目标文件是否已存在 → 存在则 Read 了解当前内容（是新建还是合并更新）
2. 检查相关叶子索引的当前行数 → 了解索引更新范围

### Step 2.2 — 写入计划文件

将完整更新计划写入 `{KB root}/.harness/_tmp/update_plan_{taskName}_{YYYY/MM/DD:timeStamp}.md`（覆盖写入）。若 `.harness/_tmp/` 目录不存在，先 `mkdir -p`。

**计划文件必须包含以下内容：**

```markdown
# Harness Update Plan — {taskName}

**生成时间:** {YYYY-MM-DD HH:MM}
**更新类型:** {feature / logic / learned / project-context / project-rules / project-config}

## 变更概览

- **操作:** {新建 / 更新}
- **目标文件:** `.harness/{path}/{name}.{md|yaml}`（project-config 为 `.yaml`，其余为 `.md`）
- **内容范围:** {一句话描述要记录什么}

## 当前状态

{文件已存在时：简述当前内容、哪些部分保留、哪些部分新增/修改}
{文件不存在时：说明"目标文件不存在，将新建"}

## 索引影响

| 索引文件 | 操作 | 影响范围 |
|---------|------|---------|
| `.harness/{leaf}/index.md` | 重建 | 扫描 {N} 个文件，更新 1 行 |
| `.harness/index.md` | 更新 | 更新 {子表名} 子表 |

## 风险评估

{无风险 / 具体风险描述，如：是否影响其他文档的引用、是否为关键架构文档等}
```

### Step 2.3 — 输出计划摘要

在对话中输出计划摘要（控制在 15 行以内）：

```
📋 更新计划已生成（完整计划见 `{KB root}/.harness/_tmp/update_plan_{taskName}_{YYYY/MM/DD:timeStamp}.md`）:

  - 类型: {feature/logic/learned/project-context/project-rules/project-config}
  - 操作: {新建/更新} `.harness/{path}/{name}.{md|yaml}`
  - 内容摘要: {改动描述}
  - 索引: 重建 {leaf}/index.md + 更新 .harness/index.md（project-config 类型无索引更新，写「无」）
  - 风险: {无 / 具体风险}
```

✅ Phase 2 完成 → 进入 Phase 3

---

## Phase 3: 用户确认

```
📝📝📝📝[Harness Update Phase 3/4] 用户确认
```

<HARD-GATE>
必须调用 AskUserQuestion 请求用户确认。未收到用户选择前，不得对 .harness/ 做任何修改。
</HARD-GATE>

用 `AskUserQuestion`：

> "以上是本次 Harness 更新的完整计划（详见 `{KB root}/.harness/_tmp/update_plan_{taskName}_{YYYY/MM/DD:timeStamp}.md`）。请确认："
>
> 选项：
> - **"确认执行"** → 确认后执行写入和索引更新
> - **"修改计划"** → 听取修改意见，回到 Phase 1（调整类型/范围/文件名）
> - **"取消"** → 结束，不修改任何文件

---

## 执行更新

用户确认计划后，直接执行：

1. **填充并写入内容文件** — 根据更新类型，按 `harness-init` 中定义的对应模板格式填充内容（Phase 1 已收集全部所需信息）。已存在的文件 Read 后合并更新，而非覆盖
2. **更新索引链** — 遵循"重建而非追加"原则，自底向上：重建叶子索引 → 更新 `.harness/index.md` 总索引（详见下方"索引更新参考"）

快速路径（harness-code Phase 3 触发）直接从 harness-code 上下文提取内容，跳过 Phase 1 的信息收集。

**project-config 特殊处理** — 更新 `.harness/project-config.yaml` 时：Read 后合并更新（保留未修改的字段），**不做索引重建**（它是独立 yaml，不在 index.md 体系中）。

---

## Phase 4: 完成摘要

```
📝📝📝📝[Harness Update Phase 4/4] 完成
```

```
✅ Harness 知识库已更新

📝 更新详情:
  - .harness/{path}/{name}.{md|yaml}（{新增/更新}）
  - {leaf}/index.md（索引导入）        ← project-config 类型省略此行
  - .harness/index.md（总索引导入）    ← project-config 类型省略此行

📌 上下文生效范围:
  - project-context / project-rules / project-config → 下次 /harness 运行时强制加载（Phase 0）
  - features / logics / learned → 下次 /harness 运行时按需匹配加载
```

---

## 索引更新参考

### 并行化指导原则

1. **可以并行化的操作:**
   - 读取多个独立的内容文件 — 重建叶子索引时，所有 .md 内容文件互不依赖，可并行读取
   - 读取多个独立的叶子索引 — 更新根索引时，各叶子 index.md 互不依赖，可并行读取
   - 同时重建多个叶子索引 — 当一次更新涉及多个叶子索引时，可并行重建

2. **不可并行化的操作:**
   - 用户交互（AskUserQuestion）— 必须串行，一次一个问题
   - 有依赖关系的写入 — 叶子索引必须先于根索引写入；内容文件必须先于索引重建写入
   - 对同一文件的读后写 — 必须先 Read 再 Write，不可并行

3. **SubAgent 调度:**
   - 文件列表按每批 3-5 个文件分组
   - 为每批文件启动 1 个 subAgent，所有 subAgent 并行执行
   - 每个 subAgent 返回结构化结果（提取的字段数据）
   - 主 agent 收集所有结果后汇总组装
   - ⚠️ 如文件数 <= 3，直接由主 agent 串行 Read 即可，不必启动 subAgent
   - 单次索引重建的并行 subAgent 数不超过 5 个

#### 3.1 Workflow 固化方式（推荐）

上面「SubAgent 调度」是基线方式（临场 spawn，返回格式自由）。**优先用 Workflow 工具（ultracode 多 agent 编排）把这套范式固化为确定性编排**——把上面「SubAgent 通用指令模板」的 prompt 原样喂给 `agent()`、把各 index.md 的列定义原样作为 `{schema}`，subagent 返回即被强制结构化，主 agent 无需再解析自由文本。

**脚本骨架（关键结构）**：
```js
phase('rebuild-index')
// 文件列表仍按每批 3-5 个分组，batches <= 5
const batchesResult = (await parallel(batches.map(b => () =>
  agent(`<上方「SubAgent 通用指令模板」的 prompt，文件列表替换为 b.files>`,
    { schema: {
        rows: 'object[]'   // 每行字段 = 该叶子 index.md 的列定义（见下方各表）
      } })))).filter(Boolean)
// 主 agent 收集所有 batches 的 rows[] → 组装完整索引表 → 串行写入（对同一文件读后写不可并行）
```

**四条规则不变**（与上方 SubAgent 调度一致）：分批 3-5 / 上限 5 个 / 并行前输出清单 / 文件数 ≤ 3 不并行。

**门控兼容**：索引重建发生在 Phase 3 用户确认之后，Workflow 全程为读内容文件 + 写索引，不触碰任何 `<HARD-GATE>`；"对同一文件读后写不可并行"仍由主 agent 收口后串行写入保证。运行时不支持 Workflow 工具 → 完全退回上方「SubAgent 调度」基线方式，规则与模板一字不变。

4. **并行前输出清单:**
   ```
   🔀 索引重建并行化计划:
     - SubAgent 1: 读取 files 1-4, 共 4 个文件
     - SubAgent 2: 读取 files 5-8, 共 4 个文件
     - SubAgent 3: 读取 files 9-12, 共 4 个文件
     → 并行启动所有 subAgent
   ```

### SubAgent 通用指令模板

```
你的任务是读取以下文件列表，提取指定字段，返回结构化结果。

文件列表：
- {file_path_1}
- {file_path_2}
- ...

对每个文件提取以下信息：
- frontmatter: name, 摘要, tags
- 正文关键字段：[根据叶子索引列定义列出需要提取的字段]

返回格式：对每个文件输出一行，格式如下：
| 文件名 | name | 摘要 | tags | 字段1 | 字段2 | ... |

不要做任何其他事情，只读取和提取。
```

### 各 index.md 的列定义与数据来源

#### 叶子索引

**`featuresAndLogics/features/index.md`** — 6 列：

| 列名 | 数据来源 |
|------|---------|
| 名称 | frontmatter `name` |
| 文件 | `[{filename}.md]({filename}.md)` |
| 状态 | 正文 `**状态:**` 后的值 |
| 核心代码路径 | 正文 `## 核心代码路径` 节下列出的路径（取前 1-2 个，用逗号连接） |
| 迭代记录 | 正文 `## 迭代记录` 节下的表格行，每行格式化为 `日期 变更说明`，多行用 `; ` 连接，超过 80 字截断并加 `...`。无此节或表格为空时填 `-` |
| tags | frontmatter `tags` |

**`featuresAndLogics/logics/index.md`** — 6 列：

| 列名 | 数据来源 |
|------|---------|
| 名称 | frontmatter `name` |
| 文件 | `[{filename}.md]({filename}.md)` |
| 描述 | frontmatter `摘要` 或正文 `## 逻辑概述` 节首句（限 40 字） |
| 相关功能 | 正文 `## 相关功能` 节下列出的功能名称 |
| 迭代记录 | 正文 `## 迭代记录` 节下的表格行，每行格式化为 `日期 变更说明`，多行用 `; ` 连接，超过 80 字截断并加 `...`。无此节或表格为空时填 `-` |
| tags | frontmatter `tags` |

**`learned/index.md`** — 3 列：

| 列名 | 数据来源 |
|------|---------|
| 名称 | frontmatter `name` |
| 文件 | `[{filename}.md]({filename}.md)` |
| tags | frontmatter `tags` |

**`project-rules/index.md`** — 4 列：

| 列名 | 数据来源 |
|------|---------|
| 名称 | frontmatter `name` |
| 文件 | `[{filename}.md]({filename}.md)` |
| 类别 | 正文 `**类别:**` 后的值 |
| tags | frontmatter `tags` |

#### 总索引

**`.harness/index.md`** — 四个大类子表：

| 子表 | 列 | 数据来源 |
|------|-----|---------|
| Features & Logics | 类型 / 名称 / 文档 / 核心路径或描述 | 合并 features 和 logics。类型填 `feature` 或 `logic`。文档用相对路径 `[name.md](featuresAndLogics/features/name.md)` 或 `[name.md](featuresAndLogics/logics/name.md)` |
| Learned | 名称 / 文件 / tags | 从 `learned/index.md` 继承，文件列用相对路径 `[name.md](learned/name.md)` |
| Project Context | 名称 / 文件 / 覆盖范围 | 直接基于 `project-context.md` 的 frontmatter 和正文（去掉 tags） |
| Project Rules | 名称 / 文件 / 类别 | 从 `project-rules/index.md` 继承（去掉 tags），文件列用 `[name.md](project-rules/name.md)` |

### 文件前置元数据提取

若内容文件缺少 frontmatter（`name`、`摘要`、`tags` 任一缺失）：
- `name` → 用正文第一个 `# 标题` 的文字
- `摘要` → 用正文第一段的首句（限 40 字）
- `tags` → 留空
- 提取完成后提醒用户该文件缺少 frontmatter

---

## Rules

- **计划优先** — 必须先输出更新计划到 `{KB root}/.harness/_tmp/update_plan_{taskName}_{YYYY/MM/DD:timeStamp}.md`，Phase 3 用户确认后才可执行。禁止跳过计划阶段直接写入 .harness/ 内容
- **Phase 3 硬门控** — 必须 AskUserQuestion 确认，未收到用户选择前不得修改任何文件
- **No git operations** — 不做 branch、commit、merge、push
- **中文输出** — 所有用户可见信息用中文
- **文档内容用中文** — 所有 .harness/ 下的内容文件用中文编写
- **非 index 文件必须有 frontmatter** — `name`、`摘要`、`tags` 三个字段必填
- **文件名 kebab-case** — 全部使用 `{具体名称}.md`，不用时间或序号
- **索引必须同步更新** — 从叶子 index → 总 index，两级全部更新
- **合并更新** — 已存在的文件应 Read 后合并，而非覆盖
- **充分利用并发** — 优先用 Workflow 工具（ultracode）固化索引重建（见「索引更新参考 → 3.1 Workflow 固化方式」）：把通用指令模板的 prompt 喂给 `agent()`、列定义作 `{schema}`，用 `parallel` 分批 + `phase('rebuild-index')`。四条规则不变：分批 3-5 / 上限 5 个 / 并行前输出清单 / 文件数 ≤ 3 不并行。运行时不支持 Workflow 工具 → 退回「SubAgent 调度」基线方式。
- **并行前输出清单** — 并行操作前输出并行化计划（按上方"并行执行检查清单"格式）
- **harness文档及时更新** — 发现 harness文档落后于代码实现的，需要及时更新
- **快速路径条件判断** — 仅在 harness-code Phase 3 调用时走快速路径；用户直接调用 /harness-update 时走完整流程
- **project-config 脱敏** — `{KB root}/.harness/project-config.yaml` 被该仓库 git 跟踪，会随 clone 的 commit/MR 进入共享远端：更新中涉及数据库口令/密钥/连接串一律写占位符（不落真实凭据），并在完成摘要提醒用户提交前自行脱敏