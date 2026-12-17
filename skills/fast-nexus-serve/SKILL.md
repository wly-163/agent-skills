---
name: fast-nexus-serve
description: "Use when the user wants to start the GitNexus visualization UI / web interface. Examples: '启动可视化', 'start visualization', '打开图谱浏览器', 'serve the graph', '启动 Web UI', 'open graph browser', '查看代码图谱'"
disable-model-invocation: true
---

# fast-nexus serve — 启动图谱可视化 Web UI

启动 GitNexus 本地 API 服务，然后打开官方 Web UI（Bridge Mode 自动连接本地数据）。

## Environment Pre-flight

> **Read and follow** `../_shared/PREFLIGHT.md` (Step 1–4).
> 首个失败即停下帮用户修复。全部通过后继续 Step 5。

### Step 5: Index Pre-check (MUST run first)

在启动服务之前，**必须**先检查当前项目的代码索引是否存在：

```bash
projectName=$(basename "$(git rev-parse --show-toplevel 2>/dev/null)")
ls ~/.fast-nexus/"$projectName"/.gitnexus/ 2>/dev/null
```

- 如果 `.gitnexus/` 目录**不存在** → **立即停止**，告知用户：
  > 当前项目尚未建立代码索引，请先运行 `/fast-nexus-analyze` 生成索引后再查询。
- 如果目录存在 → 继续执行下方步骤

## Execution

**重要**: 此命令会阻塞终端。必须用 Bash 工具的 `run_in_background: true` 参数运行。

```bash
# 全局安装方式
fast-nexus serve [--port 4747]

# 本地开发方式
node <fast-nexus-project-root>/bin/fast-nexus.mjs serve [--port 4747]
```

### Options

| Flag | Default | Effect |
|------|---------|--------|
| `--port <port>` | 4747 | GitNexus API 服务端口 |

### What It Does

1. 检测当前目录的 git root 和项目名
2. 确认工作区 `~/.fast-nexus/<projectName>/` 存在
3. 启动 `npx gitnexus serve --port 4747`（需用户审批）
4. 轮询 `http://127.0.0.1:4747/api/repos` 直到服务就绪（超时 30s）
5. 打开 `https://gitnexus.vercel.app`（官方 Web UI）
6. 服务持续运行直到 Ctrl+C 或进程被终止

### Expected Output

```
✅ GitNexus 本地服务已启动
📡 API 地址: http://localhost:4747
🌐 正在打开官方 Web UI（Bridge Mode 将自动连接本地数据）...
👉 https://gitnexus.vercel.app

按 Ctrl+C 停止服务
```

## Check If Already Running

```bash
curl -s http://127.0.0.1:4747/api/repos
```

- 返回 JSON → 服务已在运行，无需重新启动，直接打开浏览器访问 `https://gitnexus.vercel.app`
- 连接拒绝 → 服务未运行，需要启动

## Cross-platform Notes

- `open` npm 包已处理跨平台浏览器打开（Win: start, Mac: open, Linux: xdg-open）
- Windows: `src/platform.mjs` 封装了 spawn，自动添加 `shell: true`
- 端口检测: `http://127.0.0.1` 跨平台通用

## Troubleshooting

- **启动超时**: 检查端口 4747 是否被占用 — `lsof -i :4747`（macOS/Linux）或 `netstat -ano | findstr 4747`（Windows）
- **端口冲突**: 使用 `--port <other>` 指定其他端口
- **浏览器未自动打开**: 手动访问 `https://gitnexus.vercel.app`
- **Web UI 显示无数据**: 确认本地 API 正在运行且 Bridge Mode 已连接到 `localhost:4747`
- **"工作区目录不存在"**: 先运行 `fast-nexus analyze` 索引项目
