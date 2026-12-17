---
name: plan-human-verify
description: Generate an acceptance checklist with [A]/[H] sub-steps from a completed spec-plan.md, covering all verification items for AI-driven acceptance
---

# Plan Human Verify

## Overview

Read a completed (or partially completed) spec-plan.md and its associated spec-design.md,
extract **all** verification items, and generate a detailed acceptance checklist where each item
is pre-decomposed into `[A]` (automated) and `[H]` (human) sub-steps.

The AI will autonomously execute `[A]` steps during acceptance; `[H]` steps are precise micro-instructions
where the human only needs to answer yes/no.

**Announce at start:** "我正在使用 plan-human-verify 技能来生成验收清单。"

## Step 0: Model Check

Check whether the current model is Opus. If not Opus, display a suggestion:

```
⚠️ 当前模型不是 Opus，建议切换到 Opus 以获得最佳验收清单质量。输入 /model 切换模型。
```

This is non-blocking — proceed regardless.

## Step 1: Plan Selection

### If a path argument is provided
- Use it directly as the plan file path
- Read the file and proceed to Step 2

### If no path argument is provided
1. Scan `spec/` for all files matching `feature_*/spec-plan.md`
2. Sort by directory name (feature directories contain dates, so alphabetical sort = chronological order)
3. Present the **3 most recent** plans via `AskUserQuestion`:
   - Each option shows the directory name and plan title (first heading)
   - User can also type a custom path via "Other"
   - All question text and options in Chinese
4. Read the selected spec-plan.md

## Step 2: Source Analysis

Read both files from the same directory:

### 2.1 From spec-plan.md — collect ALL verification items

- Collect **all** items from `**检查步骤:**` sections across all Tasks
- Collect **all** items from `**End-to-end verification:**` sections
- For each, record: Task number, step description, associated commands and expected results
- **Do NOT filter by any tag** — collect everything

### 2.2 From spec-design.md — extract verifiable behaviors

- Collect acceptance criteria, functional requirements, and any verifiable behavior descriptions
- Include UI behaviors, API contracts, error handling, edge cases
- **No keyword whitelist filtering** — include all verifiable items

### 2.3 Cross-reference to deduplicate

Merge plan items and design-doc items; remove duplicates (same verification intent = duplicate).

### 2.4 Decompose each item into [A]/[H] sub-steps

For each acceptance item, determine whether each operation step can be automated:

- **Automatable** → mark as `[A]`, include executable command and expected result
- **Requires human** → mark as `[H]`, write as precise micro-instruction (specific URL + specific observation point + yes/no judgment)

#### Decomposition principles:

- **Default to `[A]`**. Only mark `[H]` when the step **must** rely on human visual/physical interaction
- A single acceptance item can be: all `[A]` (pure automated), all `[H]` (pure human), or mixed `[A]` + `[H]`
- `[H]` steps must be precise micro-instructions: tell the human exactly where to look and what to check; human only answers yes/no

#### When to use `[H]`:
1. **Visual/UI inspection** — layout, styling, colors, animations, responsiveness
2. **Browser interaction** — clicking through real user flows, form interactions
3. **Browser DevTools** — Network panel, Application/Storage panel, Console panel
4. **Subjective experience** — perceived loading speed, animation smoothness
5. **Cross-browser/device** — different browsers, mobile, responsive
6. **Accessibility** — screen reader, keyboard navigation

#### When to use `[A]`:
1. **HTTP requests** — curl, wget, any API call
2. **Shell commands** — grep, find, diff, cat, file existence checks
3. **Build/compile** — npm run build, tsc, cargo test
4. **JSON/output comparison** — checking response structure, status codes
5. **Process/port checks** — ss, lsof, ps

### Edge cases

- **All items are pure `[A]` (no `[H]` steps needed)**:
  Inform user: "所有验收项均可自动化验证，无需人类参与。仍将生成清单用于自动执行。" and continue generating.

- **spec-design.md not found**:
  Proceed with only spec-plan.md analysis; warn user: "未找到 spec-design.md，仅基于 spec-plan.md 生成清单。"

## Step 3: Generate Acceptance Checklist

Generate content for `spec-human-verify.md` in the same directory as spec-plan.md.

### Detail level requirements

- Written for someone with ZERO prior project knowledge
- Every `[A]` step includes: exact command in backticks and expected result after `→ 期望:`
- Every `[H]` step includes: exact URL, exact observation point, yes/no question format
- Include environment setup from scratch (service start commands, browser instructions)
- Include troubleshooting guidance for each item

### Grouping: by business scenario

Group verification items by business scenario (e.g., "用户登录流程", "管理员操作", "数据展示").
Each scenario is a `### 场景 N` section.

### Preparation item tag definitions

Used by start-human-verify for autonomous execution. Every preparation item MUST have one of these tags:

- `[AUTO]` — one-shot command, execute directly and check exit code. Format: `- [ ] [AUTO] description: \`command\``
- `[AUTO/SERVICE]` — long-running service, start in background + port detection + readiness wait. Format MUST include `(port: NNNN)`: `- [ ] [AUTO/SERVICE] description: \`command\` (port: NNNN)`
- `[MANUAL]` — requires human action that CANNOT be expressed as a shell command. ONLY for things like: plugging in a physical device, opening a browser and visually inspecting UI, interacting with a third-party GUI. Format: `- [ ] [MANUAL] description`

**Classification principle: default to `[AUTO]`.** If a preparation step CAN be verified or executed by a shell command, it MUST be `[AUTO]`, not `[MANUAL]`.

The following categories are ALWAYS `[AUTO]`, never `[MANUAL]`:
- **文件/配置检查** — 文件是否存在、配置项是否包含某值、环境变量是否设置 → `grep`, `test -f`, `env | grep`
- **版本/依赖检查** — 运行时版本、包是否安装、工具是否可用 → `node -v`, `npm ls`, `which xxx`
- **编译/构建** — 任何 build、compile、transpile 命令 → `npm run build`, `tsc`, `make`
- **安装依赖** — `npm install`, `pip install`, `apt-get install`
- **数据库/迁移** — schema 迁移、seed 数据 → `npx prisma migrate`, `python manage.py migrate`

`[MANUAL]` 仅用于以下场景：
- 需要在浏览器中目视观察 UI
- 需要操作物理设备或外部硬件
- 需要在第三方 GUI 系统中操作（如在云控制台创建资源）
- 需要人类主观判断（如审查设计稿）

### Template format

Use the following template — note that item titles use `#### - [ ] N.M` format (h4 + checkbox):

````markdown
# [功能名称] 人工验收清单

**生成时间:** YYYY-MM-DD HH:mm
**关联计划:** [spec-plan.md 相对路径]
**关联设计:** [spec-design.md 相对路径]

---

## 验收前准备

### 环境要求
- [ ] [AUTO] 检查 Node.js >= 18: `node -v`
- [ ] [AUTO] 编译后端: `cd key-portal/server && npx tsc`
- [ ] [AUTO/SERVICE] 启动后端服务: `cd key-portal/server && NODE_ENV=development node dist/index.js` (port: 3001)
- [ ] [AUTO/SERVICE] 启动前端开发服务器: `cd key-portal/web && npm run dev` (port: 5173)
- [ ] [AUTO] 检查 .env 包含必要变量: `grep -q 'NODE_ENV=development' .env && grep -q 'ADMIN_MIPS=' .env`
- [ ] [MANUAL] [手动准备项说明，无可执行命令]

### 测试数据准备
- [ ] [具体测试数据，如: 准备测试账号 testuser / password123]

---

## 验收项目

### 场景 1：[场景名称]

#### - [ ] 1.1 验收项名称
- **来源:** Task N 检查步骤 / spec-design.md
- **操作步骤:**
  1. [A] `curl -s http://localhost:3001/api/auth/me -H 'X-Dev-UserCode: chenwx57'` → 期望: 返回 JSON 含 userCode: "chenwx57"
  2. [A] `curl -s http://localhost:3001/api/tokens -H 'X-Dev-UserCode: chenwx57'` → 期望: HTTP 200
  3. [H] 打开 http://localhost:5173，查看右上角是否显示 "chenwx57" → 是/否
- **异常排查:**
  - 如果 [具体异常]: 检查 [排查方向和命令]

#### - [ ] 1.2 验收项名称
- **来源:** ...
- **操作步骤:**
  1. [A] `command` → 期望: ...
  2. [H] 微指令 → 是/否
- **异常排查:**
  - ...

### 场景 2：[场景名称]

#### - [ ] 2.1 验收项名称
...

---

## 验收结果汇总

| 场景 | 序号 | 验收项 | 自动步骤 | 人工步骤 | 结果 | 备注 |
|------|------|--------|----------|----------|------|------|
| 场景 1 | 1.1 | [名称] | N 个 | M 个 | ⬜ | |

**验收结论:** ⬜ 全部通过 / ⬜ 存在问题
````

### Key format differences from old template:
- **Removed** `**类型:**` field (no longer categorize as UI check/browser debug/etc.)
- **Removed** standalone `**预期结果:**` block (expected results are inline with each step after `→ 期望:`)
- `[A]` steps: backtick command + `→ 期望:` describing expected output
- `[H]` steps: precise micro-instruction + `→ 是/否`
- Summary table includes separate columns for auto/human step counts

## Step 4: Confirmation Flow

**Do NOT write the file directly.** Instead, present for user confirmation first:

### 4.1 Display summary table

```
## 验收清单预览

| 统计项 | 数量 |
|--------|------|
| 场景数 | N |
| 验收项数 | M |
| 自动步骤 [A] | X 个 |
| 人工步骤 [H] | Y 个 |
| 纯自动项（无需人类） | Z 个 |
```

### 4.2 Display item list table

```
| 场景 | 序号 | 验收项 | [A] 步骤 | [H] 步骤 | 来源 |
|------|------|--------|----------|----------|------|
| 场景 1 | 1.1 | [名称] | 2 | 1 | Task 3 |
| ... | ... | ... | ... | ... | ... |
```

### 4.3 Ask for confirmation

Use `AskUserQuestion` with two options:
- **「确认写入」** — write the file
- **「需要修改」** — collect feedback and regenerate

### 4.4 Handle "需要修改"

If user selects "需要修改":
1. Collect feedback via the "Other" text input or follow-up question
2. Regenerate the checklist incorporating feedback
3. Re-display summary and item list
4. Ask for confirmation again (loop until confirmed or user cancels)

### 4.5 Handle existing file

Before writing, check if `spec-human-verify.md` already exists in the target directory:
- If exists → `AskUserQuestion`: 「覆盖现有文件」/「取消」
- If user cancels → stop without writing

### 4.6 Write file

After confirmation, write `spec-human-verify.md` to the same directory as spec-plan.md.

## Step 5: Post-Generation

Display summary to user:

```
## 验收清单已生成
- 文件: [path to spec-human-verify.md]
- 场景数: N
- 验收项数量: M 项
- 自动步骤 [A]: X 个
- 人工步骤 [H]: Y 个
- 纯自动项（无需人类参与）: Z 个
- 💡 **建议下一步：** 运行 `/start-human-verify` 开始执行验收
```

## Rules

- **No external skill dependencies** — fully self-contained
- **No git operations** — no branch, commit, merge, or push
- **Chinese output** — acceptance checklist and all user-facing messages in Chinese
- **English instructions** — SKILL.md internal logic in English
- **Extreme detail** — every step must be actionable without prior project knowledge
- **Full coverage** — collect ALL verification items from spec-plan.md and spec-design.md, not just [HUMAN]-tagged ones
- **[A]/[H] decomposition** — every acceptance item must have sub-steps pre-tagged as [A] or [H]
- **Default to [A]** — only use [H] when human visual/physical interaction is truly required
- **Precise [H] micro-instructions** — tell the human exactly where to look, what to observe, answer yes/no only
- **Checkbox format** — item titles MUST use `#### - [ ] N.M` format for start-human-verify compatibility
- **Scenario grouping** — items MUST be grouped by business scenario, not listed flat
- **Confirmation before write** — NEVER write file without user confirmation
