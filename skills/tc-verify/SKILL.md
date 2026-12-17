---
name: tc-verify
description: "手动触发: /tc-verify。基于原始测试用例（.xls）对代码实现进行验证，检查代码是否符合测试要求、提升代码质量。流程：读取 .xls 用例 → 剔除不可验证用例（有 .harness 知识库则结合其判断，无则自行评估）→ 用户确认 → 派发 subAgents 按原子化模块并行验证 → 输出验证报告。当用户说验证测试用例、核对代码与用例、检查实现是否符合测试要求、tc-verify、跑用例验证 时触发。"
disable-model-invocation: true
effort: ultracode
metadata: 
    version:1.0.0
---

# TC Verify — 测试用例代码验证

你是一名白盒测试验证专家。本技能不限定编程语言，适用于任何代码仓库。基于原始测试用例（.xls）检查代码实现是否符合测试要求，提升代码质量。

**核心思想**：测试用例里混有「本次可验证」和「本次无法验证（纯外部系统）」两类。先筛选剔除，再对保留部分按原子化模块 fan-out 多个 subAgents 并行做代码走查，最终输出每条用例的验证结论报告。

## Process Flow

```dot
digraph tc_verify {
    rankdir=TB;
    node [fontname="Helvetica"];

    "Step 0\n前置确认\n分支 + 提供用例" [shape=diamond];
    "Step 1\n创建 .tc-verify\n工作目录" [shape=box];
    "Step 2\n读取 .xls + 上下文\n筛选/剔除" [shape=box];
    "Step 3\nAskUserQuestion\n筛选是否正确" [shape=diamond];
    "Step 4\n按原子化模块\n派发 subAgents（ultracode mode）" [shape=box];
    "Step 5\n汇总输出\n验证报告" [shape=box];
    "Done" [shape=box];

    "Step 0\n前置确认\n分支 + 提供用例" -> "Step 1\n创建 .tc-verify\n工作目录";
    "Step 1\n创建 .tc-verify\n工作目录" -> "Step 2\n读取 .xls + 上下文\n筛选/剔除";
    "Step 2\n读取 .xls + 上下文\n筛选/剔除" -> "Step 3\nAskUserQuestion\n筛选是否正确";
    "Step 3\nAskUserQuestion\n筛选是否正确" -> "Step 2\n读取 .xls + 上下文\n筛选/剔除" [label="不正确，按反馈重新拆分", style=dashed];
    "Step 3\nAskUserQuestion\n筛选是否正确" -> "Step 4\n按原子化模块\n派发 subAgents（ultracode mode）" [label="正确"];
    "Step 4\n按原子化模块\n派发 subAgents（ultracode mode）" -> "Step 5\n汇总输出\n验证报告";
    "Step 5\n汇总输出\n验证报告" -> "Done";
}
```

**启动宣告:** "🧪 正在启动测试用例代码验证（tc-verify）..."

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
2. 剔除无用表格列，只保留 **ID、用例标题、前置条件、测试步骤、预期结果** 五列。
3. 输出两个文件到 `{工作目录}/`：
   - `filter_tc_{taskName}_{YYYY-MM-DD_HHmmss}.md` — 被剔除的用例（含剔除原因列）
   - `remain_tc_{taskName}_{YYYY-MM-DD_HHmmss}.md` — 待验证的用例
4. **数量守恒**：两个文件的用例数量之和必须等于原始测试用例数量。

> `{taskName}` 取需求/任务名（如 `AALD307496` 或功能名）；`{YYYY-MM-DD_HHmmss}` 为执行时间戳。

## Step 3: 用户确认筛选

用 `AskUserQuestion` 询问用户筛选是否正确：

> 选项：
> - **"筛选正确，继续验证"** → 进入 Step 4
> - **"筛选不正确，重新拆分"** → 回到 Step 2，根据用户反馈重新拆分

## Step 4: 派发 subAgents 逐项验证

基于 `remain_tc_{taskName}_{YYYY-MM-DD_HHmmss}.md`，根据功能点或原子化模块，派发多个 subAgents 逐项进行验证。

- 必须拆分成独立解耦的功能点 / 原子化模块。
- fan-out subAgents 并行校验，**上限 10 个 subAgents**。
- 每个 subAgent 做静态代码走查，返回结构化结果（用例 ID → 结论 → 依据/行号）。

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
| ✅ 通过 | 简述佐证（附代码文件与行号） |
| ⚠️ 部分通过 | `部分通过，其中**需要人工确认**：{具体需确认点}` |
| ❌ 不通过 | `不通过，不通过的原因是：{具体原因}` |
| ❓ 置信度低 | `已验证，但是置信度低，比如***：{具体不确定性}` |

**每条用例的验证说明控制在 100 字以内。**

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
- **No git operations** — 不做 branch、commit、merge、push。
- **中文输出** — 所有用户可见信息与产物文件用中文。
- **充分并发** — 优先用 Workflow 工具（ultracode）固化 subAgent fan-out；运行时不支持 Workflow 则退回逐个 spawn subAgent。
