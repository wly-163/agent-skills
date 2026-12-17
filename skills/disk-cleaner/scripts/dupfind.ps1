# disk-cleaner 重复文件检测（三级漏斗：同大小 -> 采样哈希 -> 全量 MD5）
#Requires -Version 5.1
param(
    [Parameter(Mandatory)][string]$Path,
    [switch]$Json
)

$ErrorActionPreference = 'SilentlyContinue'
. (Join-Path $PSScriptRoot '_lib.ps1')

$root = Resolve-EnvPath $Path
if (-not (Test-Path -LiteralPath $root)) {
    Write-Error "目录不存在: $root"
    exit 1
}

function Get-SampleHash {
    param([string]$File, $Sha)
    try {
        $fs = [System.IO.File]::Open($File, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
        try {
            $buf = [byte[]]::new(4096)
            $read = $fs.Read($buf, 0, $buf.Length)
            if ($read -le 0) { return $null }
            $hash = $sha.ComputeHash($buf, 0, $read)
            return ([BitConverter]::ToString($hash) -replace '-', '')
        } finally { $fs.Dispose() }
    } catch { return $null }
}

function Get-FullHash {
    param([string]$File, $Md5)
    try {
        $fs = [System.IO.File]::Open($File, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
        try {
            $hash = $Md5.ComputeHash($fs)
            return ([BitConverter]::ToString($hash) -replace '-', '')
        } finally { $fs.Dispose() }
    } catch { return $null }
}

# ---- 收集全部文件（拒绝访问子树跳过） ----
$allFiles = [System.Collections.Generic.List[object]]::new()
$stack = [System.Collections.Generic.Stack[string]]::new()
$stack.Push($root)
while ($stack.Count -gt 0) {
    $dir = $stack.Pop()
    try {
        foreach ($f in [System.IO.Directory]::EnumerateFiles($dir)) {
            try {
                $fi = [System.IO.FileInfo]::new($f)
                # 0 字节文件不参与（无空间可省）
                if ($fi.Length -gt 0) { $allFiles.Add(@{ path = $f; length = $fi.Length }) }
            } catch { }
        }
        foreach ($d in [System.IO.Directory]::EnumerateDirectories($dir)) { $stack.Push($d) }
    } catch { }
}

$skipped = [System.Collections.Generic.List[string]]::new()

# ---- 第一级：按字节大小分组 ----
$bySize = @{}
foreach ($f in $allFiles) {
    if (-not $bySize.ContainsKey($f.length)) { $bySize[$f.length] = [System.Collections.Generic.List[object]]::new() }
    $bySize[$f.length].Add($f)
}
$candidates = @($bySize.Values | Where-Object { $_.Count -gt 1 })

# ---- 第二级：前 4KB 采样 SHA256 粗筛 ----
$sha = [System.Security.Cryptography.SHA256]::Create()
$bySample = @{}
foreach ($grp in $candidates) {
    foreach ($f in $grp) {
        $sh = Get-SampleHash -File $f.path -Sha $sha
        if ($null -eq $sh) { $skipped.Add($f.path); continue }
        $key = "$($f.length)|$sh"
        if (-not $bySample.ContainsKey($key)) { $bySample[$key] = [System.Collections.Generic.List[object]]::new() }
        $bySample[$key].Add($f)
    }
}
$sha.Dispose()
$sampleHits = @($bySample.Values | Where-Object { $_.Count -gt 1 })

# ---- 第三级：全文件 MD5 精确比对 ----
$md5 = [System.Security.Cryptography.MD5]::Create()
$groups = [System.Collections.Generic.List[object]]::new()
$wastedBytes = [long]0
foreach ($grp in $sampleHits) {
    $byFull = @{}
    foreach ($f in $grp) {
        $fh = Get-FullHash -File $f.path -Md5 $md5
        if ($null -eq $fh) { $skipped.Add($f.path); continue }
        if (-not $byFull.ContainsKey($fh)) { $byFull[$fh] = [System.Collections.Generic.List[object]]::new() }
        $byFull[$fh].Add($f)
    }
    foreach ($dup in @($byFull.Values | Where-Object { $_.Count -gt 1 })) {
        # 保留策略：路径最短 > 创建时间最早（毫秒精度） > 路径字母序（确定性兜底）
        $enriched = @($dup | ForEach-Object {
            $created = $null
            try { $created = ([System.IO.FileInfo]::new($_.path)).CreationTime } catch { }
            @{ path = $_.path; length = $_.length; created = $created }
        } | Sort-Object { $_.path.Length }, { $_.created }, { $_.path })
        $items = @($enriched | ForEach-Object {
            @{ path = $_.path; keep = $false; sizeMB = [math]::Round($_.length / 1MB, 2); created = if ($_.created) { $_.created.ToString('s') } else { $null } }
        })
        $items[0].keep = $true
        $wastedBytes += [long]($dup[0].length) * ($dup.Count - 1)
        $groups.Add(@{ hash = (@($byFull.Keys))[0]; sizeMB = [math]::Round($dup[0].length / 1MB, 2); bytes = $dup[0].length; files = $items })
    }
}
$md5.Dispose()

$result = @{
    path         = $root
    scannedFiles = $allFiles.Count
    groupCount   = $groups.Count
    wastedMB     = [math]::Round($wastedBytes / 1MB, 2)
    wastedBytes  = $wastedBytes
    groups       = $groups
    skipped      = $skipped
}

if ($Json) {
    Write-JsonResult -Data $result
    exit 0
}

Write-Host "===== 重复文件检测: $root ====="
Write-Host ("扫描 {0} 个文件，发现 {1} 组重复，浪费 {2}" -f $allFiles.Count, $groups.Count, (Format-FileSize $wastedBytes))
foreach ($g in $groups) {
    Write-Host ""
    Write-Host ("[重复组 {0}]" -f (Format-FileSize $g.bytes))
    foreach ($f in $g.files) {
        $tag = if ($f.keep) { '保留' } else { '重复' }
        Write-Host ("  <{0}> {1}" -f $tag, $f.path)
    }
}
if ($skipped.Count -gt 0) {
    Write-Host ""
    Write-Host "跳过 $($skipped.Count) 个（被占用或读取失败）"
}
exit 0
