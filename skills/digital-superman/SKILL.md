---
name: digital-superman
description: |
  Claude CLI 任务队列批量执行器（跨平台：macOS/Linux/Windows）。当用户需要批量执行多个 Claude CLI 任务、
  运行任务队列、自动化工作流时使用。触发场景：批量代码审查、批量生成、
  运行已有任务队列 JSON、提及"任务队列"/"批量执行"/"queue runner"/"digital-superman"。
  Windows 支持：自动检测 Git Bash、同步日志写入、三信号门控保证严格顺序执行。
disable-model-invocation: true
argument-hint: tasks location
---

# Digital Superman — Claude CLI Task Queue Runner

## Skill Home Path

```
SKILL_HOME=~/.claude/skills/digital-superman
SCRIPTS_DIR=$SKILL_HOME/scripts
LOGS_DIR=$SKILL_HOME/logs
```

All commands must use these paths. The queue runner is at `$SCRIPTS_DIR/queue-runner.mjs`.

## Prerequisite: /batch-tasks-generator

This skill **MUST NOT** be invoked directly. It can only run **after** the `/batch-tasks-generator` skill has been executed and produced a task JSON file. If the user tries to trigger this skill without first running `/batch-tasks-generator`, refuse and instruct them to run `/batch-tasks-generator` first to generate the task file.

## Stop Hook Dependency

The queue-runner relies on a **Stop hook** with AI judging to detect task completion. This hook must be configured globally:

- **Hook script**: `~/.claude/hooks/task-judge.mjs` — reads `last_assistant_message` from Stop event, calls `claude -p` (haiku) to judge whether the task completed successfully, writes result to `~/.claude/task-completed` marker file
- **Hook config**: `~/.claude/settings.json` must contain the `hooks.Stop` entry

The environment check script verifies this. If missing, the queue-runner's completion detection will fail (all tasks marked as failed).

## Environment Check (MUST run before execution)

Run the environment check script:

```bash
node ~/.claude/skills/digital-superman/scripts/check-env.mjs
```

### Phase 1: Node.js Pre-Check

The check script requires Node.js. First verify it exists:

```bash
node -v
```

**If `node` command fails** (not installed), use `AskUserQuestion` to help the user install it:

```json
{
  "questions": [
    {
      "question": "Node.js 未安装，队列执行器需要 Node.js >= 18。请选择安装方式：",
      "header": "安装 Node.js",
      "multiSelect": false,
      "options": [
        {
          "label": "Homebrew 安装 (macOS)",
          "description": "执行 brew install node"
        },
        {
          "label": "nvm 安装 (macOS/Linux)",
          "description": "安装 nvm 并使用 nvm install --lts"
        },
        {
          "label": "winget 安装 (Windows)",
          "description": "执行 winget install OpenJS.NodeJS.LTS"
        },
        {
          "label": "我自己安装",
          "description": "前往 https://nodejs.org/ 手动下载安装"
        }
      ]
    }
  ]
}
```

Based on the user's choice, run the corresponding install command:
- **Homebrew**: `brew install node`
- **nvm**: `curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.0/install.sh | bash` then `nvm install --lts`
- **winget**: `winget install OpenJS.NodeJS.LTS`
- **Manual**: Tell the user to install and come back

After installation, re-run `node -v` to confirm success. If the version is < 18, inform the user.

### Phase 2: Full Environment Check

Run the cross-platform check script:

```bash
node ~/.claude/skills/digital-superman/scripts/check-env.mjs
```

This outputs JSON like:
```json
{
  "node": { "ok": true, "version": "v22.0.0" },
  "npm": { "ok": true, "version": "10.0.0" },
  "claude": { "ok": false, "error": "Claude CLI 未安装" }
}
```

**For each failing check**, handle interactively:

| Check | Failure Handling |
|-------|-----------------|
| `node` | Should not fail here (caught in Phase 1). If version too low, ask user to upgrade |
| `npm` | Rare — suggest reinstalling Node.js |
| `claude` | Use `AskUserQuestion`: "Claude CLI 未安装，是否立即安装？" Options: "立即安装 (npm install -g @anthropic-ai/claude-code)" / "我自己安装". If yes: run `npm install -g @anthropic-ai/claude-code` |
| `gitbash` (Windows only) | Use `AskUserQuestion`: "未找到 Git Bash，Claude CLI 在 Windows 上需要 Git Bash。请选择：" Options: "安装 Git for Windows (winget install Git.Git)" / "设置环境变量 CLAUDE_CODE_GIT_BASH_PATH" / "我自己安装". If winget: run `winget install Git.Git` |

After each auto-install, **re-run** `node ~/.claude/skills/digital-superman/scripts/check-env.mjs` to confirm all checks pass.

**Only proceed to execution when all checks are `"ok": true`.**

## Environment Diagnosis Mode

When the user asks to check the environment or diagnose issues, run both phases and present a summary table (in Chinese):

| 检查项 | 状态 | 详情 |
|--------|------|------|
| Node.js | ✓/✗ | version |
| npm | ✓/✗ | version |
| Claude CLI | ✓/✗ | version or error |
| Stop hook | ✓/✗ | path or error |
| Git Bash (Windows) | ✓/✗ | path or error (仅 Windows 显示) |

## Run Task File

Execute an existing task JSON file:

```bash
node ~/.claude/skills/digital-superman/scripts/queue-runner.mjs <absolute-path-to-tasks.json>
```

**Important:**
- Always convert the user-provided task file path to an **absolute path** before passing it
- Set an appropriate Bash timeout based on task count (recommend 600000ms for large queues)
- The queue runner uses `--dangerously-skip-permissions --fork-session` for each task — remind the user to review tasks before execution

## Task File Schema

```json
{
  "tasks": [
    {
      "id": "task-001",
      "name": "任务名称",
      "prompt": "传给 claude -p 的消息内容",
      "model": "claude-sonnet-4-6",
      "workdir": "/absolute/path"
    }
  ]
}
```

| Field | Required | Description |
|-------|----------|-------------|
| `id` | Yes | Unique task identifier |
| `name` | Yes | Display name |
| `prompt` | Yes | Prompt for `claude -p` |
| `model` | Yes | Model: `claude-opus-4-6`, `claude-sonnet-4-6`, `claude-haiku-4-5-20251001` |
| `workdir` | No | Working directory (use absolute paths, defaults to CWD) |

Full schema documentation: [references/task-schema.md](references/task-schema.md)

## Execution Behavior

### How it works
- Tasks execute **strictly in sequence** — next task starts only after previous one completes
- Each task runs: `claude -p "<prompt>" --model <model> --dangerously-skip-permissions --fork-session`
- Sequential guarantee uses a **three-signal gate**: each task's Promise resolves only after `stdout end` + `stderr end` + `exit` all fire, preventing premature advancement on Windows
- **Completion detection via Stop hook + AI judging**: a global `Stop` hook (`~/.claude/hooks/task-judge.mjs`) receives `last_assistant_message` when a Claude session ends, calls `claude -p` (haiku) to judge whether the task completed successfully, and writes the result to `~/.claude/task-completed` marker file. The queue-runner reads the marker — `completed: true` = success, `completed: false` or missing = failed
- On task **failure** (session marker not found): queue stops immediately, remaining tasks marked as pending
- Real-time colored output in console + **synchronous** log file (`fs.writeSync`) at `$LOGS_DIR/run-YYYYMMDD-HHmmss.log`
- Execution report printed at the end with per-task status, duration, and exit codes
- **Zero npm dependencies** — runs with plain `node` (>= 18), no install step needed

### Logging
- Log writes use **synchronous I/O** (`fs.openSync` + `fs.writeSync`) to guarantee every entry is flushed to disk immediately
- This avoids Windows async buffer delays where the log file appears to lag behind actual execution progress

### TTY Limitation
When run through Claude Code's Bash tool, there is **no TTY**. Interactive controls (press `s` for status, `q` for graceful stop, `Ctrl+C` for force stop) are **not available**. The queue will run all tasks to completion or until a task fails.

### Timeout Consideration
Claude Code's Bash tool has a default 120s timeout (max 600s). For large task queues, set the timeout explicitly. Each Claude CLI task may take 30-120s depending on complexity.

## Windows Notes

### Git Bash Auto-Detection

Claude CLI on Windows requires Git Bash. The queue runner **automatically detects** Git Bash by:
1. Checking `CLAUDE_CODE_GIT_BASH_PATH` environment variable (user override)
2. Finding `git.exe` via `where git` and deriving the bash.exe path
3. Searching common installation paths: `Program Files\Git\bin\bash.exe`, `Program Files\Git\usr\bin\bash.exe`

The detected path is passed as `CLAUDE_CODE_GIT_BASH_PATH` in the environment of each spawned `claude.cmd` process.

If auto-detection fails, the user can set the env var manually:
```bash
set CLAUDE_CODE_GIT_BASH_PATH=C:\Program Files\Git\bin\bash.exe
```

### Windows Shell Handling

- All `execSync` calls use `shell: true` to properly resolve `.cmd` files
- `spawn()` uses `shell: true` on Windows for `claude.cmd` resolution
- The `claude.cmd` wrapper is used instead of `claude` on Windows

### Windows Sequential Execution

On Windows with `shell: true`, `cmd.exe` wraps the actual process. The `close` event can fire before stdout/stderr streams deliver all data. The queue runner uses a **three-signal gate** pattern to prevent this:
- Waits for `stdout 'end'` event
- Waits for `stderr 'end'` event
- Waits for process `'exit'` event
- Only advances to the next task when **all three** have fired

This ensures strict sequential execution and complete log capture on Windows.

## User Interaction Guidelines

- Before executing, display the task list from the JSON file and ask for user confirmation (in Chinese)
- After execution, summarize the execution report in Chinese
- All user-facing messages must be in **Chinese**
- When errors occur, display clear Chinese error messages with suggested fixes
