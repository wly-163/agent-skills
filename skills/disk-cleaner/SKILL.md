---
name: disk-cleaner
version: 1.2.0
description: |
  磁盘扫描清理工具：扫描电脑储存信息与空间占用（系统垃圾、开发缓存、应用缓存、大文件排行、重复文件），确认后安全清理（回收站兜底、白名单一键清理、清理报告）；并支持离职交还电脑前的个人隐私体检（个人文件、账号凭证、浏览器/聊天/系统痕迹检测与指导清理）。
  当用户提到"扫描磁盘"、"清理C盘/D盘"、"磁盘空间"、"释放空间"、"垃圾清理"、"大文件"、"重复文件"、"找重复文档"、"disk scan"、"clean drive"、"duplicate files"、"storage usage"，或"离职"、"交还电脑"、"归还电脑"、"个人隐私"、"隐私清理"、"个人文件清理"、"离职清理"、"清理个人痕迹" 等场景时触发。
category: utility
tags:
  - 磁盘清理
  - 空间分析
  - 重复文件
  - 系统维护
  - 离职清理
  - 隐私体检
allowed-tools:
  - Bash(pwsh:*)
  - Read
  - Write
  - AskUserQuestionTool
---

# Disk Cleaner Skill

零依赖 PowerShell 磁盘扫描清理工具（Windows 自带 PowerShell 5.1+ 即可运行）。v1.1 新增桌面 GUI：双击桌面"磁盘清理工具.bat"打开窗口（侧边导航式，五类扫描+清理+报告全覆盖）。对话触发仍按以下工作流。

## 安全红线（必须遵守）

1. **硬黑名单**：`C:\Windows`、`Program Files`、`ProgramData`、用户桌面/文档/图片/音乐/视频/下载、所有盘符根目录——脚本层强制拒绝，即使误传参数也不会删除
2. **确认后删除**：任何非白名单清理，必须先向用户展示清单并获得确认，才能带 `-Confirmed` 执行
3. **回收站兜底**：默认移入回收站（可恢复）；只有用户明确要求"永久删除/彻底删除"才加 `-Permanent`
4. **应用缓存只列不清**：微信/QQ 接收文件、浏览器缓存等只展示，用户点名要求才处理，且逐项确认
5. **重复文件**：每组默认保留一份（路径最短/创建最早），其余经确认后清理

## 脚本清单

| 脚本 | 用途 |
|---|---|
| `scripts/scan.ps1` | 扫描引擎（junk/devcache/appcache/bigfiles/dup/all） |
| `scripts/dupfind.ps1` | 重复文件检测（同大小→采样哈希→全量 MD5 三级漏斗） |
| `scripts/clean.ps1` | 清理引擎（黑名单闸门→确认闸门→回收站→报告） |
| `scripts/_lib.ps1` | 公共库（黑名单/安全删除/格式化/JSON 输出） |
| `scripts/privacy-scan.ps1` | 离职隐私体检扫描（files/secrets/browser/apps/traces） |
| `scripts/privacy-clean.ps1` | 隐私清理（只删扫描清单中选中的 deletable 项，确认闸门+回收站） |
| `config/rules.json` | 扫描与白名单规则（可编辑） |
| `config/privacy-rules.json` | 隐私体检检查项、敏感命名、指导文案（可编辑） |

## 工作流一：扫描磁盘

用户说"扫描磁盘/看看C盘空间/清理垃圾"时：

1. 运行扫描：
   ```
   pwsh -File scripts/scan.ps1 -Mode all -Json
   ```
   指定盘：`-Drive C,D`；大文件阈值：`-MinSizeMB 100 -TopN 20`；重复文件：`-Mode dup -Path <目录>`
2. 解析 JSON 输出（stdout），在对话中渲染表格：

   | 类别 | 可释放空间 | 风险等级 |
   |---|---|---|
   | 系统垃圾 | xxx MB | safe/confirm/protected |
   | 开发缓存 | xxx MB | confirm |

   另附大文件 Top N 与（如有）重复文件组。
3. 风险等级说明：`safe`=白名单可直接清；`confirm`=需用户确认；`protected`=黑名单已保护（展示为"建议用系统磁盘清理工具"）；`readonly`=只列出
4. 询问用户要清理哪些类别

## 工作流二：清理执行

1. 根据用户选择，运行：
   ```
   pwsh -File scripts/clean.ps1 -FromJson <扫描结果.json> -Report <报告路径.md>
   ```
   或指定路径：`-Path <目录>`；白名单一键：`-Quick`
2. **exit code 2 = 等待确认**：脚本输出 waiting-confirmation JSON（含 wouldDelete 清单），必须用 ask_user_question 向用户展示清单并获得确认
3. 确认后重入：同样命令加 `-Confirmed`
4. **exit code 3 = 全部被黑名单拒绝**：向用户说明原因
5. exit code 0 = 完成：向用户展示释放空间、删除/跳过/拒绝统计；指定了 `-Report` 时提示报告路径

## 工作流三：重复文件清理

1. 用户说"找重复文件"时，先询问目标目录（或用其指定目录）：
   ```
   pwsh -File scripts/dupfind.ps1 -Path <目录> -Json
   ```
2. 展示重复组（保留项标"保留"，其余标"重复"），说明 wastedBytes
3. 用户确认后，对每组"重复"项运行：
   ```
   pwsh -File scripts/clean.ps1 -Path <重复文件路径> -Confirmed
   ```

## 工作流四：离职交还电脑前 · 个人隐私体检

用户说"我要离职交还电脑，帮我检查清理个人隐私/个人文件"、"隐私体检"、"清理个人痕迹"时：

1. 运行隐私体检扫描（约 10 秒）：
   ```
   pwsh -File scripts/privacy-scan.ps1 -Category all -Json
   ```
   也可按类别：`-Category files/secrets/browser/apps/traces`；不带 `-Json` 输出人读报告。
2. 解析 JSON，在对话中渲染汇总表（类别/处理方式/条目数/大小），并说明：
   - `deletable`（个人文件、账号凭证）：列出清单，可勾选删除
   - `guidance`（浏览器、聊天/网盘、系统痕迹）：只检测不删除，展示 steps 让用户按步骤手动清理（软件内退出登录、清数据）
   - 注意：`.claude`/`.dsh` 凭证目录仅指导（删除会破坏本工具）；个人目录根禁止删除
3. 询问用户要删除哪些项，例如 `files:0,files:2,secrets:1` 或整类别 `files,secrets`
4. 运行清理预览（不带 `-Confirmed`）：
   ```
   pwsh -File scripts/privacy-clean.ps1 -FromJson <扫描结果.json> -Select "files:0,files:2"
   ```
   exit 2 返回 `wouldDelete` 待删清单（含被拒绝项），向用户展示并再次确认
5. 用户确认后加 `-Confirmed` 重入执行，默认移入回收站；只有用户明确要求永久删除才加 `-Permanent`
6. 完成后输出释放空间、删除/跳过/拒绝统计；可加 `-Report <路径.md>` 生成清理报告（含 guidance 手动步骤）

安全边界：`guidance` 项脚本层硬拒绝删除；黑名单（系统目录/个人目录根/盘符根）永远拒绝；只接受扫描清单内且用户显式选择的项。

### 桌面 GUI 入口

双击桌面「磁盘清理工具.bat」可打开 GUI（`gui.ps1`）。v1.2 起左侧导航新增 **「个人隐私体检」** 页：

1. 点击「开始体检扫描」，等待约 10 秒，页面会显示可删除项数量与大小。
2. 「可删除项（个人文件 / 账号凭证）」页签：可勾选后点「清理勾选项（回收站）」，确认后执行；敏感命中的文件会标红。
3. 「仅检测项 · 手动清理步骤」页签：列出浏览器 / 聊天 / 网盘 / 系统痕迹，点击某一行在下方查看软件内手动清理步骤（脚本不直接删除这些数据）。
4. 清理完成后报告写到桌面 `privacy-cleanup-report.md`，并可在「清理报告」页加载。

对话中说“离职交还电脑/隐私体检”会走上方工作流四；桌面 GUI 与对话共用同一套 `privacy-scan.ps1` / `privacy-clean.ps1` 引擎。

## 注意事项

- 全盘大文件扫描可能耗时数分钟（机械盘更久），告知用户耐心等待
- 首次清理前建议先用 `-Quick` 模式（只清 %TEMP% 中 7 天以上旧文件，最安全）
- `rules.json` 可自定义：junkRules（risk: safe/confirm/protected）、devCacheRules（dirNames + paths）、appCacheRules
- `privacy-rules.json` 可自定义隐私体检项：personalFiles（敏感关键词/扩展名）、secrets（fixedPaths/advisoryPaths/keyNamePatterns）、browser/apps/traces（路径与指导 steps）
- 被占用文件自动跳过并记录在报告 skipped 中
- `_lib.ps1` 的 `Get-DirStats` 已跳过重解析点（junction/符号链接），避免 `.dsh`/`.claude` 中链接导致的扫描卡死
