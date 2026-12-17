# Scenario Detection — 场景判定规则

判定三场景的两条轴：**需求文档数量** × **单个需求是否跨仓库**。

| 文档数 | 单需求跨仓库 | 场景 | 产物 |
|--------|-------------|------|------|
| 1 | 否 | NORMAL | 零 git 变更，只确认后引导 `/harness-plan` |
| 1 | 是 | FULL_STACK | 一个任务目录 `.harness/prepared-codebase/{slug}/`，clone 当前仓库 + 关联仓库并切 feature 分支 |
| ≥2 | 逐需求判定 | PARALLEL | 每个需求一个任务目录，clone 该需求所需的仓库集合（可含关联仓库）并切 feature 分支 |

**关键机制**：任务目录让 PARALLEL 与 FULL_STACK 共用同一套 clone + 切分支流程。并行场景里每个需求独立做一次 Step 2 的关联仓库匹配，得到自己的仓库集合——某个并行任务本身是全栈时，它的任务目录直接 clone 多个仓库。

**当前仓库零改动的情况**（单需求只改关联仓库，条件 B）：当前仓库**仍 clone 进任务目录**（作为只读上下文，供开发时查阅接口契约等），但留在 `prod_branch`、**不建 feature 分支**（任务文件里 `changes_expected: false`）。用户在 Phase 2 确认方案时可以把它从 clone 集合里去掉。

---

## Step 1: 统计需求文档数

**一个需求文档 = 一个需求**。用户给的文档路径数量即需求数。

- 单个文档里描述了多个需求 → 仍算 1 个需求（同分支开发）。若用户指出应按多需求处理，用 `AskUserQuestion` 确认拆分后的文档路径。
- 文档数 ≥2 → **PARALLEL**：对**每份文档**各跑一次 Step 2，得到该需求的仓库集合（当前仓库 + 它命中的关联仓库）。
- 文档数 ==1 → 跑 Step 2 判定 NORMAL 还是 FULL_STACK。

## Step 2: 判定单个需求的仓库集合

判 FULL_STACK 的条件（满足 A 或 B）：

**A — 前后端分处不同仓库（典型全栈）**，以下三条同时满足：
1. 需求要求**前端**改动
2. 需求要求**后端**改动
3. 前后端**不在同一个仓库**（即其中一侧属于 `relate-repositories.repos[]` 中的仓库）

**B — 改动落在关联仓库**（当前仓库零改动）：
需求要求的改动**只**涉及 `relate-repositories.repos[]` 命中的仓库，当前仓库不需要改。此时仍判 FULL_STACK —— 否则不会 clone 关联仓库，用户拿不到目标代码。当前仓库克隆后留在 `prod_branch` 作只读上下文（见顶部说明）。

### 关键词表

**前端信号**（命中任一即为要求前端改动）：

| 类别 | 关键词 |
|------|--------|
| 页面/组件 | 页面、组件、弹窗、弹层、表单、列表页、详情页、tab、菜单、按钮 |
| 交互 | 点击、输入、展示、渲染、跳转、hover、loading、toast、提示文案 |
| 前端技术 | vue、react、jsx、tsx、css、scss、less、webpack、vite、npm、pnpm、element-ui、ant-design、若依、微前端、qiankun |
| 前端产物 | 前端、H5、小程序、PC 端、移动端、浏览器 |

**后端信号**（命中任一即为要求后端改动）：

| 类别 | 关键词 |
|------|--------|
| 接口 | 接口、API、路由、controller、service、mapper、dao、feign、dubbo、rpc |
| 数据 | 表、字段、SQL、数据库、索引、事务、DDL、migration、实体、entity、DTO、VO |
| 后端技术 | java、spring、springboot、mybatis、maven、gradle、jvm |
| 后端产物 | 后端、服务端、微服务、定时任务、job、MQ、消息队列 |

### 关联仓库命中

用 `relate-repositories.repos[]` 的 `name` 和 `descript` 在需求正文里做字符串匹配，产出**候选关联仓库列表**。

例：`descript: "CRM 前端仓库，调用本仓库的 /api/customer 接口"`，需求里出现 "CRM 前端页面" → 命中该仓库。

---

## 判定铁律

**绝不凭"需求里有接口字段"就判跨仓库。** 常见误判：

| 情形 | 错误判定 | 正确判定 | 原因 |
|------|---------|---------|------|
| 需求说"新增一个接口字段" | FULL_STACK | NORMAL | 只改后端（当前仓库），前端未提、无关联仓库命中 |
| 需求说"前端展示这个字段" | FULL_STACK | 看情况 | 若当前仓库是后端且无前端仓库命中 → 可能是关联仓库，需确认 |
| 需求说"页面改个文案" | FULL_STACK | NORMAL 或 FULL_STACK（条件 B） | 当前仓库是前端 → NORMAL；当前仓库是后端而前端在 `repos[]` → FULL_STACK 条件 B |
| 需求提到"接口"但只要求后端改 | FULL_STACK | NORMAL | 条件 A 未满足且无关联仓库命中 |

判 FULL_STACK 走条件 A（前后端分处不同仓库）**或**条件 B（改动只落在关联仓库）。两者都要求**至少有一个关联仓库能被 `repos[]` 命中**——命中不了就不是本技能能准备的范围。

---

## 判定不确定时

用 `AskUserQuestion`，把判定理由摊开让用户拍板：

> "本需求看起来涉及以下改动，请确认范围："
>
> - **"仅当前仓库（{name}）（推荐）"** → 判 NORMAL
> - **"当前仓库 + {relate-name-1}"** → 判 FULL_STACK，关联仓库 = {relate-name-1}
> - **"当前仓库 + 全部关联仓库"** → 判 FULL_STACK，关联仓库 = 全部
> - Other → 用户手动指定仓库清单

若候选关联仓库超过 2 个，超过单题 4 选项上限，用「当前仓库 + 全部关联仓库」+ Other 兜底。

PARALLEL 场景下逐需求问开销大：只对有关联仓库命中的需求发问；零命中的需求直接按单仓库处理（只 clone 当前仓库）。
