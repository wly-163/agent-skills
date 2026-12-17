# disk-cleaner 隐私体检扫描（离职交还电脑前个人隐私/个人文件检查）
#Requires -Version 5.1
param(
    [ValidateSet('all', 'files', 'secrets', 'browser', 'apps', 'traces')]
    [string]$Category = 'all',
    [switch]$Json
)

$ErrorActionPreference = 'SilentlyContinue'
. (Join-Path $PSScriptRoot '_lib.ps1')

$rulesPath = Join-Path (Split-Path $PSScriptRoot -Parent) 'config\privacy-rules.json'
if (-not (Test-Path -LiteralPath $rulesPath)) {
    Write-Host "缺少规则文件: $rulesPath"
    exit 1
}
$rules = Get-Content -LiteralPath $rulesPath -Raw -Encoding UTF8 | ConvertFrom-Json

# 递归统计（复用 _lib.ps1 的 Get-DirStats）
function Get-PathSizeSafe {
    param([string]$Path)
    if (Test-Path -LiteralPath $Path -PathType Container) {
        return (Get-DirStats -Path $Path).Bytes
    }
    $fi = Get-Item -LiteralPath $Path -Force
    if ($fi -and $fi.PSIsContainer) { return (Get-DirStats -Path $Path).Bytes }
    if ($fi) { return $fi.Length }
    return [long]0
}

function Get-LastWriteTimeSafe {
    param([string]$Path)
    try { return (Get-Item -LiteralPath $Path -Force).LastWriteTime.ToString('yyyy-MM-dd HH:mm') } catch { return '' }
}

# 展开规则路径（支持通配符，例如 "Profile *"）
function Resolve-RulePaths {
    param([string[]]$Patterns)
    $out = [System.Collections.Generic.List[string]]::new()
    foreach ($pat in @($Patterns)) {
        if (-not $pat) { continue }
        $expanded = [Environment]::ExpandEnvironmentVariables($pat)
        try {
            $found = Get-Item -Path $expanded -Force -ErrorAction SilentlyContinue
            foreach ($f in @($found)) {
                if ($f -and $out -notcontains $f.FullName) { $out.Add($f.FullName) }
            }
            if (-not $found -and (Test-Path -LiteralPath $expanded)) { $out.Add($expanded) }
        } catch { }
    }
    return $out
}

$categories = [System.Collections.Generic.List[object]]::new()
$guidanceSteps = [System.Collections.Generic.List[object]]::new()

# ============================================================
# 类别 1：个人文件（顶层文件与目录 + 敏感命名）
# ============================================================
if ($Category -in 'all', 'files') {
    $items = [System.Collections.Generic.List[object]]::new()
    $idx = 0
    $pf = $rules.personalFiles
    $roots = [System.Collections.Generic.List[string]]::new()
    foreach ($r in @($pf.roots)) {
        $resolved = Resolve-EnvPath $r
        if (Test-Path -LiteralPath $resolved -PathType Container) { $roots.Add($resolved) }
    }
    foreach ($root in $roots) {
        try {
            $children = @(Get-ChildItem -LiteralPath $root -Force -ErrorAction SilentlyContinue)
        } catch { continue }
        foreach ($c in $children) {
            try { $cName = $c.Name } catch { continue }
            if (@($pf.ignoreNames) -contains $cName.ToLower()) { continue }
            $isDir = $c.PSIsContainer
            $size = if ($isDir) { (Get-DirStats -Path $c.FullName).Bytes } else { $c.Length }
            $hitTerms = [System.Collections.Generic.List[string]]::new()
            foreach ($kw in @($pf.sensitiveKeywords)) {
                if ($cName -like "*$kw*") { $hitTerms.Add($kw) }
            }
            if (-not $isDir) {
                foreach ($ext in @($pf.sensitiveExtensions)) {
                    if ($cName -like "*$ext") { $hitTerms.Add($ext) }
                }
            }
            $sensitive = ($hitTerms.Count -gt 0)
            $reason = if ($sensitive) { '敏感命名命中：' + ($hitTerms -join ', ') } else { "个人目录 $root 顶层项目" }
            $items.Add([ordered]@{
                    id        = "files:$idx"
                    path      = $c.FullName
                    name      = $cName
                    type      = if ($isDir) { 'dir' } else { 'file' }
                    sizeBytes = [long]$size
                    size      = Format-FileSize ([double]$size)
                    modified  = $c.LastWriteTime.ToString('yyyy-MM-dd HH:mm')
                    level     = 'deletable'
                    sensitive = $sensitive
                    reason    = $reason
                })
            $idx++
        }
    }
    # 顶层个人目录本身也列入（但按黑名单不可删根，仅子项可删；列出以便用户知晓）
    $categories.Add([ordered]@{
            id       = 'files'
            name     = '个人文件'
            level    = 'deletable'
            note     = '个人目录（桌面/文档/下载/图片/音乐/视频）下命中敏感命名的文件与目录，确认后可删除'
            items    = @($items)
        })
}

# ============================================================
# 类别 2：账号凭证（可删除 + 仅指导）
# ============================================================
if ($Category -in 'all', 'secrets') {
    $items = [System.Collections.Generic.List[object]]::new()
    $script:secretIdx = 0
    $seen = [System.Collections.Generic.List[string]]::new()
    $addSecret = {
        param($Path, $Name, $Reason, $Level)
        $full = $Path
        if ($seen -contains $full) { return }
        $seen.Add($full)
        $size = Get-PathSizeSafe -Path $full
        $items.Add([ordered]@{
                id        = "secrets:$script:secretIdx"
                path      = $full
                name      = $Name
                sizeBytes = [long]$size
                size      = Format-FileSize ([double]$size)
                modified  = Get-LastWriteTimeSafe -Path $full
                level     = $Level
                reason    = $Reason
            })
        $script:secretIdx++
    }
    foreach ($s in @($rules.secrets.fixedPaths)) {
        $p = Resolve-EnvPath $s.path
        if (Test-Path -LiteralPath $p) { & $addSecret $p $s.name $s.note 'deletable' }
    }
    foreach ($s in @($rules.secrets.advisoryPaths)) {
        $p = Resolve-EnvPath $s.path
        if (Test-Path -LiteralPath $p) { & $addSecret $p $s.name $s.reason 'guidance' }
    }
    # 个人目录内递归搜索密钥/敏感扩展名
    $keySeen = [System.Collections.Generic.List[string]]::new()
    $maxDepth = [int]$rules.secrets.keySearchMaxDepth
    if ($maxDepth -lt 1) { $maxDepth = 1 }
    foreach ($r in @($rules.secrets.keySearchRoots)) {
        $root = Resolve-EnvPath $r
        if (-not (Test-Path -LiteralPath $root -PathType Container)) { continue }
        $stack = [System.Collections.Generic.Stack[object]]::new()
        $stack.Push(@($root, 0))
        while ($stack.Count -gt 0) {
            $cur = $stack.Pop()
            $dir = [string]$cur[0]; $depth = [int]$cur[1]
            if ($depth -gt $maxDepth) { continue }
            foreach ($entry in @(Get-ChildItem -LiteralPath $dir -Force -ErrorAction SilentlyContinue)) {
                $name = $entry.Name
                $matched = $false
                foreach ($p in @($rules.secrets.keyNamePatterns)) {
                    if ($name -like $p) { $matched = $true; break }
                }
                if (-not $matched -and -not $entry.PSIsContainer) {
                    foreach ($ext in @($rules.secrets.keyExtensions)) {
                        if ($name -like "*$ext") { $matched = $true; break }
                    }
                }
                if ($matched) {
                    if ($keySeen -notcontains $entry.FullName) {
                        $keySeen.Add($entry.FullName)
                        & $addSecret $entry.FullName $name '密钥/凭证/敏感配置文件（可能含 token 或私钥）' 'deletable'
                    }
                } elseif ($entry.PSIsContainer) {
                    # 跳过符号链接/挂载点（防环路）与明显无关的大目录
                    if (($entry.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) { continue }
                    if ($entry.Name -in '.git', 'node_modules', 'dist', 'build', '.venv', 'venv') { continue }
                    $stack.Push(@($entry.FullName, $depth + 1))
                }
            }
        }
    }
    $categories.Add([ordered]@{
            id       = 'secrets'
            name     = '账号凭证'
            level    = 'deletable'
            note     = '.ssh/.aws/.npmrc 等凭证与个人目录内密钥文件可确认删除；.claude/.dsh 仅指导（删除会破坏本工具）'
            items    = @($items)
        })
}

# ============================================================
# 类别 3/4/5：浏览器 / 应用 / 系统痕迹（只检测 + 指导）
# ============================================================
function Add-GuidanceCategory {
    param([string]$CatId, [string]$CatName, [string]$Note, $RuleItems, [switch]$WithFiles)
    if (-not $RuleItems) { return }
    $items = [System.Collections.Generic.List[object]]::new()
    $idx = 0
    foreach ($ri in @($RuleItems)) {
        $foundAny = $false
        $totalBytes = [long]0
        $paths = [System.Collections.Generic.List[string]]::new()
        $hits = [System.Collections.Generic.List[string]]::new()
        foreach ($pat in @($ri.paths)) {
            foreach ($p in @(Resolve-RulePaths @($pat))) {
                if ($paths -notcontains $p) { $paths.Add($p) }
            }
        }
        if ($WithFiles) {
            foreach ($base in $paths) {
                foreach ($fn in @($ri.files)) {
                    $fp = Join-Path $base $fn
                    if (Test-Path -LiteralPath $fp) {
                        $foundAny = $true
                        $ln = (Get-Item -LiteralPath $fp -Force).Length
                        $totalBytes += $ln
                        $hits.Add($fn)
                    }
                }
            }
            if ($hits.Count -gt 0) {
                $foundAny = $true
            }
        } else {
            foreach ($p in $paths) {
                if (Test-Path -LiteralPath $p) {
                    $foundAny = $true
                    $totalBytes += (Get-PathSizeSafe -Path $p)
                }
            }
        }
        if (-not $foundAny) { continue }
        $items.Add([ordered]@{
                id        = "${CatId}:$idx"
                name      = $ri.name
                status    = 'detected'
                paths     = @($paths)
                sizeBytes = [long]$totalBytes
                size      = Format-FileSize ([double]$totalBytes)
                detected  = @($hits)
                level     = 'guidance'
                steps     = @($ri.steps)
                reason    = '检测到相关痕迹；请在软件内退出登录并清理数据（脚本不直接删除）'
            })
        $idx++
    }
    $categories.Add([ordered]@{
            id       = $CatId
            name     = $CatName
            level    = 'guidance'
            note     = $Note
            items    = @($items)
        })
}

if ($Category -in 'all', 'browser') {
    Add-GuidanceCategory -CatId 'browser' -CatName '浏览器痕迹' -Note '检测浏览器历史/密码/Cookie/书签；请在浏览器内清理（脚本不删数据库文件）' -RuleItems $rules.browser.items -WithFiles
}
if ($Category -in 'all', 'apps') {
    Add-GuidanceCategory -CatId 'apps' -CatName '聊天与网盘' -Note '检测微信/QQ/钉钉/飞书/网盘/OneDrive 数据目录；请在软件内退出登录并清理' -RuleItems $rules.apps.items
}
if ($Category -in 'all', 'traces') {
    Add-GuidanceCategory -CatId 'traces' -CatName '系统痕迹' -Note '最近文件/跳转列表/凭据管理器/运行历史等；按步骤手动清理' -RuleItems $rules.traces.items
}

# ============================================================
# 汇总输出
# ============================================================
$summary = [System.Collections.Generic.List[object]]::new()
$deletableCount = 0; $guidanceCount = 0; $deletableBytes = [long]0
foreach ($cat in $categories) {
    $catBytes = [long]0
    foreach ($it in $cat.items) { $catBytes += [long]$it.sizeBytes }
    if ($cat.level -eq 'deletable') { $deletableCount += $cat.items.Count; $deletableBytes += $catBytes } else { $guidanceCount += $cat.items.Count }
    $summary.Add([ordered]@{
            id       = $cat.id
            name     = $cat.name
            level    = $cat.level
            count    = $cat.items.Count
            sizeBytes = $catBytes
            size     = Format-FileSize ([double]$catBytes)
        })
}

$result = [ordered]@{
    status     = 'scanned'
    generatedAt = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
    user       = $env:USERNAME
    computer   = $env:COMPUTERNAME
    summary    = @($summary)
    stats      = [ordered]@{
        categories      = $categories.Count
        deletableCount  = $deletableCount
        guidanceCount   = $guidanceCount
        deletableBytes  = [long]$deletableBytes
        deletableSize   = Format-FileSize ([double]$deletableBytes)
    }
    guidance   = [ordered]@{
        note  = '浏览器/聊天工具/系统痕迹请按 steps 手动清理；脚本只对 deletable 项执行删除'
        items = @($categories | Where-Object { $_.level -eq 'guidance' } | ForEach-Object { $_.items })
    }
    categories = @($categories)
}

if ($Json) {
    Write-JsonResult -Data $result
} else {
    Write-Host '========================================'
    Write-Host '离职交还电脑前 · 个人隐私体检报告'
    Write-Host "用户: $($env:USERNAME)  电脑: $($env:COMPUTERNAME)"
    Write-Host "时间: $($result.generatedAt)"
    Write-Host '========================================'
    foreach ($cat in $categories) {
        Write-Host ''
        Write-Host "【$($cat.name)】处理方式: $(if ($cat.level -eq 'deletable') { '可确认删除' } else { '仅检测+指导' })  （$($cat.items.Count) 项）"
        Write-Host "  $($cat.note)"
        $n = 0
        foreach ($it in $cat.items) {
            if ($n -ge 30) { Write-Host "  ...（另有 $($cat.items.Count - $n) 项，完整清单用 -Json 查看）"; break }
            if ($cat.level -eq 'deletable') {
                Write-Host ("  [{0}] {1}  {2}  {3}" -f $it.id, $it.path, $it.size, $it.reason)
            } else {
                Write-Host ("  [{0}] {1}  {2}" -f $it.id, $it.name, $it.size)
                foreach ($st in @($it.steps)) { Write-Host "       - $st" }
            }
            $n++
        }
    }
    Write-Host ''
    Write-Host "可确认删除: $deletableCount 项，共 $(Format-FileSize ([double]$deletableBytes))"
    Write-Host "仅检测指导: $guidanceCount 项"
    Write-Host '提示: 使用 privacy-scan.ps1 -Json 获取完整机器可读结果，供 privacy-clean.ps1 选择清理'
}
exit 0
