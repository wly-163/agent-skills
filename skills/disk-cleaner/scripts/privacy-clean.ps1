# disk-cleaner 隐私清理（离职交还电脑前：仅删除扫描清单中用户选中的 deletable 项）
#Requires -Version 5.1
param(
    [string]$FromJson,
    [string]$Select,
    [switch]$Confirmed,
    [switch]$Permanent,
    [string]$Report
)

$ErrorActionPreference = 'SilentlyContinue'
. (Join-Path $PSScriptRoot '_lib.ps1')

$rulesPath = Join-Path (Split-Path $PSScriptRoot -Parent) 'config\privacy-rules.json'
if (-not (Test-Path -LiteralPath $rulesPath)) {
    Write-Host "缺少规则文件: $rulesPath"
    exit 1
}
$rules = Get-Content -LiteralPath $rulesPath -Raw -Encoding UTF8 | ConvertFrom-Json

if (-not $FromJson) {
    Write-Host '请用 -FromJson 指定 privacy-scan.ps1 -Json 的输出文件'
    exit 1
}
if (-not (Test-Path -LiteralPath $FromJson)) {
    Write-Host "找不到扫描结果文件: $FromJson"
    exit 1
}
if (-not $Select) {
    Write-Host '请用 -Select 指定要删除的项，例如 -Select "files:0,files:2,secrets:1" 或 -Select files,secrets 或 -Select all'
    exit 1
}

$scan = Get-Content -LiteralPath $FromJson -Raw -Encoding UTF8 | ConvertFrom-Json

# 收集扫描中全部项，按 id 索引
$allItems = @{}
$catItems = @{}
foreach ($cat in @($scan.categories)) {
    $list = [System.Collections.Generic.List[object]]::new()
    foreach ($it in @($cat.items)) {
        $allItems[[string]$it.id] = @{ category = $cat.id; item = $it }
        $list.Add($it)
    }
    $catItems[[string]$cat.id] = $list
}

# 解析选择
$selected = [System.Collections.Generic.List[object]]::new()
$selectErrors = [System.Collections.Generic.List[object]]::new()
$tokens = @($Select.Split(',') | ForEach-Object { $_.Trim() } | Where-Object { $_ })
foreach ($tok in $tokens) {
    if ($tok -eq 'all') {
        foreach ($k in $allItems.Keys) {
            $entry = $allItems[$k]
            if ($entry.item.level -ne 'deletable') { continue }
            if ($selected | Where-Object { $_.id -eq $k } | Select-Object -First 1) { continue }
            $selected.Add($entry.item)
        }
    } elseif ($tok -match '^[a-z]+:\d+$') {
        if (-not $allItems.ContainsKey($tok)) {
            $selectErrors.Add(@{ select = $tok; reason = '扫描清单中不存在该项' })
            continue
        }
        $entry = $allItems[$tok]
        if ($entry.item.level -ne 'deletable') {
            $selectErrors.Add(@{ select = $tok; reason = '该项为仅检测指导（guidance），不可删除' })
            continue
        }
        if ($selected | Where-Object { $_.id -eq $tok } | Select-Object -First 1) { continue }
        $selected.Add($entry.item)
    } elseif ($catItems.ContainsKey($tok)) {
        foreach ($it in $catItems[$tok]) {
            if ($it.level -ne 'deletable') {
                $selectErrors.Add(@{ select = $tok; reason = "类别 $tok 为仅检测指导，不可删除" })
                continue
            }
            if ($selected | Where-Object { $_.id -eq $it.id } | Select-Object -First 1) { continue }
            $selected.Add($it)
        }
    } else {
        $selectErrors.Add(@{ select = $tok; reason = '无法识别：既不是 item id（如 files:0）也不是可删除类别（files/secrets）' })
    }
}

# 路径合法性复验（防止扫描结果被篡改后删除任意路径）
function Get-RuleRoots {
    param([string[]]$RootPatterns)
    $res = [System.Collections.Generic.List[string]]::new()
    foreach ($r in @($RootPatterns)) {
        if (-not $r) { continue }
        $p = [Environment]::ExpandEnvironmentVariables($r)
        try { $p = [System.IO.Path]::GetFullPath($p) } catch { continue }
        $res.Add($p.TrimEnd('\'))
    }
    return $res
}

function Test-ReparsePointDeep {
    param([string]$Path)
    $fi = Get-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue
    if (-not $fi) { return $false }
    if (($fi.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) { return $true }
    if (-not $fi.PSIsContainer) { return $false }
    $stack = [System.Collections.Generic.Stack[string]]::new()
    $stack.Push($Path)
    $n = 0
    while ($stack.Count -gt 0) {
        $dir = $stack.Pop()
        $n++
        if ($n -gt 5000) { return $true }  # 项太多，保守视为不安全
        try {
            foreach ($e in [System.IO.Directory]::EnumerateFileSystemEntries($dir)) {
                $eFi = Get-Item -LiteralPath $e -Force -ErrorAction SilentlyContinue
                if (-not $eFi) { continue }
                if (($eFi.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) { return $true }
                if ($eFi.PSIsContainer) { $stack.Push($e) }
            }
        } catch { }
    }
    return $false
}

$personalRoots = Get-RuleRoots -RootPatterns $rules.personalFiles.roots
$secretFixed = [System.Collections.Generic.List[string]]::new()
foreach ($s in @($rules.secrets.fixedPaths)) {
    $p = Resolve-EnvPath $s.path
    $secretFixed.Add($p.TrimEnd('\'))
}
$secretAdvisory = [System.Collections.Generic.List[string]]::new()
foreach ($s in @($rules.secrets.advisoryPaths)) {
    $p = Resolve-EnvPath $s.path
    $secretAdvisory.Add($p.TrimEnd('\'))
}
$keyRoots = Get-RuleRoots -RootPatterns $rules.secrets.keySearchRoots
$keyPatterns = @($rules.secrets.keyNamePatterns)
$keyExts = @($rules.secrets.keyExtensions)

function Test-PrivateDeleteTarget {
    param($Item)
    $id = [string]$Item.id
    $level = [string]$Item.level
    $path = [string]$Item.path
    if ($level -ne 'deletable') { return @{ ok = $false; reason = 'guidance（仅检测指导项不可删除）' } }
    if (-not $path) { return @{ ok = $false; reason = '路径为空' } }
    try { $full = [System.IO.Path]::GetFullPath($path) } catch { return @{ ok = $false; reason = '路径无法解析' } }
    if (Test-ProtectedPath -Path $full) { return @{ ok = $false; reason = '硬黑名单（protected）' } }
    $fullTrim = $full.TrimEnd('\')

    if ($id -like 'files:*') {
        # 必须是个人根目录的直接子项（不能是根目录本身）
        $parent = Split-Path $fullTrim -Parent
        if (-not $parent) { return @{ ok = $false; reason = '不在个人目录内' } }
        $parentTrim = $parent.TrimEnd('\')
        $okRoot = $false
        foreach ($r in $personalRoots) {
            if ($parentTrim.Equals($r, [StringComparison]::OrdinalIgnoreCase)) { $okRoot = $true; break }
        }
        if (-not $okRoot) { return @{ ok = $false; reason = '不在个人目录（桌面/文档/下载/图片/音乐/视频）顶层范围内' } }
        if ($personalRoots -contains $fullTrim) { return @{ ok = $false; reason = '个人目录根禁止删除' } }
    } elseif ($id -like 'secrets:*') {
        $isFixed = $false
        foreach ($sf in $secretFixed) {
            if ($fullTrim.Equals($sf, [StringComparison]::OrdinalIgnoreCase)) { $isFixed = $true; break }
        }
        if ($isFixed) { return @{ ok = $true; reason = '' } }
        foreach ($sa in $secretAdvisory) {
            if ($fullTrim.Equals($sa, [StringComparison]::OrdinalIgnoreCase)) { return @{ ok = $false; reason = '该凭证目录仅供指导（删除会破坏本工具）' } }
        }
        # 密钥文件：必须在 keySearchRoots 之下，且名称命中密钥规则
        $inKeyRoot = $false
        foreach ($kr in $keyRoots) {
            if ($fullTrim.StartsWith(($kr + '\'), [StringComparison]::OrdinalIgnoreCase)) { $inKeyRoot = $true; break }
        }
        if (-not $inKeyRoot) { return @{ ok = $false; reason = '不在密钥搜索目录范围内' } }
        $name = Split-Path $fullTrim -Leaf
        $matched = $false
        foreach ($p in $keyPatterns) {
            if ($name -like $p) { $matched = $true; break }
        }
        if (-not $matched) {
            foreach ($ext in $keyExts) {
                if ($name -like "*$ext") { $matched = $true; break }
            }
        }
        if (-not $matched) { return @{ ok = $false; reason = '文件名不符合密钥/凭证规则' } }
    } else {
        return @{ ok = $false; reason = "类别 $id 不支持删除" }
    }

    if (Test-ReparsePointDeep -Path $full) {
        return @{ ok = $false; reason = '路径本身或其子项包含符号链接/挂载点，请手动确认后处理' }
    }
    if (-not (Test-Path -LiteralPath $full)) {
        return @{ ok = $false; reason = '不存在（可能已被清理）' }
    }
    return @{ ok = $true; reason = '' }
}

# 复验 + 分流
$rejected = [System.Collections.Generic.List[object]]::new()
$candidates = [System.Collections.Generic.List[object]]::new()
foreach ($se in $selectErrors) { $rejected.Add(@{ id = ''; path = ''; reason = "选择项 $($se.select)：$($se.reason)" }) }
foreach ($it in $selected) {
    $v = Test-PrivateDeleteTarget -Item $it
    if ($v.ok) {
        $size = [long]$it.sizeBytes
        $item = Get-Item -LiteralPath $it.path -Force -ErrorAction SilentlyContinue
        if ($item) {
            if ($item.PSIsContainer) { $size = (Get-DirStats -Path $item.FullName).Bytes } else { $size = $item.Length }
        }
        $candidates.Add(@{ id = $it.id; path = $it.path; size = $size; name = $it.name; reason = $it.reason })
    } else {
        $rejected.Add(@{ id = $it.id; path = $it.path; reason = $v.reason })
    }
}

# 确认闸门
if (-not $Confirmed) {
    $totalBytes = [long]0
    foreach ($c in $candidates) { $totalBytes += [long]$c.size }
    if ($Report) {
        Write-Host "待删除 $($candidates.Count) 项，共 $(Format-FileSize ([double]$totalBytes))（等待确认，未执行）"
        Write-Host '确认后请在原命令基础上加 -Confirmed 重入'
        if ($rejected.Count -gt 0) {
            Write-Host '以下项被拒绝:'
            foreach ($r in $rejected) { Write-Host "  - $($r.path) ($($r.reason))" }
        }
        exit 2
    }
    Write-JsonResult -Data ([ordered]@{
            status      = 'waiting-confirmation'
            message     = '以下目标待清理，确认后带 -Confirmed 重入执行'
            count       = $candidates.Count
            totalBytes  = [long]$totalBytes
            totalSize   = Format-FileSize ([double]$totalBytes)
            wouldDelete = @($candidates)
            rejected    = @($rejected)
        })
    exit 2
}

# 执行删除（默认回收站）
$deleted = [System.Collections.Generic.List[object]]::new()
$skipped = [System.Collections.Generic.List[object]]::new()
foreach ($c in $candidates) {
    $r = Invoke-SafeDelete -Path $c.path -Permanent:$Permanent
    if ($r.success) {
        $deleted.Add(@{ id = $c.id; path = $r.path; freed = [long]$r.freed; recycled = [bool]$r.recycled })
    } elseif ($r.reason -eq 'notfound') {
        $skipped.Add(@{ id = $c.id; path = $c.path; reason = '不存在（可能已被清理）' })
    } elseif ($r.reason -like 'error:*') {
        $skipped.Add(@{ id = $c.id; path = $c.path; reason = $r.reason })
    } else {
        $rejected.Add(@{ id = $c.id; path = $c.path; reason = $r.reason })
    }
}

$freedBytes = [long]0
foreach ($d in $deleted) { $freedBytes += [long]$d.freed }

# 指导项（只展示，不执行）
$guidanceList = [System.Collections.Generic.List[object]]::new()
if ($scan.guidance -and $scan.guidance.items) {
    foreach ($g in @($scan.guidance.items)) {
        if ($g -and $g.name) {
            $guidanceList.Add(@{ id = $g.id; name = $g.name; size = $g.size; steps = @($g.steps); paths = @($g.paths) })
        }
    }
}

$summary = [ordered]@{
    status     = 'done'
    generatedAt = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
    freedBytes = [long]$freedBytes
    freed      = Format-FileSize ([double]$freedBytes)
    deleted    = @($deleted)
    skipped    = @($skipped)
    rejected   = @($rejected)
    guidance   = @($guidanceList)
    message    = '删除完成；被检测到但未删除的浏览器/聊天/系统痕迹请按 guidance 步骤手动清理'
}

if ($Report) {
    $sb = [System.Text.StringBuilder]::new()
    [void]$sb.AppendLine('# disk-cleaner 隐私清理报告（离职交还电脑前）')
    [void]$sb.AppendLine('')
    [void]$sb.AppendLine("- 时间: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')")
    [void]$sb.AppendLine("- 用户: $($env:USERNAME)  电脑: $($env:COMPUTERNAME)")
    [void]$sb.AppendLine("- 方式: $(if ($Permanent) { '永久删除' } else { '移入回收站（可恢复）' })")
    [void]$sb.AppendLine('')
    [void]$sb.AppendLine('## 已删除')
    [void]$sb.AppendLine('')
    [void]$sb.AppendLine("总计 **$(Format-FileSize ([double]$freedBytes))**（成功 $($deleted.Count) 项）")
    [void]$sb.AppendLine('')
    foreach ($d in $deleted) { [void]$sb.AppendLine("- $($d.path)（$(Format-FileSize ([double]$d.freed))，$(if ($d.recycled) { '已入回收站' } else { '永久删除' })）") }
    if ($deleted.Count -eq 0) { [void]$sb.AppendLine('- 无') }
    [void]$sb.AppendLine('')
    [void]$sb.AppendLine('## 跳过')
    [void]$sb.AppendLine('')
    foreach ($s in $skipped) { [void]$sb.AppendLine("- $($s.path)（$($s.reason)）") }
    if ($skipped.Count -eq 0) { [void]$sb.AppendLine('- 无') }
    [void]$sb.AppendLine('')
    [void]$sb.AppendLine('## 拒绝')
    [void]$sb.AppendLine('')
    foreach ($rj in $rejected) { [void]$sb.AppendLine("- $($rj.path)（$($rj.reason)）") }
    if ($rejected.Count -eq 0) { [void]$sb.AppendLine('- 无') }
    [void]$sb.AppendLine('')
    [void]$sb.AppendLine('## 仅检测项的手动清理步骤')
    [void]$sb.AppendLine('')
    if ($guidanceList.Count -eq 0) {
        [void]$sb.AppendLine('- 无')
    } else {
        foreach ($g in $guidanceList) {
            [void]$sb.AppendLine("### $($g.name)")
            [void]$sb.AppendLine('')
            foreach ($st in @($g.steps)) { [void]$sb.AppendLine("1. $st") }
            [void]$sb.AppendLine('')
        }
    }
    [System.IO.File]::WriteAllText($Report, $sb.ToString(), [System.Text.UTF8Encoding]::new($true))
    Write-Host "报告已写入: $Report"
    Write-Host "释放 $(Format-FileSize ([double]$freedBytes))；删除 $($deleted.Count) 项；跳过 $($skipped.Count) 项；拒绝 $($rejected.Count) 项"
    if ($deleted.Count -eq 0 -and $rejected.Count -gt 0) { exit 3 }
    exit 0
}

Write-JsonResult -Data $summary
if ($deleted.Count -eq 0 -and $rejected.Count -gt 0) { exit 3 }
exit 0
