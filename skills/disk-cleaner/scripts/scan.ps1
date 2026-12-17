# disk-cleaner 扫描引擎
#Requires -Version 5.1
param(
    [ValidateSet('junk', 'devcache', 'appcache', 'bigfiles', 'dup', 'all')]
    [string]$Mode = 'all',
    [string]$Drive,
    [int]$MinSizeMB = 100,
    [int]$TopN = 20,
    [string]$Path,
    [switch]$Json
)

$ErrorActionPreference = 'SilentlyContinue'
. (Join-Path $PSScriptRoot '_lib.ps1')

$rulesPath = Join-Path (Split-Path $PSScriptRoot -Parent) 'config\rules.json'
$rules = Get-Content $rulesPath -Raw -Encoding UTF8 | ConvertFrom-Json

function Get-TargetDrives {
    param([string]$DriveParam)
    if ($DriveParam) {
        return $DriveParam.Split(',') | ForEach-Object {
            $letter = $_.Trim().TrimEnd(':').ToUpper() + ':\'
            if (Test-Path $letter) { $letter }
        }
    }
    return [System.IO.DriveInfo]::GetDrives() |
        Where-Object { $_.DriveType -eq 'Fixed' -and $_.IsReady } |
        ForEach-Object { $_.Name }
}

# 手工 DFS 文件枚举：拒绝访问的子树跳过不中断
function Get-AllFiles {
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

# 递归查找名称命中的缓存目录（命中后不再深入）
function Find-CacheDirs {
    param([string]$Root, [string[]]$Names)
    $found = [System.Collections.Generic.List[string]]::new()
    $stack = [System.Collections.Generic.Stack[string]]::new()
    $stack.Push($Root)
    while ($stack.Count -gt 0) {
        $dir = $stack.Pop()
        try {
            foreach ($d in [System.IO.Directory]::EnumerateDirectories($dir)) {
                $name = [System.IO.Path]::GetFileName($d)
                if ($Names -contains $name) {
                    $found.Add($d)
                } else {
                    $stack.Push($d)
                }
            }
        } catch { }
    }
    return $found
}

function New-Category {
    param([string]$Name)
    return @{ name = $Name; totalSizeMB = 0; items = @() }
}

$result = @{
    mode       = $Mode
    scannedAt  = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
    drives     = @()
    categories = @()
    bigFiles   = @()
    folders    = @()
    dupGroups  = $null
    skipped    = @()
}

$wantJunk  = $Mode -in 'junk', 'all'
$wantDev   = $Mode -in 'devcache', 'all'
$wantApp   = $Mode -in 'appcache', 'all'
$wantBig   = $Mode -in 'bigfiles', 'all'
$wantDup   = $Mode -in 'dup', 'all'

# ---------- 系统垃圾 ----------
if ($wantJunk) {
    $cat = New-Category '系统垃圾'
    foreach ($r in $rules.junkRules) {
        $p = Resolve-EnvPath $r.path
        if (Test-Path -LiteralPath $p) {
            $st = Get-DirStats -Path $p
            $note = $null
            if ($r.PSObject.Properties['note']) { $note = $r.note }
            $cat.items += @{ path = $p; sizeMB = [math]::Round($st.Bytes / 1MB, 2); fileCount = $st.Files; risk = $r.risk; maxAgeDays = $r.maxAgeDays; note = $note }
            $cat.totalSizeMB += [math]::Round($st.Bytes / 1MB, 2)
        }
    }
    $result.categories += $cat
}

# ---------- 开发缓存 ----------
if ($wantDev) {
    $cat = New-Category '开发缓存'
    foreach ($p in $rules.devCacheRules.paths) {
        $rp = Resolve-EnvPath $p
        if (Test-Path -LiteralPath $rp) {
            $st = Get-DirStats -Path $rp
            $cat.items += @{ path = $rp; sizeMB = [math]::Round($st.Bytes / 1MB, 2); fileCount = $st.Files; risk = 'confirm' }
            $cat.totalSizeMB += [math]::Round($st.Bytes / 1MB, 2)
        }
    }
    foreach ($root in $(if ($Path) { @((Resolve-EnvPath $Path)) } else { (Get-TargetDrives $Drive) })) {
        foreach ($d in (Find-CacheDirs -Root $root -Names $rules.devCacheRules.dirNames)) {
            if ($d -like "$env:LOCALAPPDATA*") { continue }
            $st = Get-DirStats -Path $d
            $cat.items += @{ path = $d; sizeMB = [math]::Round($st.Bytes / 1MB, 2); fileCount = $st.Files; risk = 'confirm' }
            $cat.totalSizeMB += [math]::Round($st.Bytes / 1MB, 2)
        }
    }
    $cat.items = @($cat.items | Sort-Object { -($_.sizeMB) })
    $result.categories += $cat
}

# ---------- 应用缓存（只列出） ----------
if ($wantApp) {
    $cat = New-Category '应用缓存（只列出，不自动清理）'
    foreach ($r in $rules.appCacheRules) {
        $p = Resolve-EnvPath $r.path
        if (Test-Path -LiteralPath $p) {
            $st = Get-DirStats -Path $p
            $cat.items += @{ path = $p; sizeMB = [math]::Round($st.Bytes / 1MB, 2); fileCount = $st.Files; risk = 'readonly' }
            $cat.totalSizeMB += [math]::Round($st.Bytes / 1MB, 2)
        }
    }
    $result.categories += $cat
}

# ---------- 大文件排行 ----------
$result.drives = @(Get-TargetDrives $Drive)
if ($wantBig) {
    $minBytes = [long]($MinSizeMB * 1MB)
    $all = [System.Collections.Generic.List[object]]::new()
    foreach ($drv in $(if ($Path) { @((Resolve-EnvPath $Path)) } else { (Get-TargetDrives $Drive) })) {
        foreach ($f in (Get-AllFiles -Root $drv)) {
            try {
                $fi = [System.IO.FileInfo]::new($f)
                if ($fi.Length -ge $minBytes) { $all.Add($fi) }
            } catch { }
        }
    }
    $result.bigFiles = @($all | Sort-Object Length -Descending | Select-Object -First $TopN | ForEach-Object {
        @{ path = $_.FullName; sizeMB = [math]::Round($_.Length / 1MB, 2) }
    })
    $result.folders = @($all | Group-Object { Split-Path $_.FullName -Parent } |
        ForEach-Object { @{ path = $_.Name; sizeMB = [math]::Round(($_.Group | Measure-Object Length -Sum).Sum / 1MB, 2); count = $_.Count } } |
        Sort-Object { -$_.sizeMB } | Select-Object -First $TopN)
}

# ---------- 重复文件（转发 dupfind.ps1） ----------
if ($wantDup) {
    if (-not $Path) {
        $result.skipped += 'dup 模式需要 -Path 指定扫描目录'
    } else {
        $dupScript = Join-Path $PSScriptRoot 'dupfind.ps1'
        $dupRaw = & $dupScript -Path $Path 2>$null
        $result.dupGroups = ($dupRaw -join "`n" | ConvertFrom-Json)
    }
}

if ($Json) {
    Write-JsonResult -Data $result
    exit 0
}

# 人类可读输出
Write-Host "===== disk-cleaner 扫描报告 ($($result.scannedAt)) ====="
foreach ($c in $result.categories) {
    Write-Host ""
    Write-Host ("【{0}】可释放约 {1} MB" -f $c.name, $c.totalSizeMB)
    foreach ($i in $c.items) {
        Write-Host ("  [{0}] {1}  {2} MB  {3} 个文件" -f $i.risk, $i.path, $i.sizeMB, $i.fileCount)
    }
}
if ($result.bigFiles.Count -gt 0) {
    Write-Host ""
    Write-Host "【大文件 Top $($result.bigFiles.Count)】(> $MinSizeMB MB)"
    foreach ($f in $result.bigFiles) {
        Write-Host ("  {0}  {1} MB" -f $f.path, $f.sizeMB)
    }
}
if ($result.dupGroups) {
    Write-Host ""
    Write-Host ("【重复文件】{0} 组，浪费 {1} MB" -f $result.dupGroups.groups.Count, $result.dupGroups.wastedMB)
}
exit 0
