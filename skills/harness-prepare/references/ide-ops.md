# IDE Ops — 探测用户当前 IDE 并打开开发目录

Phase 4.3 用。目标：**把用户带到正确的目录**，不猜、不默认写死某个 IDE、不覆盖用户已开的窗口。

> 打开 IDE 是**给用户用的入口**，不是约束。真正的上下文来源是 Phase 4.4 给出的绝对路径清单——即使一个窗口都没开成，用户拿着路径也能干活。所以打开失败/数量对不上时，**照实报告 + 给全路径**，不要为了让结论好看而含糊。

---

## Step 1: 探测"用户现在正在用的 IDE"（只读，优先走这条）

Claude Code 跑在用户的终端里，而终端往往是被 IDE 起的——会话环境变量能直接告诉我们用户此刻在用什么。

```bash
env | grep -iE "TERM_PROGRAM|__CFBundleIdentifier|VSCODE|CURSOR|INTELLIJ|JETBRAINS|ZED|WINDSURF|TRAE"
```

判定优先级（从上往下，命中即停）：

| 信号 | 判定 | 打开方式 |
|------|------|---------|
| `__CFBundleIdentifier=com.microsoft.VSCode` 或 `TERM_PROGRAM=vscode` | VS Code | `code {path}` |
| `__CFBundleIdentifier=com.todesktop.*cursor` 或 `TERM_PROGRAM=cursor` | Cursor | `cursor {path}` |
| `TERM_PROGRAM=zed` | Zed | `zed {path}` |
| `__CFBundleIdentifier=com.jetbrains.*` / `IDEA_INITIAL_DIRECTORY` | JetBrains 系 | 见 Step 3 的 `open -a` 兜底 |
| `TERM_PROGRAM=Warp` / `iTerm.app` / `Apple_Terminal` | 只是终端，**没有 IDE 信号** | 转 Step 2 |

同一份环境里可能同时出现多个信号（比如 VS Code 里的集成终端既给 `TERM_PROGRAM=vscode` 也给 `__CFBundleIdentifier`），**取第一个命中的即可，不要因为多个信号就问用户**。

> 注意 `TERM_PROGRAM=Warp` / `iTerm.app` 只说明用户在用该终端，不代表 IDE。这类情况直接进 Step 2。

## Step 2: 降级 — 扫描本机已安装的 IDE

Step 1 探不到时，扫一遍本机装了什么：

```bash
# macOS（先按精确名匹配，避免 Xcode 这类误伤——它是 IDE 但不是代码编辑器）
ls -d "/Applications/Visual Studio Code.app" /Applications/Cursor.app \
      /Applications/Zed.app /Applications/Windsurf.app \
      /Applications/IntelliJ\ IDEA*.app /Applications/WebStorm.app /Applications/GoLand.app 2>/dev/null
# 跨平台：CLI 是否在 PATH 上
for c in code cursor idea webstorm goland zed windsurf; do command -v $c; done
```

> 别用 `grep -iE "code|cursor|..."` 扫 `/Applications` —— `Xcode.app` 会被 `code` 误命中。

- **扫到 0 个** → 不做任何打开动作，只在结果摘要里输出各目录绝对路径
- **扫到 1 个** → 仍用 `AskUserQuestion` 确认一次（可能是我们不认识的 IDE，或用户不想自动开）
- **扫到多个 → `AskUserQuestion` 让用户选**，推荐项放 Step 1 的终端来源（若可推断）

`AskUserQuestion` 问法：

> "要用哪个 IDE 打开这些开发目录？（共 N 个）"
> - **"{IDE-A}（推荐）"** → 用它打开全部目录
> - **"{IDE-B}"**
> - **"不打开，只给我路径"** → 跳过打开，输出绝对路径

## Step 3: 打开

**打开哪些目录**（N = 目录数）：

| 场景 | 目录 | 会话数 |
|------|------|--------|
| NORMAL | 当前仓库根（`.`） | 1 |
| PARALLEL | 每个 worktree：`.harness/_worktrees/{slug}` | N（一需求一会话） |
| FULL_STACK | **只有当前仓库根（`.`）** —— 关联仓库在 `.harness/_relate_repositories/{name}/` 下，同一会话直接读写 | 1 |

**执行的命令**（逐条展示给用户，别黑盒）：

```bash
code "{绝对路径}"                          # 逐个目录单独执行（目标未打开时开新窗口）
open -n -a "{IDE 应用名}" "{绝对路径}"      # 目标目录已打开、需要强制新实例时
```

规则：

- 路径一律用**绝对路径**——IDE 进程的工作目录与本会话不同，相对路径会开错地方
- **一次开多个目录时逐个执行**，不要用一条命令塞多个路径（多路径语义在各 IDE 间不一致，VS Code 可能合成一个多根工作区而非多个窗口）。逐个执行实测确实开独立窗口
- **必须核对实际开出来的数量**（见下）
- 打开前先确认命令可用（`command -v code`）。不可用 → `open -a`；再不可用 → 只输出路径，并说明原因
- **打开失败不阻塞流程**：报告失败项与手动路径即可，继续进 Phase 4.4
- 不主动关闭用户已打开的任何窗口

### 会话可能被吞（并行场景必查）

同一目录重复调 `code` / `cursor` 会**复用已有窗口，不开新窗口**。实测：对一个已打开的目录再执行一次 `code`，窗口数仍是 1。所以重跑 prepare、或用户本来就开着其中某个 worktree 时，实际窗口数会**少于** worktree 数，而用户看不出少了哪个。

核对方式（任选其一，以能确认数量为准）：

```bash
code --status 2>/dev/null | grep "Window ("
```

- 数量对得上 → 报告实际打开的清单
- 对不上 → 对缺的目录用 `open -n -a "{IDE 应用名}" "{路径}"` 补开，或**直接把绝对路径清单给用户手动开**
- 核不准就不要声称"已全部打开" —— **路径给全比自动开对更重要**

CLI 与应用名映射（`open -a` 兜底用）：

| CLI | 应用名 |
|-----|--------|
| `code` | `Visual Studio Code` |
| `cursor` | `Cursor` |
| `zed` | `Zed` |
| `idea` / `webstorm` / `goland` | 对应 JetBrains 应用名（如 `IntelliJ IDEA`） |

## 与后续步骤的衔接

打开 IDE 后，用户需要在**各自窗口的目录下**再调 `/harness-plan`。结果摘要（Phase 4.2）里必须把这条说清楚，尤其是并行场景——Claude Code 会话的工作目录决定"当前仓库"，在错误的目录下调用计划会落在错误的分支上。
