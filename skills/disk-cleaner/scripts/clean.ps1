# disk-cleaner 清理引擎（黑名单闸门 + 确认闸门 + 回收站兜底 + 报告）
#Requires -Version 5.1
param(
    [string]$Path,
    [string]$FromJson,
    [ValidateSet('junk', 'devcache', '')]
    [string]$Mode = '',
    [switch]$Quick,
    [switch]$Confirmed,
    [switch]$Permanent,
    [string]$Report
)

$ErrorActionPreference = 'SilentlyContinue'
. (Join-Path $PSScriptRoot '_lib.ps1')

$rulesPath = Join-Path (Split-Path $PSScriptRoot -Parent) 'config\rules.json'
$rules = Get-Content $rulesPath -Raw -Encoding UTF8 | ConvertFrom-Json

$rejected = [System.Collections.Generic.List[object]]::new()
$skipped  = [System.Collections.Generic.List[object]]::new()
$deleted  = [System.Collections.Generic.List[object]]::new()
$pending  = [System.Collections.Generic.List[object]]::new()

# 递归收集文件
function Get-FilesRecursive {
    param([string]$Root)
    $files = [System.Collections.Generic.List[string]]::new()
    $stack = [System.Collections.Generic.Stack[string]]::new()
    $stack.Push($Root)
    while ($stack.Count -gt 0) {
        $dir = $stack.Pop()
        try {
            foreach ($f in [System.IO.Directory]::EnumerateFiles($dir)) { $files.Add($f) }
            foreach ($d in [System.IO.Directory]::EnumerateDirectories($dir)) { $stack.Push($d) }
        } catch { }
    }
    return $files
}

# 目标项结构：path + risk（safe/confirm）+ 原因备注
$candidates = [System.Collections.Generic.List[object]]::new()

# ---------- 收集目标 ----------
if ($Quick) {
    # Quick 模式：仅 risk=safe 规则，文件龄期 >= maxAgeDays
    $safeRules = @($rules.junkRules | Where-Object { $_.risk -eq 'safe' })
    $roots = [System.Collections.Generic.List[string]]::new()
    if ($Mode -eq 'junk' -or (-not $Path -and -not $Mode)) {
        foreach ($r in $safeRules) { $roots.Add((Resolve-EnvPath $r.path)) }
    } elseif ($Path) {
        $roots.Add((Resolve-EnvPath $Path))
    }
    foreach ($root in $roots) {
        if (-not (Test-Path -LiteralPath $root)) { continue }
        foreach ($f in (Get-FilesRecursive -Root $root)) {
            try {
                $fi = [System.IO.FileInfo]::new($f)
                $age = ((Get-Date) - $fi.LastWriteTime).TotalDays
                if ($age -ge 7) {
                    $candidates.Add(@{ path = $f; size = $fi.Length; risk = 'safe'; note = "龄期 $([int]$age) 天" })
                }
            } catch { }
        }
    }
} elseif ($FromJson) {
    # 从扫描结果 JSON 取目标（排除 readonly/protected）
    $scan = Get-Content $FromJson -Raw -Encoding UTF8 | ConvertFrom-Json
    foreach ($cat in $scan.categories) {
        foreach ($item in $cat.items) {
            if ($item.risk -in 'readonly', 'protected') { continue }
            $size = [long]($item.sizeMB * 1MB)
            $candidates.Add(@{ path = $item.path; size = $size; risk = $item.risk; note = $cat.name })
        }
    }
} elseif ($Path) {
    # 直接指定路径：清理该路径本身
    $rp = Resolve-EnvPath $Path
    if (Test-ProtectedPath -Path $rp) {
        # 黑名单路径直接标记为拒收，不做 Get-DirStats（避免统计 C:\Windows 等大目录卡住）
        $candidates.Add(@{ path = $rp; size = [long]0; risk = 'protected'; note = '直接指定（黑名单）' })
    } elseif (Test-Path -LiteralPath $rp) {
        $fi = Get-Item -LiteralPath $rp -Force
        $size = if ($fi.PSIsContainer) { (Get-DirStats -Path $rp).Bytes } else { $fi.Length }
        $candidates.Add(@{ path = $rp; size = $size; risk = 'confirm'; note = '直接指定' })
    } else {
        Write-Host "路径不存在: $rp"
        exit 1
    }
} else {
    Write-Host "请指定 -Path / -FromJson / -Mode（Quick 模式）"
    exit 1
}

# ---------- 黑名单闸门 ----------
foreach ($c in $candidates) {
    if (Test-ProtectedPath -Path $c.path) {
        $rejected.Add(@{ path = $c.path; reason = 'protected（硬黑名单）' })
    }
}
foreach ($r in @($rejected)) {
    for ($i = $candidates.Count - 1; $i -ge 0; $i--) {
        if ($candidates[$i].path -eq $r.path) { $candidates.RemoveAt($i) }
    }
}

# ---------- 确认闸门 ----------
if (-not $Confirmed) {
    foreach ($c in $candidates) { $pending.Add(@{ path = $c.path; size = $c.size; risk = $c.risk; note = $c.note }) }
    $totalBytes = [long]0
    foreach ($p in $pending) { $totalBytes += [long]$p.size }
    if (-not $Report) {
        Write-JsonResult -Data @{
            status      = 'waiting-confirmation'
            message     = '以下目标待清理，确认后带 -Confirmed 重入执行'
            count       = $pending.Count
            totalBytes  = $totalBytes
            wouldDelete = $pending
            rejected    = $rejected
        }
    } else {
        Write-Host "待清理 $($pending.Count) 项，共 $(Format-FileSize $totalBytes)（等待确认，未执行）"
    }
    exit 2
}

# ---------- 执行删除（默认回收站） ----------
foreach ($c in $candidates) {
    $r = Invoke-SafeDelete -Path $c.path -Permanent:$Permanent
    if ($r.success) {
        $deleted.Add(@{ path = $r.path; freed = $r.freed; recycled = $r.recycled })
    } elseif ($r.reason -eq 'notfound') {
        $skipped.Add(@{ path = $c.path; reason = '不存在（可能已被清理）' })
    } elseif ($r.reason -like 'error:*') {
        $skipped.Add(@{ path = $c.path; reason = $r.reason })
    } else {
        $rejected.Add(@{ path = $c.path; reason = $r.reason })
    }
}

$freedBytes = [long]0
foreach ($d in $deleted) { $freedBytes += [long]$d.freed }
$summary = @{
    status     = 'done'
    freedBytes = $freedBytes
    freed      = Format-FileSize $freedBytes
    deleted    = $deleted
    skipped    = $skipped
    rejected   = $rejected
}

# ---------- 报告 ----------
if ($Report) {
    $sb = [System.Text.StringBuilder]::new()
    [void]$sb.AppendLine("# disk-cleaner 清理报告")
    [void]$sb.AppendLine("")
    [void]$sb.AppendLine("- 时间: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')")
    [void]$sb.AppendLine("- 模式: $(if ($Quick) { 'Quick 白名单' } else { '确认清理' })$(if ($Permanent) { ' + 永久删除' } else { ' + 回收站兜底' })")
    [void]$sb.AppendLine("")
    [void]$sb.AppendLine("## 释放空间")
    [void]$sb.AppendLine("")
    [void]$sb.AppendLine("总计 **$(Format-FileSize $freedBytes)**（成功 $($deleted.Count) 项）")
    [void]$sb.AppendLine("")
    foreach ($d in $deleted) {
        [void]$sb.AppendLine("- $($d.path)（$(Format-FileSize $d.freed)，$(if ($d.recycled) { '已入回收站' } else { '永久删除' })）")
    }
    if ($deleted.Count -eq 0) { [void]$sb.AppendLine("- 无") }
    [void]$sb.AppendLine("")
    [void]$sb.AppendLine("## 跳过")
    [void]$sb.AppendLine("")
    foreach ($s in $skipped) { [void]$sb.AppendLine("- $($s.path)（$($s.reason)）") }
    if ($skipped.Count -eq 0) { [void]$sb.AppendLine("- 无") }
    [void]$sb.AppendLine("")
    [void]$sb.AppendLine("## 拒绝")
    [void]$sb.AppendLine("")
    foreach ($rj in $rejected) { [void]$sb.AppendLine("- $($rj.path)（$($rj.reason)）") }
    if ($rejected.Count -eq 0) { [void]$sb.AppendLine("- 无") }
    [System.IO.File]::WriteAllText($Report, $sb.ToString(), [System.Text.UTF8Encoding]::new($true))
    Write-Host "报告已写入: $Report"
    Write-Host "释放 $(Format-FileSize $freedBytes)，删除 $($deleted.Count) 项，跳过 $($skipped.Count)，拒绝 $($rejected.Count)"
    if ($deleted.Count -eq 0 -and $rejected.Count -gt 0) { exit 3 }
    exit 0
}

Write-JsonResult -Data $summary
# 有目标但全部被拒绝 -> 非零退出码
if ($deleted.Count -eq 0 -and $rejected.Count -gt 0) { exit 3 }
exit 0
