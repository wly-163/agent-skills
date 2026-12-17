---
name: harness-prepare
description: "手动触发: /harness-prepare。HARNESS 开发准备器。输入一个或多个需求文档路径，判定普通 / 并行 / 全栈三种场景并以物理隔离方式准备代码：全栈在 .harness/prepared-codebase/{任务名}/ 下 clone 当前仓库与关联仓库并统一切 feature 分支；并行为每个需求建独立任务目录（.harness/prepared-codebase/{任务名}/，clone 该需求所需仓库并切 feature 分支）；普通场景零 git 变更。准备完成后不自动打开 IDE，而是提醒用户各仓库与分支已就绪、给出手动打开指引，输出分支信息、任务目录路径与需求文件位置，引导在该目录下调用 /harness-plan。当用户说准备开发、建分支、开工作区、并行开发、多需求开发、全栈开发、前后端一起改、prepare 时触发。"
disable-model-invocation: true
effort: high
metadata:
  version: 1.2.0
---

# Harness Prepare — Development Preparer

Load one or more requirement docs, detect the scenario, and prepare physically-isolated codebases so `/harness-plan` can start.

**Core model — the task directory.** Every requirement that needs git prep gets its own directory `.harness/prepared-codebase/{slug}/` containing one full clone per involved repo (each checked out to that requirement's feature branch) and a `prepared-task/` folder holding the task's context yaml — the skill's only artifact there.

**The knowledge base is per-repo.** This skill never copies or merges `.harness/`: each clone carries its own `.harness/` exactly as committed in that repo (a repo that never ran `/harness-init` simply has none — downstream skills degrade per repo). Knowledge-base edits downstream land inside the clone's own git and flow back via that repo's commits; no task-level copy, no manual sync-back.

**The original working repo is left operationally untouched**: no branch switches, no checkouts, no commits, no content changes to tracked files. (唯一例外：Phase 3 会往 `.harness/.gitignore` 追加一条忽略，已列入 Phase 2 命令清单、可拒绝。)

- **FULL_STACK** = one task directory, cloning the current repo + confirmed relate repos (e.g. backend + frontend side by side).
- **PARALLEL** = N task directories, one per requirement; each clones the repo set that requirement needs (a parallel task may itself be full-stack — same mechanism).
- **NORMAL** = single repo, single requirement → zero git changes, just guide to `/harness-plan`.

A task directory is a plain folder — **not** a git repo itself. Each repo clone inside it is an independent git repo with its own remote; run git against those via `git -C {taskDir}/{repo}/`. Knowledge-base evolution happens inside each clone's own git, so no task-directory-level repo is needed.

## Process Flow

```
Phase 0 Input & Pre-checks → Phase 1 Scenario Detection → Phase 2 Plan Confirmation <HARD-GATE>
                                                         → Phase 3 Execution → Phase 4 Result & Next Step <HARD-GATE>
```

### Phase checklist

| Phase | Name | Status | Gate |
|-------|------|--------|------|
| 0 | Input & Pre-checks | ⬜ | - |
| 1 | Scenario Detection | ⬜ | - |
| 2 | Plan Confirmation | ⬜ | **HARD-GATE: AskUserQuestion** |
| 3 | Execution | ⬜ | AskUserQuestion on pre-check failure |
| 4 | Result & Next Step | ⬜ | **HARD-GATE: AskUserQuestion** |

**启动宣告:** "🧭 Harness Prepare 已激活，正在检查开发环境..."

---

## Phase 0: Input & Pre-checks

```
🧭🧭🧭🧭[Harness Prepare Phase 0/4] 输入与前置检查
```

### 0.1 Confirm requirement docs

If the user gave an online doc URL, fetch it with the available web-fetch/tooling. If no input was given at all, ask the user for requirement doc links or local file paths.

### 0.2 Load project config

Read `.harness/project-config.yaml`:

- **Missing** → suggest running `/harness-init` first; if the user chooses to skip, enter **no-config degrade** (collect all fields via `AskUserQuestion`, see [git-ops.md](references/git-ops.md)「无配置降级」).
- **Current repo config** (`current-repositorie`) — read `name` / `project_type` / `prod_branch` / `feature_branch_name_prefix`.
  - `name` missing → derive the basename (strip `.git`) from `git remote get-url origin` and confirm with the user via `AskUserQuestion`. Never block on a missing name.
- `relate-repositories` — read `repos[]` entries: `name` / `prod_branch` / `git_url` / `descript`; and `default_repos_root` — the parent directory of each `{slug}/` task directory. Default when absent: `.harness/prepared-codebase`. Trim whitespace, then resolve in order:
  1. Starts with `/.harness/` → template style, strip the leading `/` (repo-relative).
  2. Starts with `/` otherwise → user-chosen absolute path (e.g. `/data/clones`), keep verbatim.
  3. Otherwise → repo-relative as written.
- `git_username` — auth account for cloning. **Default `null`: do not inject; use the bare URL and let the system credential helper handle it.** Only inject when the config explicitly declares it, or after a bare-URL attempt fails and the user confirms. **Read from config only.**

  > ⚠️ **`git config user.name` 是 commit author 名，不是登录账号** —— 注入错账号 → `Access denied`，且 IDE 的 `GIT_ASKPASS` 弹窗会挂住进程。同理不要从 `git remote get-url origin` 解析用户名（凭据缓存过会回显 token）。拿不准就问用户。

### 0.3 Read-only pre-checks

Run the checks in [git-ops.md](references/git-ops.md)「通用前置检查」one by one. Key points:

- Not inside a git repo → stop.
- Record current branch, dirty state, and **unpushed commits** — clones are made from `origin`, so local uncommitted/unpushed work is NOT included in the prepared codebase; this becomes a warning in the Phase 2 plan.
- Capture the stripped origin URL — it is the clone source for the current repo.
- List existing task directories: `ls {任务目录根}/` (default `.harness/prepared-codebase/`).
- If the task-directory root lives inside the repo, check whether `.harness/.gitignore` ignores it. The entry must be the path **relative to `.harness/`** (the directory the `.gitignore` sits in) — for the default root that is `prepared-codebase/`; for a custom in-repo root such as `.harness/clones` it is `clones/`. Missing → offer the heal in Phase 2/3. Root outside the repo → no heal needed.
- If `.harness/.gitignore` does not exist yet, note that healing will create it (an untracked file in the user's repo) — surface this in the Phase 2 plan.
- **Knowledge-base commit state of the current repo** (per-repo model): `git status --porcelain .harness` (uncommitted changes) and `git log @{upstream}..HEAD --oneline -- .harness` (unpushed commits). The clone carries only the origin version of `.harness/`, so fresh local knowledge-base edits will NOT reach the task directory. **Warning only — never blocks, never writes into the clone to "fix" it.**

### 0.4 Pre-state summary

Output according to actual check results (omit sections that were not loaded; never fabricate from the template):

```
🧭 准备前状态:
  - 当前仓库: {name}   根: {abs-path}
  - 当前分支: {branch}
  - 工作区: {干净 / 有 N 个未提交改动}（clone 只含远端内容，本地改动不会带入任务目录）
  - 未推送提交: {无 / N 个}（同上，不会带入）
  - 远端 prod_branch: {存在 / 不存在 / 未配置}
  - 已有任务目录: {N 个 / 无}（.harness/prepared-codebase/）
  - 知识库提交状态: {干净 / 有未提交改动 / 有未推送提交}（知识库 per-repo：clone 只带 origin 版本，本地新改动不带入——仅警告，不阻塞）
  - 待补 .gitignore 条目: {无 / 需追加 prepared-codebase/（.harness/.gitignore 不存在，将新建）}
```

> The clone-related parentheticals（「clone 只含远端内容…」）apply only to PARALLEL / FULL_STACK. NORMAL performs no clone — omit those notes there.

✅ Phase 0 complete → Phase 1

---

## Phase 1: Scenario Detection

```
🧭🧭🧭🧭[Harness Prepare Phase 1/4] 场景判定
```

Follow the rules in [scenario-detection.md](references/scenario-detection.md):

1. Doc count ≥2 → `PARALLEL`. **Additionally run per-doc relate-repo matching** (scenario-detection.md Step 2) to compute each task's repo set — a parallel task may itself be full-stack.
2. Doc count ==1 → `FULL_STACK` only when condition A or B holds (see scenario-detection.md「Step 2」), otherwise `NORMAL`.

Output the verdict with a one-line reason. **When uncertain, clarify with `AskUserQuestion`** (see scenario-detection.md「判定不确定时」).

**判定铁律**：绝不凭"需求里有接口字段"就判跨仓库。

✅ Phase 1 complete → Phase 2

---

## Phase 2: Plan Confirmation

```
🧭🧭🧭🧭[Harness Prepare Phase 2/4] 准备方案确认
```

<HARD-GATE>
Present the full plan **and the complete command list** via AskUserQuestion before executing anything. The gate covers **every side effect** — `git clone` / `checkout` / `checkout -b` / `pull` / `mkdir` / the `.harness/.gitignore` heal / writing the prepared-task file — not just git mutations. 未确认前清单上的命令一条都不跑；清单外的命令根本不允许存在。

**Branch switching is its own confirmation item** (2.4) — confirming a branch name does not imply consent to switch.
</HARD-GATE>

### 2.1 Present the plan

Show the user:

1. **Detected scenario + one-line reason**
2. **Task directories + repos + branches + clone paths to create**
3. **The full command list** — every command that will run, itemized, no black box
4. **Branch name confirmation** (2.3)

```
🧭 准备方案:
  场景: {NORMAL 单需求单仓库 / PARALLEL 并行 N 个需求 / FULL_STACK 跨仓库全栈}（物理隔离：独立任务目录 + 整仓 clone）
  理由: {一句话}

  任务目录: .harness/prepared-codebase/{slug}/          ← PARALLEL 时逐个列出，一个需求一个
  将 clone 并切分支:
    {current-name}（当前仓库，{project_type}）  → 分支 {prefix}/{slug}    路径 .harness/prepared-codebase/{slug}/{current-name}    来自 origin（不含本地未推送改动；.harness/ 知识库同此规则，本地新改动不带入）
    {relate-name}（关联仓库）                    → 分支 {prefix}/{slug}    路径 .harness/prepared-codebase/{slug}/{relate-name}

  将执行的全部命令（含所有写入动作）:
    1. mkdir -p .harness/prepared-codebase/{slug}
    2. GIT_TERMINAL_PROMPT=0 git clone -b {prod_branch} {bare_git_url} .harness/prepared-codebase/{slug}/{name}
    3. git -C .harness/prepared-codebase/{slug}/{name} checkout -b {prefix}/{slug}   # 仅对 2.4 确认「切」的仓库执行
    4. 追加 `prepared-codebase/` 到主仓库 .harness/.gitignore    # 可选，可拒绝
    5. 写任务文件 .harness/prepared-codebase/{slug}/prepared-task/{YYYY-MM-DD}_{taskName}.yaml   # Phase 4.1
  （知识库不复制——每个 clone 自带该仓库提交过的 .harness/，见 Phase 0 的提交状态警告）
```

**Scenario-specific omissions:**

- **NORMAL**: zero git changes — omit the「将 clone 并切分支」and「将执行的全部命令」blocks entirely; show only scenario and reason. 别贴 clone/checkout 命令示例，用户会以为要建分支。
- **PARALLEL**: one「任务目录」line **and one repo/branch/path block per requirement** — a single generic line hides that N windows will be needed.
- **Current repo with zero changes** (condition B): mark its line as「当前仓库无改动，仅作上下文，留在 {prod_branch}，不建分支」. The user may drop it from the clone set at this gate.
- Step 4 is the only write outside the task directory; let the user decline it.

> The relate repos shown here are the **detected candidates**; 2.2 confirms the final set. If 2.2 changes the set, update the affected lines before continuing to 2.3/2.4.

### 2.2 Relate repo confirmation (FULL_STACK; PARALLEL per-doc when candidates hit)

Confirm the involved relate repos with `AskUserQuestion`. Mind the ≤4 options per question limit:

> "本需求涉及以下仓库，请确认改动范围："
> - **"仅当前仓库（{name}）"**
> - **"当前仓库 + {relate-name-1}（推荐）"**
> - **"当前仓库 + 全部关联仓库"**
> - Other → user specifies manually

If a selected repo's `git_url` is still `<待补充>`, ask for its clone URL right here — do not wait for Phase 3 to fail. No `git_url` means no clone. **Ask for the bare form** (`scheme://host/path`) — a pasted credential-bearing URL must be stripped before it is used, echoed, or written anywhere.

### 2.3 Branch name confirmation (FULL_STACK & PARALLEL — NORMAL skips)

NORMAL creates no branch; never ask it for a branch name.

Compute branch names per the slug rules in [git-ops.md](references/git-ops.md)「分支名 slug 规则」, then confirm with `AskUserQuestion` (recommended = computed names; alternatives = custom name / different slug). For PARALLEL, list all requirements' branch names in one question: accept all (recommended) / modify one.

### 2.4 Branch switch confirmation (FULL_STACK & PARALLEL, required)

**Confirming the name ≠ confirming the switch.** Ask once per task directory — clone always proceeds (confirmed in 2.1); this question is only about the branch switch, and refusal is allowed:

> "任务 `{slug}`：{N} 个仓库将 clone 到 `.harness/prepared-codebase/{slug}/`（clone 照做）。feature 分支 `{prefix}/{slug}` 切不切？"
> - **"全部切（推荐）"**
> - **"全不切"** → 所有仓库一律不执行 `checkout -b`，**也不执行 `checkout {prod_branch}`**：已存在的 clone 保持当前分支。标记该任务为「待用户手动切分支」
> - **"逐个选"** → one question per repo with the same options; an unanswered repo defaults to「不切」and is echoed in the summary
> - **"取消本次准备"** → abort this task directory, no clone, no writes

Declined repos/tasks do **not** block others; mark them in the result summary with the manual commands.

✅ Phase 2 complete → Phase 3

---

## Phase 3: Execution

```
🧭🧭🧭🧭[Harness Prepare Phase 3/4] 执行准备
```

Execute per scenario; exact command sequences in [git-ops.md](references/git-ops.md):

- **NORMAL** — zero git changes, go straight to Phase 4.
- **PARALLEL / FULL_STACK** — the unified task-directory flow: `mkdir -p` the task dir → per repo, clone (or verify + `pull --ff-only` if it already exists) → `checkout -b` for each repo the user confirmed → the `.harness/.gitignore` heal (Phase 2 step 4, if accepted). **The knowledge base is NOT copied**: each clone carries its own `.harness/` as committed in its repo; what Phase 0's commit-state warning flagged is exactly what the clone will and will not contain.

Execution rules:

- **Run only what was on the 2.1 command list.** Repos the user declined in 2.4 are still cloned/updated but skip the `checkout -b`. If the user chose「全不切」for a task, **no branch is touched at all** in that task's clones — not even `checkout {prod_branch}`.
- **Re-validate preconditions before each repo** (see git-ops.md 冲突处理表 for the check order).
- Clone with the **bare URL** and `GIT_TERMINAL_PROMPT=0` so a missing credential cannot hang the process on a `GIT_ASKPASS` popup. If credentials are missing, ask the user to clone once under the `!` prefix to seed the cache — 用裸 URL，**绝不粘贴含 token 的 URL**（命令行会落进会话记录）。
- **Failure detection by stderr keywords, not elapsed time**: `Access denied` / `Authentication failed` / `terminal prompts disabled` are real failures; `Receiving objects:` progress means healthy download — don't kill it with a small timeout. `ls-remote` 非零退出 = 命令失败（网络/鉴权），不是「分支不存在」。
- **A killed clone is not reliably an "empty shell"** — clone runs `init` before fetch, so `.git/HEAD` usually exists with no refs. Judge with `rev-parse --verify HEAD` + `show-ref`, **not** `test -f .git/HEAD`. Never `rm -rf` a directory that resolves HEAD or has refs; when in doubt, ask.
- Report per item: 「✅ 成功 / ⏭️ 已存在（复用）/ ❌ 失败（原因）/ ⏸️ 用户选择不切」.
- **`.harness/.gitignore` self-heal** (only if the task-directory root is inside the repo and not ignored): append the entry **relative to `.harness/`** (`prepared-codebase/` for the default root, `clones/` for `.harness/clones`), idempotent, never truncate. Without it the user's `git status` fills with embedded-repository noise. Root outside the repo → skip.
- **Stop on any command failure** and offer options per git-ops.md「失败与降级矩阵」— never silently skip or continue on stale state.

✅ Phase 3 complete → Phase 4

---

## Phase 4: Result & Next Step

```
🧭🧭🧭🧭[Harness Prepare Phase 4/4] 结果与下一步
```

### 4.1 Write the prepared-task file(s)

File name `{YYYY-MM-DD}_{taskName}.yaml`, under **`prepared-task/` at the task-directory root** (`{任务目录根}/{slug}/prepared-task/`; `mkdir -p` first). NORMAL keeps it in the current repo at `.harness/prepared-task/`. This is the skill's **primary artifact** — downstream `/harness-plan` and `/harness-code` read it in Phase 0 to learn the repos, branches, and requirement docs. It must match Phase 3's measured results exactly.

**Write locations by scenario:**

| Scenario | How many | Where |
|----------|----------|-------|
| NORMAL | 1 | current repo `.harness/prepared-task/` |
| FULL_STACK | 1 | `{任务目录根}/{slug}/prepared-task/` |
| PARALLEL | N | one per task directory, `{任务目录根}/{slug-i}/prepared-task/`, containing that task's own context |

Two hard rules:

- **Never write files inside the clones** (`{taskDir}/{repo}/`). The clones are independent working copies of real repos; `.harness/` is not guaranteed to be in their `.gitignore` (relate repos have no such entry), so writing there 污染其工作区、可能被误提交. Write at the task-directory level only.
- **Rerunning the same requirement must overwrite** (same-name file, direct overwrite). `{taskName}` is the requirement ID / slug, not the user's whole sentence.

```yaml
# {YYYY-MM-DD}_{taskName}.yaml — generated by /harness-prepare, the context for this development round.
# /harness-plan and /harness-code read this file to determine the change scope and path base.
task: "{taskName}"
scenario: "{normal | parallel | full-stack}"
generated_at: "{YYYY-MM-DD HH:mm:ss}"

# Absolute path of the repo where /harness-prepare ran; downstream resolves the task
# directory as {source_repo_root}/{prepared_root}
source_repo_root: "{abs path}"
# Task directory relative to source_repo_root; null for NORMAL; absolute when
# default_repos_root is an absolute path outside the repo
prepared_root: ".harness/prepared-codebase/{slug}"

# Requirement docs — absolute paths
requirements:
  - path: "{abs path of the requirement doc}"
    slug: "{requirement slug}"

# Involved repos. `root` is relative to the task directory (the session cwd downstream):
# NORMAL → "."; other scenarios → "{repo-name}" (a clone subdir). Each clone is an independent
# git repo — run git via `git -C {root}`. Knowledge base is per-repo: each clone carries its
# own .harness/ as committed in that repo (downstream reads {root}/.harness/ per repo).
repositories:
  - name: "{repo id}"
    role: "{current | relate}"
    root: "{. | repo-name}"
    branch: "{feature branch actually checked out; prod_branch when changes_expected is false}"
    prod_branch: "{baseline branch}"
    project_type: "{frontend | backend | other; null if unknown}"
    changes_expected: {true | false}   # false → clone stays on prod_branch as read-only context, no feature branch
    git_url: "{bare URL（只保留 scheme://host/path）；NORMAL 的当前仓库填 null。该文件可能被分享或拷贝，带凭据的 URL 不得落盘}"
    git_username: "{default null（不注入）；仅配置显式声明时填}"
```

**Write rules:**

- NORMAL: `repositories` has one entry (current repo, `root: .`); `prepared_root: null`; `branch` = the branch the repo is currently on (no branch was created); `changes_expected: true`.
- FULL_STACK: `repositories` = current repo + selected relate repos, all `root` values are subdir names of the task dir.
- PARALLEL: each file carries only its own task's repos — the batch panorama is not written into any single file.
- All field values come from Phase 0–3 measured results — **never fabricate**; fields that could not be determined are `null` and flagged in the summary.

### 4.2 Result summary — the key user-facing output

**State plainly that the repos and branches are ready, with branch info and paths:**

```
🧭 准备完成 — 代码仓库与分支已就绪:
  任务 {slug}:
    | 仓库 | 分支 | 路径 | 状态 |
    |------|------|------|------|
    | {current-name} | {prefix}/{slug} | {abs}/.harness/prepared-codebase/{slug}/{current-name} | ✅ 成功 |
    | {relate-name} | {prefix}/{slug} | {abs}/.harness/prepared-codebase/{slug}/{relate-name} | ✅ 成功 |
    | {context-name} | {prod_branch}（未切，仅作上下文） | {abs}/…/{slug}/{context-name} | ℹ️ 仅上下文 |

  任务 {slug-2}:
    | 仓库 | 分支 | 路径 | 状态 |
    |------|------|------|------|
    | {name} | {prod_branch}（未切） | {abs}/.harness/prepared-codebase/{slug-2}/{name} | ⏸️ 用户选择不切 |

  ⏸️ 标记的项：分支未创建，可后续手动执行：
    git -C "{abs}/.harness/prepared-codebase/{slug-2}/{name}" checkout -b "{prefix}/{slug-2}"

任务文件已写入（下游 /harness-plan 会自动读取）:
  - {abs}/.harness/prepared-codebase/{slug}/prepared-task/{YYYY-MM-DD}_{taskName}.yaml
```

**Table rules** — 状态 column values: `✅ 成功` / `⏭️ 已存在（复用）` / `❌ 失败（原因）` / `⏸️ 用户选择不切` / `ℹ️ 仅上下文`（condition B：clone 了但留在 `prod_branch`）; NORMAL 用 `— 零 git 变更`。One table **per task directory**（PARALLEL = N 张表），别把不同任务的行并进一张表。分支列写 clone **当前实际所在**分支——拒绝切换的写 `{prod_branch}（未切）`。

**NORMAL variant**: one table with one row — the current repo, path `.` (its absolute root), branch = the branch it is currently on, status `— 零 git 变更`; the prepared-task line points at `.harness/prepared-task/{YYYY-MM-DD}_{taskName}.yaml` in the current repo.

**Then, for every scenario, hand the user a「下一步操作指引」block — the skill's exit point:**

```
📍 下一步操作指引（本技能不自动打开 IDE，请手动打开）

1. 用 IDE 打开**任务目录**（不是里面的某个仓库）:
   {abs}/.harness/prepared-codebase/{slug}          ← PARALLEL 时逐个列出，一个需求一个窗口
   （NORMAL 场景为当前仓库根: {abs}）
2. 在该窗口的目录下调用 /harness-plan（它会自动读到本任务的需求文件）
3. 本次任务文件位置:
   {abs}/.harness/prepared-codebase/{slug}/prepared-task/{YYYY-MM-DD}_{taskName}.yaml
4. 需求信息:
   - 需求文档: {path}（共 {N} 份）
   - 任务标识: {taskName}   分支: {prefix}/{slug}
```

**PARALLEL must additionally state:**

> ⚠️ Claude Code 会话的工作目录决定上下文。每个任务目录需**用独立窗口打开**再调用 `/harness-plan`，计划才会落在正确的需求、仓库与分支上。

**FULL_STACK states the opposite — open only the one task directory:** all repos (backend + frontend) are clone subdirectories inside it, so **a single session reads and writes them all**; front and back end are developed together in one plan.

**Both scenarios must state:** 知识库是 **per-repo** 的——每个仓库 clone 自带自己的 `.harness/`（内容取决于该仓库是否提交过；没跑过 `/harness-init` 的仓库就是没有，下游按无知识库降级）。对仓库的 git 操作与知识库更新都进对应子目录（`git -C {root}`），知识库变更随该仓库自己的 commit/MR 流转。若当前仓库 `.harness/` 有未提交/未推送内容（Phase 0 已警告），clone 里将是 origin 版本或没有知识库。

### 4.3 Guide the next step

<HARD-GATE>
Call AskUserQuestion to confirm the next step.
</HARD-GATE>

> "仓库与分支准备已完成，下一步："
>
> - **"现在调用 /harness-plan（推荐）"** → NORMAL 在当前窗口直接调用；**FULL_STACK / PARALLEL 请先按上面指引切到任务目录再调用**——任务文件的 `root` 相对任务目录解析，在原仓库会话里调用会路径错乱
> - **"稍后我自己调用"** → output each directory's absolute path again
> - **"取消"** → end

✅ Phase 4 complete

---

## Rules

- **Produce prepared-task files** — Phase 4 must persist results as `prepared-task/{YYYY-MM-DD}_{taskName}.yaml` under the task directory (NORMAL: `.harness/prepared-task/` in the current repo); downstream picks up the multi-repo context from it.
- **Physical isolation** — all prep happens inside the task directory; the user's repo gets no branch switches, no checkouts, no commits (唯一例外见 Phase 3 的 gitignore 自愈追加). Clones come from `origin` — warn that local uncommitted/unpushed changes are not included.
- **Knowledge base is per-repo** — 每个 clone 自带自己的 `.harness/`（该仓库提交过才有）。prepare **不复制、不合并**知识库；当前仓库 `.harness/` 有未提交/未推送内容时**只警告**（clone 将是 origin 版本或没有），绝不因此写入 clone，也不阻塞流程。下游的知识库更新写进对应 clone，随其 git 流转。
- **Never write inside clones** — the prepared-task file lives at the task-directory level (`{taskDir}/prepared-task/`), never inside `{taskDir}/{repo}/`.
- **Phase 2 hard gate** — present the full command list via AskUserQuestion before any side effect (not just git mutations). **Branch switches are confirmed separately** (2.4); the user may decline individual switches without blocking the rest.
- **No `-B`** — create branches with `-b`; same-name branch exists → stop and ask.
- **No commits, no pushes, no `git init`** — clone / branch / fast-forward pull only. Never commit, push, or modify tracked-file content in the user's repos; the task directory stays a plain folder (knowledge-base evolution lives in each clone's own git).
- **凭据不落盘、不注入用户名** — clone 用裸 URL，凭据交给系统 credential helper。**绝不用 `git config user.name` 当 `git_username`**；密码/token 不进任何文件与命令回显；任何落盘或回显的 git URL 剥掉 userinfo（只留 `scheme://host/path`）。
- **Idempotent** — reruns must not destroy existing state: matching task dir (origin URL verified) → reuse and mark; existing branch → ask.
- **Failures are never silent** — stop, report, offer options; never continue on stale state.
- **Commands are always shown** — full command list before execution, no black box.
- **中文输出** — 所有用户可见信息用中文。
- **No-config degrade** — config missing or `<待补充>` → collect via AskUserQuestion and continue; never block. Missing `git_username` is not blocking（留空走裸 URL）。
- **Change boundary** — don't modify the project-config template or the user's config. This skill writes only: ① 任务目录 `prepared-task/*.yaml`（NORMAL 在当前仓库 `.harness/prepared-task/`）；② `.harness/.gitignore` 自愈追加；③ 下游 plan/code 的 Phase 0 读取段。
- **Prepare only, never plan** — no code, no plan files; guide to `/harness-plan`.
- **One session per task directory** — PARALLEL 完成后提醒：每个任务目录独立窗口再调 `/harness-plan`；FULL_STACK 只开任务目录一个窗口。
- **不自动打开 IDE** — 出口是 4.2 的指引块（路径 + 提醒）；绝不代用户启动 `code` / `cursor` / `open`。
- **Phase markers** — 每 Phase 开始输出 `🧭🧭🧭🧭[Harness Prepare Phase N/4] {当前步骤}`，完成后把检查清单里的 ⬜ 更新为 ✅。
