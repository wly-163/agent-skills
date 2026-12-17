# Git Ops — 命令序列、前置检查与失败降级

---

## 注意事项

物理隔离：每个需求一个自包含任务目录，里面是它所触仓库的完整 clone；用户原仓库零改动（不切分支、不 checkout）。

- clone 自 `origin/{prod_branch}` —— **本地未提交/未推送的改动不会带进任务目录**，Phase 0 摘要与 Phase 2 方案里必须显式提醒。
- 磁盘与 clone 时间随任务数线性增长 —— 大仓库克隆数分钟很正常，别设小 timeout 误杀。
- 任务目录是**普通目录**（不 `git init`）；知识库 **per-repo**——各 clone 自带自己的 `.harness/`（该仓库提交过才有），不复制、不合并（见「知识库来源」）。

---

## 通用前置检查（Phase 0，全部只读）

```bash
git rev-parse --is-inside-work-tree          # 不在 git 仓库 → 停止
git rev-parse --show-toplevel                # 当前仓库根
git branch --show-current                    # 当前分支
git status --porcelain                       # 工作区是否干净（仅提醒用，不阻塞——clone 不碰它）
git log --oneline @{upstream}..HEAD 2>/dev/null | head   # 未推送提交（仅提醒用；无 upstream 会报错，忽略）
# 远端 URL，剥 userinfo（保留 scheme）——既是 clone 当前仓库的源，也用于推导仓库 name
# ⚠️ 必须用 sed 锚定 ^ 的写法。${url#*://*@} 会把 https:// 一起剥掉，剩下的不能当 clone 源；
#    不锚定时 `user:pa@ss@host` 这类多 @ 的 URL 会残留半截凭据。
git remote get-url origin | sed -E 's#^(https?://)[^/]*@#\1#'   # 无 origin 时 exit 2：name 推导与 clone 源均不可用，直接问用户
ls "{任务目录根}/" 2>/dev/null                # 已有任务目录登记（用归一化后的实际根）
git ls-files .harness | head -1              # 为空 ⇒ .harness/ 未被 git 跟踪（clone 里将永远没有知识库，摘要展示用）
git status --porcelain .harness              # 非空 ⇒ 知识库有未提交改动（clone 只带 origin 版本——警告，不阻塞）
git log --oneline @{upstream}..HEAD -- .harness 2>/dev/null | head -1   # 非空 ⇒ 知识库有未推送提交（同上，仅警告）
# 任务目录根在仓库内且未被忽略 → 缺则自愈；根在仓库外则跳过。
# ⚠️ 条目是相对 .harness/ 的（.gitignore 所在目录），不是相对仓库根：缺省根 → `prepared-codebase/`；
#    根为 .harness/clones → `clones/`。写成 `.harness/clones/` 会匹配不上、自愈静默失效。
# ⚠️ 幂等：匹配时要容忍尾斜杠/前导空白的等价写法，否则每次运行都重复追加。
grep -qE '^[[:space:]]*{条目}/?[[:space:]]*$' .harness/.gitignore 2>/dev/null

# 远端分支存在性 —— 只读，先于 clone。必须三段判定，三种结果互不可混：
#   exit≠0              → 命令本身失败（网络/鉴权/远端不存在）→ 走失败矩阵，别当成“分支不存在”
#   exit=0 且 stdout 非空 → 确实存在
#   exit=0 且 stdout 为空 → 确实不存在
# ⚠️ 只看 $? 是错的（分支不存在时 exit 仍为 0）；只把 stdout/stderr 混着看也是错的
#    （网络故障的 stderr 会被误读成“有输出=存在”）。
check_remote_branch() {   # $1=repo路径(可为空) $2=分支名
  local out rc
  out=$(git ${1:+-C "$1"} ls-remote --heads origin "$2" 2>/dev/null); rc=$?
  [ $rc -ne 0 ] && { echo "FAIL"; return; }
  [ -n "$out" ] && echo "EXISTS" || echo "ABSENT"
}
```

### 路径常量

| 项 | 取值 |
|---|---|
| 任务目录根 | `default_repos_root` 归一化后的值（规则见 SKILL.md 0.2），缺省 `.harness/prepared-codebase` |
| 任务目录 | `{任务目录根}/{slug}` |
| 仓库 clone | `{任务目录}/{name}`（当前仓库与关联仓库同为子目录） |
| 任务需求文件 | `{任务目录}/prepared-task/{YYYY-MM-DD}_{taskName}.yaml`（NORMAL 场景在当前仓库 `.harness/prepared-task/`） |

> 下文命令示例均按缺省根 `.harness/prepared-codebase` 书写。配置了其它根时，**不只是替换路径**：gitignore 自愈的条目名、目录检查都在引用这个根名，一并替换。

---

## 场景 A：NORMAL

零 git 变更。只做 Phase 0 只读检查 + 输出摘要 + 引导 `/harness-plan`。

---

## 场景 B/C：任务目录流程（PARALLEL 与 FULL_STACK 共用）

PARALLEL = N 个任务目录（每需求一个）；FULL_STACK = 1 个任务目录（多仓库）。每个任务目录独立执行以下流程，互不影响——单个任务失败不阻塞其他任务。

> 逐仓库按冲突表 1→6 顺序判定，命中即返回。「已在目标分支（复用）」与「分支已存在」会同时成立——不规定顺序就会对刚复用的仓库再问一次「换名」。

```bash
# 0) 建目录
mkdir -p ".harness/prepared-codebase/{slug}"

# 1) 逐仓库 clone 或更新（{path} = .harness/prepared-codebase/{slug}/{name}）
#    判定顺序：已在目标分支且干净 → 半成品/损坏 → 不存在(clone) → 已存在(校验+更新) → 脏检查

# --- (1a) 已存在且已处于目标 feature 分支、工作区干净 → 直接复用，本仓库到此为止（不再走 1c/1d/2）---
# git -C "{path}" branch --show-current   # == 目标分支（空输出=分离头指针，不算命中）→ 标记「已存在（复用）」

# --- (1b) 半成品判定：clone 被 kill 时 .git/HEAD 往往已存在，只是没有 refs ---
# ⚠️ 不能用 test -f .git/HEAD 判空壳（实测会漏判）。用能否解析 HEAD + 有无 refs：
#   git -C "{path}" rev-parse --verify HEAD   # 失败 ⇒ 不可用
#   git -C "{path}" show-ref                  # 空 ⇒ 无任何 refs
# 两者同时成立 ⇒ 确认为半成品，删除重建；只要 HEAD 能解析或有 refs 就**不得删除**，交给用户决定。

# --- (1c) 不存在 → clone（-b 直接落到 prod_branch）---
# 默认裸 URL，不注入用户名（详见「clone 鉴权」）
GIT_TERMINAL_PROMPT=0 git clone -b "{repo_prod_branch}" "{bare_git_url}" "{path}"

# --- (1d) 已存在（可用 repo）→ 校验 origin + 更新 ---
# ⚠️ remote get-url 的输出可能含凭据。比对与展示一律用剥掉 userinfo 的形式（保留 scheme）：
git -C "{path}" remote get-url origin | sed -E 's#^(https?://)[^/]*@#\1#'   # 与期望 URL 不一致 → 警告并要求确认
git -C "{path}" status --porcelain             # 脏 → HARD-GATE（见冲突表）
# ⚠️ 仅当用户未选「全不切」时才执行下面两行：选了「全不切」= 任何分支都不动
git -C "{path}" checkout "{repo_prod_branch}"
git -C "{path}" pull --ff-only origin "{repo_prod_branch}"

# 2) 逐仓库建 feature 分支（只对用户确认"切"的仓库执行）
git -C "{path}" show-ref --verify --quiet "refs/heads/{branch}"   # 本地已存在 → HARD-GATE
# ⚠️ 必须带 -C "{path}"。漏掉会打在**用户仓库**的 origin 上，远端已有同名分支时会被误判成
#    “不存在”，静默跳过 HARD-GATE，在 clone 里建出与远端分叉的同名分支（实测 exit 1 vs 0 分歧）
case "$(check_remote_branch "{path}" "{branch}")" in              # 见「通用前置检查」的三段判定
  EXISTS) HARD_GATE_远端分支已存在 ;;
  FAIL)   走失败矩阵（网络/鉴权），不要当作“分支不存在” ;;
  ABSENT) git -C "{path}" checkout -b "{feature_branch_name_prefix}/{slug}" ;;
esac
# changes_expected=false 的仓库（条件 B 的当前仓库）：停留在 prod_branch，跳过本步

# 3) 知识库不复制——各 clone 自带自己的 .harness/（per-repo，见「知识库来源」）
# 4) 主仓库 .harness/.gitignore 自愈（根在仓库内且未被忽略时；Phase 2 步骤 4 用户可拒绝）
# 5) 写任务文件 {任务目录}/prepared-task/{YYYY-MM-DD}_{taskName}.yaml —— Phase 4.1 执行
```

### 规则

- 当前仓库的 clone 源 = 剥掉 userinfo 的 `origin` URL；关联仓库用其配置 `git_url`。**绝不能对当前仓库的工作目录本身 clone 或 checkout**——它的 clone 落在任务目录里。
- 关联仓库的 `prod_branch` 取该 repo 条目**自己的值**，缺失才回退 `current-repositorie.prod_branch`。
- `feature_branch_name_prefix` 统一取 `current-repositorie`，**同一任务内所有仓库用同一个分支名**（支撑"统一计划、跨仓库编码"）。
- 已存在的 clone 用 `pull --ff-only` 而非 `pull`，避免产生意外 merge commit。
- 主工作区脏**不影响**本流程（clone 不触碰当前工作树）——这是物理隔离相对原地切分支的显著优势，可写进给用户的说明里。

### 前置校验与冲突处理（逐仓库）

**按此顺序逐条判定，命中即停止**（顺序是规则的一部分，不是排版）：

| # | 情况 | 判定方式 | 处理 |
|---|------|---------|------|
| 1 | 已处于目标 feature 分支且工作区干净 | `branch --show-current`（空=分离头指针，不算命中）+ `status --porcelain` | **直接复用**，本仓库到此为止——**不再走冲突表第 4/5 行的处置**，避免对刚复用的仓库再问一次「换名」 |
| 2 | 目录存在但 repo 不可用（半成品/损坏） | `rev-parse --verify HEAD` 失败 **且** `show-ref` 为空 | 确认为半成品才删除重建；**只要 HEAD 可解析或有 refs 就不得删除**，交用户决定 |
| 3 | 目录存在但根本不是 git 仓库（普通目录） | `test -d` 且无 `.git`（`-e .git` 同时覆盖 gitfile 形式） | `AskUserQuestion`：换目录名 / 删除重建 / 取消。删除前**必须写明会永久删除该目录下未提交与未跟踪的文件**（与第 4 条同等义务） |
| 4 | 已存在可用 repo，origin URL 不匹配 | 剥 userinfo 后比对 | 警告并 `AskUserQuestion`：换目录名 / 删除重建（**写明永久删除后果**）/ 取消 |
| 5 | feature 分支已存在（clone 内本地或远端） | `show-ref` / `check_remote_branch` | `AskUserQuestion`：检出已有分支（`git checkout "{branch}"`，不传 `-b`）/ 换名 / 取消。**严禁 `-B`** |
| 6 | 已存在 clone 的工作区脏 | `git -C status --porcelain` | HARD-GATE：用户自行处理 / 跳过该仓库 / 取消。**禁止自动 stash** |

> 第 2 条是最容易误判的：`git clone` 先 `init` 再 fetch，被 kill 的 clone **通常已有 `.git/HEAD`**，用 `test -f .git/HEAD` 判空壳会漏判，随后 `checkout`/`pull` 报 `couldn't find remote ref` 且无对应处置。所以判据是「HEAD 不可解析 + 无 refs」，不是「有没有 HEAD」。

### 需求 ID ↔ slug ↔ 分支名 ↔ 目录的对应

一个需求同时有四个名字，**别写错也不要混淆**：

| 名字 | 来源 | 例 |
|------|------|-----|
| 需求 ID | 需求文档文件名首个 `--` 之前 | `AALD307496` |
| slug | 需求 ID 转小写 ASCII（无 ID 则取文件名主干） | `aald307496` |
| 分支名 | `{feature_branch_name_prefix}/{slug}` | `feature/crm/aald307496` |
| 任务目录 | `.harness/prepared-codebase/{slug}` | `.harness/prepared-codebase/aald307496` |

### 分支名 slug 规则

需求文档的**文件名**通常就是需求号或需求名（如 `AALD307496--CRM客户导入.md`），**优先从文件名取**，比读正文更稳。

1. 需求编号/ID：取文件名首个 `--` 之前的部分（如 `AALD307496`）
2. 无编号 → 取整个文件名主干，转小写 ASCII slug（**中文需求名不能直接用**，CI/工具链兼容性差）
3. **去重键是最终 slug，不是文件名主干**。先把整批文档都算出 slug，再按 slug 查重、对重复者追加 `-2`、`-3`。
   - 为什么不能用主干去重：slug 取的是 `--` 之前的部分，主干是完整文件名。`AALD1--导入.md` 与 `AALD1--导出.md` 主干不同、slug 却都是 `aald1` —— 去重不触发，两个需求会撞进同一个任务目录、同一条分支、同一份产物，第二个静默复用第一个的代码库并覆盖它的上下文文件。
4. **ASCII 断言**：`LC_ALL=C grep -q '[^ -~]'` 命中即说明 slug 含非 ASCII（`check-ref-format` **拦不住**中文，实测 exit 0），必须换名。
5. 最终名 = `{feature_branch_name_prefix}/{slug}`
6. 用 `git check-ref-format --branch` 做基础语法校验
7. 本地/远端已有同名分支 → 由用户在 Phase 2 决定复用还是换名（不自动追加后缀）
8. **一律回问用户确认**（推荐项 = 上面算出的名字）

> 并发兜底：两个会话同时准备同一 slug 时，第二个 `git clone` 会报 `destination path already exists`。任务目录建好后放一个占位标记（如 `.preparing`），发现标记存在 → HARD-GATE 问用户，**不要**走「删除重建」分支——那会删掉同伴正在进行的 clone。

### 知识库来源（per-repo——不复制，各仓库自带）

任务目录里**没有**任务级共享知识库。每个 clone 自带自己的 `.harness/`——前提是该仓库把它提交进了 `prod_branch`：

- **当前仓库**：clone 自 origin，`.harness/` 是 origin 版本。本地未提交/未推送的知识库内容**不会出现**在任务目录里（Phase 0 警告，不阻塞，也不代写入 clone 修复）。
- **关联仓库**：同一规则。没跑过 `/harness-init`（或没提交）的仓库就是没有知识库——下游按「无知识库降级」裸分析，**不是错误**，更不能拿别的仓库的知识库顶替。

Phase 0 的只读检查（结果进 0.4 摘要与 Phase 2 提醒）：

```bash
git status --porcelain .harness                                          # 非空 ⇒ 有未提交改动
git log --oneline @{upstream}..HEAD -- .harness 2>/dev/null | head -1    # 非空 ⇒ 有未推送提交
```

任一非空 → 警告：「clone 里的知识库将是 origin 版本（或没有）；需要最新本地知识库就先提交推送，再重跑 `/harness-prepare`」。**只警告、不阻塞、不代写。**

下游对知识库的更新写进对应 clone 的 `.harness/`（被该仓库 git 跟踪），随其 commit/MR 流转——知识库演进天然回流各仓库，无需任务级副本、无需手工同步回主仓库。

### clone 鉴权 — 默认不注入用户名

**默认用裸 URL（`{bare_git_url}` = `https://host/path`），不拼 userinfo**，凭据交给系统 credential helper 自取。

| 占位符 | 形式 | 何时用 |
|--------|------|--------|
| `{bare_git_url}` | `https://host/path` | **默认**。取自配置 `git_url`（当前仓库取剥净的 origin URL），剥掉 userinfo |
| `{auth_git_url}` | `https://{acct}@host/path` | 仅下表中「配置显式声明」或「裸 URL 失败」时 |

**凭据优先级**：① 配置显式写了 `git_username` → 注入；② 没写（默认）→ 裸 URL；③ 裸 URL 鉴权失败 → 查钥匙串账号回给用户确认后再注入：

```bash
security find-internet-password -s <git-host> 2>&1 | grep -E '"(acct|srvr)"'   # macOS，只取账号，不打印密码
# 该命令在条目不存在时 stderr 报 SecKeychainSearchCopyNext 且非 0 退出 —— 属正常“查无此账号”，
# 不是故障：忽略 stderr，拿不到账号就直接问用户，不要重试或改成 -w（那会打印密码）。
```

> ⚠️ **不能拿 `git config user.name` 当 `git_username`** —— 那是 commit author 名，不是服务器登录账号，两者不一致极常见（实测 `commit-author` vs 钥匙串里的服务器账号名）。注入错账号会让 git 查不到凭据 → `Access denied`，且 IDE 的 `GIT_ASKPASS` 弹窗会**挂住进程**（静默无输出，看着像"clone 慢"），而同一仓库用裸 URL 几秒就成功。
> 同理**不要从 `git remote get-url origin` 解析用户名**（凭据缓存过的会原样回显 token）。

**执行**：

```bash
GIT_TERMINAL_PROMPT=0 git clone -b "{repo_prod_branch}" "{bare_git_url}" "{path}"
```

失败判据看 **stderr 关键字，不看耗时**：`Access denied`/`Authentication failed` → 走优先级 ③；`terminal prompts disabled` → 缺凭据，让用户在 `!` 前缀下用裸 URL 自行 clone 一次缓存（**绝不粘贴含 token 的 URL**——命令行会落进会话记录）。`Receiving objects:` 进度 = 正常下载，别设小 timeout 误杀。被杀的 clone 判据见「前置校验与冲突处理」第 2 条。

**其他**：`git_url` 只接受 `https://` 形式，SCP 形式（`git@host:path`）直接走 SSH clone；`project-config.yaml` 的密码类字段**不得读入、不得回显**。

> **落盘/回显的 URL 一律脱敏**（只留 `scheme://host/path`），三个入口都要做：① Phase 0 读配置；② Phase 2.2 现场收集 clone URL；③ Phase 4.1 写 yaml。该 yaml 可能被分享或拷贝进其他环境，带凭据的 URL 一旦落盘就可能外泄。

---

## 失败与降级矩阵

| 失败 | 处理 |
|------|------|
| clone 失败（网络/鉴权） | 先看 stderr 关键字定性：`Access denied`=凭据错 → 走「凭据优先级」第 3 档；`terminal prompts disabled`=缺凭据 → 让用户在 `!` 前缀下用**裸 URL**自行 `git clone` 一次缓存凭据；其余（网络/超时）→ 直接重试。**不要用会挂起的交互式 clone 阻塞本流程**。三选一交给用户：重试 / 跳过该仓库（其改动在计划中标记「无法核验」）/ 取消该任务 |
| `pull --ff-only` 失败 | 同上。**不静默用旧状态继续** |
| `ls-remote` / `check_remote_branch` 返回 `FAIL` | 命令本身失败（网络/鉴权），**不是「分支不存在」**。按 stderr 定性后交给用户：重试 / 跳过 / 取消。不要引导用户改分支名——那会陷入"改对了还是查不到"的死循环 |
| `ls-remote` 确认 prod_branch 不存在（`ABSENT`） | HARD-GATE：手动输入该仓库 prod_branch / 跳过该仓库 / 取消该任务 |
| clone 半成品 / 目录已存在 | 按「前置校验与冲突处理」的 1→6 顺序判定；删除重建前必须写明永久删除后果 |
| 分支已存在（本地或远端） | 检出已有 / 换名 / 取消。**禁 `-B`** |
| 已存在 clone 的工作区脏 | 用户自行处理 / 跳过该仓库 / 取消。**禁止自动 stash** |
| `.harness/` 不存在 | 建议 `/harness-init`；继续则走无配置降级。per-repo 模型下无需复制——各 clone 按各自是否有 `.harness/` 让下游降级 |
| `.harness/` 有未提交/未推送内容 | **只警告不阻塞**：clone 将是 origin 版本（或没有知识库）。提示用户「先提交推送再重跑可带上最新知识库」，绝不代写入 clone |
| `mkdir` 失败（权限/磁盘满） | 报告路径与 errno；换根 / 取消。**不要静默继续**——后续 clone 会全崩 |
| `security find-internet-password` 无结果 | 属正常「查无此账号」，忽略 stderr 直接问用户账号；**不要**改用 `-w` |
| `.harness/.gitignore` 未忽略任务目录根 | 经用户确认后追加**相对 `.harness/` 的条目**（缺省 `prepared-codebase/`，根为 `.harness/clones` 则是 `clones/`；根在仓库外则跳过），幂等追加、不得截断 —— 否则 `git status` 被任务目录刷屏，用户可能误提交整个 clone |
| 并行场景某任务失败 | **不阻塞其他任务**：该任务标记失败原因，其余照常，结果摘要单独列出 |

---

## 无配置降级（`.harness/project-config.yaml` 缺失或字段为 `<待补充>`）

全部由 `AskUserQuestion` 收集后继续，不阻断：

| 字段 | 问法 |
|------|------|
| `current-repositorie.name` | 从 `git remote get-url origin` 推导 basename（去 `.git`）作推荐项 |
| `prod_branch` | 从 `git ls-remote --heads origin` 的分支列表里推荐（优先 `main`/`master`/`release/prod`） |
| `feature_branch_name_prefix` | 推荐 `feature/{name}` |
| `git_username` | **默认留空（`null`）** —— 先试裸 URL，多数情况直接成功。**绝不用 `git config user.name` 作推荐项**（那是 commit author 名，不是登录账号）。裸 URL 失败再查钥匙串 `acct` 字段，或问用户。**绝不从 `git remote get-url origin` 解析**（会带回 token）。**不要问密码** |
| `relate-repositories.repos[]` | 让用户手填 `name` / `git_url` / `prod_branch` |
