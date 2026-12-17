---
name: fast-nexus-analyze
description: "Use when the user wants to analyze/index a project codebase with fast-nexus. Examples: '分析项目', '索引代码', 'analyze this project', 'index the codebase', '重新分析', 'reanalyze'"
disable-model-invocation: true
---

# fast-nexus analyze — 索引项目代码

将当前 git 仓库复制到工作区 `~/.fast-nexus/<projectName>/`，运行 GitNexus 构建知识图谱。

## Environment Pre-flight

> **Read and follow** `../_shared/PREFLIGHT.md` (Step 1–4).
> 首个失败即停下帮用户修复。全部通过后继续下方 Execution。

## Execution

```bash
# 全局安装方式
fast-nexus analyze [--force]

# 本地开发方式
node <fast-nexus-project-root>/bin/fast-nexus.mjs analyze [--force]
```

### Options

| Flag | Effect |
|------|--------|
| `--force` | 强制重新索引，即使已有索引 |

### What It Does

1. 检测当前目录的 git root 和项目名
2. 复制仓库到 `~/.fast-nexus/<projectName>/`（排除 node_modules、.git、dist 等大目录）
3. 在工作区中执行 `npx gitnexus analyze --skip-git`（需用户审批）
4. 生成 `.gitnexus/` 索引目录

### Verify

```bash
ls ~/.fast-nexus/<projectName>/
```

应包含源码文件（src/、package.json 等）和 `.gitnexus/` 目录。

## Cross-platform Notes

- Windows: `src/platform.mjs` 封装了 spawn，自动添加 `shell: true` 解决 `npx.cmd` 问题
- 路径: 使用 `os.homedir()` 和 `path.join()`，跨平台兼容

## After Analyzing

- 使用 `/cypher` skill 查询知识图谱
- 使用 `/serve` skill 启动可视化 Web UI
- 使用 GitNexus MCP 工具 (`gitnexus_query`, `gitnexus_context` 等) 探索代码

## Troubleshooting

- **"当前目录不在 git 仓库中"**: 确保在 git 仓库目录下运行
- **gitnexus analyze 报错**: 检查 `gitnexus --version` 是否可用（全局安装优先）
- **工作区源码为空**: 确认 git root 检测正确 — `git rev-parse --show-toplevel`
- **Windows `spawn npx ENOENT`**: `platform.mjs` 应自动加 `shell: true`；如仍失败，检查 fast-nexus 是否为最新版本
- **Windows npx 下载超时/大量 warn**: 建议全局安装 gitnexus (`npm install -g gitnexus`) 而不是依赖 npx 远程拉取
