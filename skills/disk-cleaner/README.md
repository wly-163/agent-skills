# disk-cleaner

磁盘扫描清理 DSH 技能插件——自动扫描电脑储存信息与空间占用，确认后安全清理。

## 功能

- **五类扫描**：系统垃圾（TEMP/缩略图缓存等）、开发缓存（node_modules/npm/pip 等）、应用缓存（Chrome/Edge/微信/QQ，只列出）、大文件排行（Top N）、重复文件检测（三级漏斗：同大小→采样哈希→全量 MD5）
- **安全清理**：硬黑名单（Windows/Program Files/用户目录/盘符根永不清理）→ 确认闸门（exit 2 等待确认）→ 回收站兜底（默认可恢复）→ 清理报告（释放空间/跳过/拒绝）

## 命令速查

```powershell
# 全量扫描
scripts/scan.ps1 -Mode all -Json

# 大文件 Top 20（>100MB），仅 D 盘
scripts/scan.ps1 -Mode bigfiles -Drive D -MinSizeMB 100 -TopN 20

# 重复文件检测
scripts/dupfind.ps1 -Path <目录> -Json

# 白名单一键清理（%TEMP% 中 7 天以上旧文件，最安全）
scripts/clean.ps1 -Quick -Confirmed

# 从扫描结果清理（先无 -Confirmed 预览，确认后重入）
scripts/clean.ps1 -FromJson result.json -Report report.md -Confirmed
```

## 退出码约定

| 退出码 | 含义 |
|---|---|
| 0 | 成功 |
| 2 | 等待确认（输出 wouldDelete 清单，确认后带 `-Confirmed` 重入） |
| 3 | 全部目标被黑名单拒绝 |

## 自定义规则

编辑 `config/rules.json`：

- `junkRules`：`risk` 取 `safe`（白名单，Quick 可清）/ `confirm`（需确认）/ `protected`（黑名单，仅展示）；`maxAgeDays` 限制文件龄期
- `devCacheRules`：`dirNames` 为任意层级递归匹配的目录名；`paths` 为固定缓存路径
- `appCacheRules`：只列出永不自动清理

## 离职交还电脑前 · 个人隐私体检

在技能目录下运行（Python 无需安装，Windows 自带 PowerShell 5.1+ 即可）：

```powershell
# 1. 全量隐私体检扫描（人读报告）
scripts/privacy-scan.ps1 -Category all

# 机器可读结果（供下一步选择清理）
scripts/privacy-scan.ps1 -Category all -Json > privacy-scan.json

# 只扫某一类：files / secrets / browser / apps / traces
scripts/privacy-scan.ps1 -Category files

# 2. 选择要删除的项（带 -Confirmed 才会执行，默认移入回收站）
scripts/privacy-clean.ps1 -FromJson privacy-scan.json -Select "files:0,files:2,secrets:1" -Confirmed

# 整类删除 + 生成报告
scripts/privacy-clean.ps1 -FromJson privacy-scan.json -Select "files,secrets" -Confirmed -Report privacy-report.md
```

**类别与处理方式**：

| 类别 | 内容 | 处理方式 |
|---|---|---|
| `files` | 桌面/文档/下载/图片/音乐/视频 顶层项目（敏感命名高亮） | 可确认删除（逐项） |
| `secrets` | .ssh/.aws/.azure/.gnupg/.kube/.docker/.npmrc/.gitconfig/.git-credentials/.netrc 等凭证 + 个人目录内密钥文件 | 可确认删除；`.claude`/`.dsh` 仅指导 |
| `browser` | Chrome/Edge/Firefox 历史/密码/Cookie/书签 | 仅检测 + 指导（软件内清理） |
| `apps` | 微信/QQ/企业微信/钉钉/飞书/百度网盘/OneDrive | 仅检测 + 指导（软件内退登、清数据） |
| `traces` | 最近文件/跳转列表/凭据管理器/运行历史/活动历史/临时目录 | 仅检测 + 指导（按步骤手动清理） |

**安全边界**：`guidance` 类任何情况下脚本拒绝删除；黑名单（系统目录、个人目录根、盘符根）永远拒绝；只接受扫描清单内且用户显式选择的项；默认回收站兜底，`-Permanent` 才永久删除。

**注意**：扫描时请先保存在做的文档并注意个人数据备份；浏览器/聊天工具数据请在软件内退出登录并按 guidance 步骤清理。

## 常见问题

- **长路径**：脚本使用 .NET API，支持超过 260 字符的路径
- **文件被占用**：自动跳过并记录在报告 skipped 中
- **误删恢复**：默认删除均进回收站，右键还原即可
- **全盘扫描慢**：机械硬盘全量大文件扫描可能需数分钟，可先指定盘符缩小范围
- **隐私扫描卡住**：`_lib.ps1` 的 `Get-DirStats` 已跳过 junction/符号链接；若仍慢，说明个人目录下有大目录，属正常统计耗时
