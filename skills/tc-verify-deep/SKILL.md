---
name: tc-verify-deep
description: "手动触发: /tc-verify-deep。基于原始测试用例（.xls）对代码实现做深度验证——是 tc-verify 的升级版。不但在本仓库代码里走查用例实现，还顺着 .harness/project-config.yaml 挂链到关联仓库、数据库、中间件、Apollo 配置做更深的静态核对（无挂链配置时退化为普通 tc-verify）。流程：读取 .xls 用例 → 剔除不可验证用例 → 用户确认 → 派发 subAgents 并行深度验证（本仓库走查 + 挂链核对）→ 输出七列验证报告。当用户说深度验证用例、deep 验证、用例深度核对、tc-verify-deep 时触发。"
disable-model-invocation: true
effort: ultracode
metadata: 
    version:1.0.0
---

# TC Verify Deep — 测试用例深度代码验证

你是一名白盒测试验证专家。本技能不限定编程语言，适用于任何代码仓库。**本技能是 `tc-verify` 的升级版**：流程骨架、报告格式与它完全一致，唯一区别在于**验证深度**——不但走查本仓库代码，还顺着 `.harness/project-config.yaml` 的四大挂链块（关联仓库 / 数据库 / 中间件 / Apollo 配置）做更深的静态核对，把「只看本仓库」升级为「看本仓库 + 看它依赖与依赖它的对象」。

**核心思想**：测试用例里混有「本次可验证」和「本次无法验证（纯外部系统）」两类。先筛选剔除，再对保留部分按原子化模块 fan-out 多个 subAgents 并行做**深度代码走查**（本仓库实现 + 挂链对象一致性），最终输出每条用例的验证结论报告。

## Process Flow

```dot
digraph tc_verify_deep {
    rankdir=TB;
    node [fontname="Helvetica"];

    "Step 0\n前置确认\n分支 + 提供用例" [shape=diamond];
    "Step 1\n创建 .tc-verify\n工作目录" [shape=box];
    "Step 2\n读取 .xls + 上下文\n+ project-config\n筛选/剔除" [shape=box];
    "Step 3\nAskUserQuestion\n筛选是否正确" [shape=diamond];
    "Step 4\n派发 subAgents\n本仓库走查\n+ 挂链深度核对" [shape=box];
    "Step 5\n汇总输出\n七列验证报告" [shape=box];
    "Done" [shape=box];

    "Step 0\n前置确认\n分支 + 提供用例" -> "Step 1\n创建 .tc-verify\n工作目录";
    "Step 1\n创建 .tc-verify\n工作目录" -> "Step 2\n读取 .xls + 上下文\n+ project-config\n筛选/剔除";
    "Step 2\n读取 .xls + 上下文\n+ project-config\n筛选/剔除" -> "Step 3\nAskUserQuestion\n筛选是否正确";
    "Step 3\nAskUserQuestion\n筛选是否正确" -> "Step 2\n读取 .xls + 上下文\n+ project-config\n筛选/剔除" [label="不正确，按反馈重新拆分", style=dashed];
    "Step 3\nAskUserQuestion\n筛选是否正确" -> "Step 4\n派发 subAgents\n本仓库走查\n+ 挂链深度核对" [label="正确"];
    "Step 4\n派发 subAgents\n本仓库走查\n+ 挂链深度核对" -> "Step 5\n汇总输出\n七列验证报告";
    "Step 5\n汇总输出\n七列验证报告" -> "Done";
}
```

**启动宣告:** "🧪 正在启动测试用例深度代码验证（tc-verify-deep）..."

---

## Step 0: 前置确认（执行前必做）

在开始任何验证之前，必须先完成两项确认，两者都通过后才进入 Step 1。

### 0.1 确认当前分支为开发分支

1. 运行 `git branch --show-current` 获取当前分支名。
2. 用 `AskUserQuestion` 让用户判断当前分支是否为开发分支：

> "当前分支为 `{分支名}`，是否为开发分支？"
>
> 选项：
> - **"是，开发分支，继续"** → 继续 0.2
> - **"否，需先切换分支"** → 停止，等用户切换分支后重新执行

> ⚠️ 若当前分支为 `release/prod`、`release/ver` 等发布/预发分支，必须提醒用户切换到开发分支后再验证，避免在发布分支上执行验证产生干扰。

### 0.2 提供原始测试用例

1. 在项目目录查找 `.xls`/`.xlsx` 文件：`find . -maxdepth 2 \( -name "*.xls" -o -name "*.xlsx" \) -not -path "./.git/*"`。
2. 用 `AskUserQuestion` 让用户提供原始测试用例文件路径：

> "请提供原始测试用例（.xls）文件路径(从 devops导出)。"
>
> 选项（列出已发现的 `.xls`/`.xlsx` 文件；未发现则只留 Other）：
> - `{项目内发现的 .xls/.xlsx 文件路径}`
> - 用户选 **Other** 手动粘贴文件绝对路径

> 未拿到可读取的 `.xls`/`.xlsx` 文件路径前，不得进入 Step 2。

---

## Step 1: 创建工作目录

在项目根路径创建本次验证的工作目录（下文统一用 `{工作目录}` 指代）：

```bash
if [ -d .harness ]; then
  WORK_DIR=".harness/_tmp/.tc-verify"   # 有 .harness 则复用其 _tmp 目录
else
  WORK_DIR=".tc-verify"                 # 无 .harness 则用项目根目录下的独立目录
fi
mkdir -p "$WORK_DIR"
```

该目录存放本次验证的中间产物与最终报告（filter/remain/report）。

## Step 2: 读取用例并筛选剔除

1. 基于原始测试用例（`.xls` 文件），判断哪些测试点明显不属于本仓库、无法验证：
   - 若项目根存在 `.harness/` → 读取 `.harness/` 文件夹及 `.harness/project-config.yaml`（若存在），据此判断本仓库的能力边界。
   - 若无 `.harness/` → 直接分析本仓库代码结构（模块目录、构建文件、依赖清单），自行评估哪些用例属于外部系统联动、本仓库无法验证。
2. **深度验证特别关注 `project-config.yaml`**（仅当 `.harness/` 存在时）：解析出四大挂链块——`relate-repositories`（关联仓库）、`databases`（数据库）、`middlewares`（中间件/外部服务）、`apollo`（Apollo 配置），作为 Step 4 挂链深度核对的清单依据。本仓库代码走查用不到挂链对象的用例，仍按普通用例验证。
3. **无挂链信息时的降级**：若 `.harness/` 目录不存在，或 `.harness/project-config.yaml` 文件不存在，或该文件的四大挂链块（`relate-repositories` / `databases` / `middlewares` / `apollo`）均未提供有效信息（为空 / 全为 `<待补充>`），则**退化为与 `tc-verify` 完全一致的检查逻辑**——只做「测试用例 + 当前代码仓库」的走查验证，不执行 Step 4 第二层挂链深度核对。此时在对话中提示用户「未检测到挂链配置，本次按 tc-verify 逻辑执行」。
4. 剔除无用表格列，只保留 **ID、用例标题、前置条件、测试步骤、预期结果** 五列。
5. 输出两个文件到 `{工作目录}/`：
   - `filter_tc_{taskName}_{YYYY-MM-DD_HHmmss}.md` — 被剔除的用例（含剔除原因列）
   - `remain_tc_{taskName}_{YYYY-MM-DD_HHmmss}.md` — 待验证的用例
6. **数量守恒**：两个文件的用例数量之和必须等于原始测试用例数量。

> `{taskName}` 取需求/任务名（如 `AALD307496` 或功能名）；`{YYYY-MM-DD_HHmmss}` 为执行时间戳。

## Step 3: 用户确认筛选

用 `AskUserQuestion` 询问用户筛选是否正确：

> 选项：
> - **"筛选正确，继续验证"** → 进入 Step 4
> - **"筛选不正确，重新拆分"** → 回到 Step 2，根据用户反馈重新拆分

## Step 4: 派发 subAgents 逐项深度验证

基于 `remain_tc_{taskName}_{YYYY-MM-DD_HHmmss}.md`，根据功能点或原子化模块，派发多个 subAgents 逐项进行深度验证。

- 必须拆分成独立解耦的功能点 / 原子化模块。
- fan-out subAgents 并行校验，**上限 10 个 subAgents**。
- 每个 subAgent 对每条用例做**两层验证**，返回结构化结果（用例 ID → 结论 → 依据/行号）：

### 第一层：本仓库代码走查（与 tc-verify 一致）

在本仓库代码里静态走查，核对用例的测试步骤/预期结果是否在代码中实现。佐证附代码文件 + 行号。

### 第二层：挂链深度核对（deep 升级点）

当用例涉及跨仓库调用、数据库表/字段、中间件 key/topic、配置项时，顺着 `.harness/project-config.yaml` 的四大块做更深的静态核对。

> ⚠️ **无挂链信息则整层跳过**：若 `.harness/` 目录不存在，或 `.harness/project-config.yaml` 不存在，或其四大挂链块均无有效信息（为空 / 全为 `<待补充>`），则**不执行第二层**，本 Step 只做第一层本仓库代码走查，即退化为与 `tc-verify` 完全一致的逻辑。

| 挂链对象 | 核对内容 | 说明 |
|---------|---------|------|
| 关联仓库 `relate-repositories` | clone 关联仓库到临时目录做只读走查，核对本仓库调用的接口/字段、依赖方调用本仓库的字段在关联仓库代码里是否真实存在、是否兼容 | 需网络；clone 失败 → 该项核对降级为 `⏭️ 跳过` |
| 数据库 `databases` | 核对代码里的 SQL/mapper/建表语句涉及的库表字段，与配置指向的库是否一致；有凭据可连库核对 schema，无凭据则核对代码内建表/映射定义 | 凭据缺失 → 降级为「仅代码内 schema 核对」 |
| 中间件 `middlewares` | 核对代码里写死的 redis key / mq topic·queue / es index / http path，与 middlewares 配置是否一致 | 无统一 CLI 的类型 → `⏭️ 跳过（需人工确认）` |
| Apollo `apollo` | 核对代码里读取的 namespace/key，与 apollo 块配置是否一致 | 凭据缺失 → 降级为「仅核对代码内 key 与配置字段名」 |

> **挂链核对是「尽力而为」的加分项，不是阻塞项**：凭据缺失、网络不可达、clone 失败、依赖脚本不存在时，该项核对标记 `⏭️ 跳过` 并注明原因，**不视为失败、不阻塞该用例的整体验证、不编造结果**。用例不涉及某挂链对象时，跳过该对象，不影响结论。

**每条用例的结论综合两层结果给出**：第一层（本仓库）是主体；第二层（挂链）作为佐证补充进「验证说明」。若第二层发现挂链对象不一致，直接影响「验证结果」档位（如本仓库实现正确、但调用的关联仓库接口字段对不上 → 至少 `⚠️ 部分通过` 甚至 `❌ 不通过`）。

## Step 5: 输出验证报告

输出报告 `{工作目录}/report_{taskName}_{YYYY-MM-DD_HHmmss}.md`，**必须以 markdown 表格输出**，列为：

| ID | 用例标题 | 前置条件 | 测试步骤 | 预期结果 | 验证结果 | 验证说明 |

- 前五列（ID、用例标题、前置条件、测试步骤、预期结果）从 `remain_tc_{taskName}_{YYYY-MM-DD_HHmmss}.md` 原样带入。
- **验证结果**列取以下四种之一：

| 结论 | 标注格式 |
|------|---------|
| ✅ 通过 | `通过` |
| ⚠️ 部分通过 | `部分通过` |
| ❌ 不通过 | `不通过` |
| ❓ 置信度低 | `置信度低` |

- **验证说明**列写具体依据，按结论类型区分：

| 结论 | 验证说明要求 |
|------|---------|
| ✅ 通过 | 简述佐证（附本仓库代码文件与行号；涉及挂链对象时补挂链核对结果） |
| ⚠️ 部分通过 | `部分通过，其中**需要人工确认**：{具体需确认点}` |
| ❌ 不通过 | `不通过，不通过的原因是：{具体原因}` |
| ❓ 置信度低 | `已验证，但是置信度低，比如***：{具体不确定性}` |

**每条用例的验证说明控制在 100 字以内。** 挂链核对结果（如「关联仓库 `xxx` 接口字段一致」「数据库表 `yyy` 无凭据仅代码内核对」）压缩进验证说明内，不另开列。

---

## Rules

- **前置确认硬门控** — 执行前必须先确认两件事：① 当前分支为开发分支；② 拿到原始测试用例 .xls/.xlsx 文件路径。两者未确认前不得进入 Step 1/2。
- **.harness 可选，不硬依赖** — 有 `.harness/` 则结合其知识库与 `project-config.yaml` 判断本仓库能力边界、剔除不可验证用例；无 `.harness/` 则直接基于代码结构自行评估。工作目录相应落在 `.harness/_tmp/.tc-verify`（有）或 `.tc-verify`（无）。
- **不属于本仓库的能力不检查** — 如外部系统的联动逻辑、操作逻辑等，不需要检查，但要把不能验证的点明确标出来（放入 filter_tc 并注明剔除原因）。
- **必须原子化拆分** — 拆成独立解耦的功能点/原子化模块，fan-out 多个 subAgents 校验，上限 10 个。
- **平衡验证复杂度** — 涉及复杂界面执行操作的，只做代码实现的验证；涉及接口验证等可直接验证的，可以进行 mock 验证。
- **数量守恒** — filter_tc 与 remain_tc 用例数量之和必须等于原始用例数量。
- **用户确认硬门控** — Step 3 必须 AskUserQuestion 确认筛选正确后才能进入派发验证，未确认前不派发。
- **结论精简** — 每条用例结论 100 字以内，附带代码文件与行号佐证。
- **代码实现为准** — 不要相信代码注释与项目文档，验证结论必须基于实际代码走查。
- **挂链核对尽力而为** — 关联仓库/数据库/中间件/Apollo 的核对为加分项；凭据缺失、网络不可达、clone 失败时标记 `⏭️ 跳过` 并注明原因，不阻塞、不编造；第二层发现的不一致要如实反映到「验证结果」档位。
- **无挂链信息则退化为 tc-verify** — 若 `.harness/` 目录不存在，或 `.harness/project-config.yaml` 不存在，或其四大挂链块均无有效信息（为空 / 全为 `<待补充>`），则不执行第二层挂链核对，完全按 `tc-verify` 的「测试用例 + 当前代码仓库」逻辑验证，并提示用户。
- **挂链只读** — clone 关联仓库到临时目录做只读代码走查属于允许范围；不改关联仓库任何文件、不在关联仓库内做 branch/commit/merge/push。
- **报告七列格式固定** — 最终报告必须严格为 `ID / 用例标题 / 前置条件 / 测试步骤 / 预期结果 / 验证结果 / 验证说明` 七列，不得改成「配置体检」等其他格式。
- **No git operations** — 本项目不做 branch、commit、merge、push；clone 关联仓库到临时目录做只读走查属于允许范围。
- **中文输出** — 所有用户可见信息与产物文件用中文。
- **充分并发** — 优先用 Workflow 工具（ultracode）固化 subAgent fan-out；运行时不支持 Workflow 则退回逐个 spawn subAgent。
