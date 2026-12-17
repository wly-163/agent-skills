# disk-cleaner 公共函数库（点源加载，勿直接执行）
#Requires -Version 5.1

Set-StrictMode -Version 2.0

<#
.SYNOPSIS
  展开路径中的环境变量并转为绝对路径
#>
function Resolve-EnvPath {
    param([Parameter(Mandatory)][string]$Path)
    $expanded = [Environment]::ExpandEnvironmentVariables($Path)
    return [System.IO.Path]::GetFullPath($expanded)
}

<#
.SYNOPSIS
  返回硬黑名单（两级防护）
  - Prefix：目录本身及全部子目录一律拒绝（Windows / Program Files / ProgramData）
  - Exact：仅目录本身拒绝，其子目录允许在用户确认后操作（桌面/文档/图片等 + 盘符根）
#>
function Get-ProtectedPaths {
    $prefix = [System.Collections.Generic.List[string]]::new()
    $prefix.Add("$env:SystemRoot")
    if ($env:ProgramFiles) { $prefix.Add($env:ProgramFiles) }
    if (${env:ProgramFiles(x86)}) { $prefix.Add(${env:ProgramFiles(x86)}) }
    if ($env:ProgramData) { $prefix.Add($env:ProgramData) }

    $exact = [System.Collections.Generic.List[string]]::new()
    foreach ($f in 'Desktop','MyDocuments','MyPictures','MyMusic','MyVideos') {
        $p = [Environment]::GetFolderPath($f)
        if ($p) { $exact.Add($p) }
    }
    if ($env:USERPROFILE) { $exact.Add((Join-Path $env:USERPROFILE 'Downloads')) }
    # 盘符根目录：清理整个盘绝对禁止（仅固定磁盘）
    foreach ($d in [System.IO.DriveInfo]::GetDrives()) {
        if ($d.DriveType -eq [System.IO.DriveType]::Fixed -and $d.IsReady) {
            $exact.Add($d.Name.TrimEnd('\'))
        }
    }
    return @{ Prefix = $prefix; Exact = $exact }
}

<#
.SYNOPSIS
  判断路径是否命中硬黑名单。命中返回 $true（禁止清理）。
  无法解析的路径按受保护处理（宁可拒绝不可误删）。
#>
function Test-ProtectedPath {
    param([Parameter(Mandatory)][AllowEmptyString()][string]$Path)
    try {
        $full = [System.IO.Path]::GetFullPath($Path)
    } catch {
        return $true
    }
    $prot = Get-ProtectedPaths
    $fp = $full.TrimEnd('\') + '\'
    foreach ($p in $prot.Prefix) {
        if ($fp.StartsWith(($p.TrimEnd('\') + '\'), [StringComparison]::OrdinalIgnoreCase)) { return $true }
    }
    foreach ($p in $prot.Exact) {
        if ($fp.Equals(($p.TrimEnd('\') + '\'), [StringComparison]::OrdinalIgnoreCase)) { return $true }
    }
    return $false
}

<#
.SYNOPSIS
  递归统计目录大小与文件数，访问受限的子树自动跳过
#>
function Get-DirStats {
    param([Parameter(Mandatory)][string]$Path)
    $bytes = [long]0
    $count = [long]0
    $stack = [System.Collections.Generic.Stack[string]]::new()
    $stack.Push($Path)
    while ($stack.Count -gt 0) {
        $dir = $stack.Pop()
        try {
            foreach ($f in [System.IO.Directory]::EnumerateFiles($dir)) {
                try {
                    $fi = [System.IO.FileInfo]::new($f)
                    $bytes += $fi.Length
                    $count++
                } catch { }
            }
            foreach ($d in [System.IO.Directory]::EnumerateDirectories($dir)) {
                try {
                    # 跳过符号链接/挂载点（重解析点），避免环路与遍历到其他磁盘
                    $di = [System.IO.DirectoryInfo]::new($d)
                    if (($di.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) { continue }
                    $stack.Push($d)
                } catch { }
            }
        } catch { }
    }
    return @{ Bytes = $bytes; Files = $count }
}

<#
.SYNOPSIS
  安全删除：默认移入回收站（可恢复），-Permanent 才永久删除。
  黑名单路径直接拒绝；被占用/失败返回跳过标记而非中断。
#>
function Invoke-SafeDelete {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Path,
        [switch]$Permanent
    )
    $res = @{ path = $Path; success = $false; freed = [long]0; recycled = $false; reason = '' }
    if (Test-ProtectedPath -Path $Path) {
        $res.reason = 'protected'
        return $res
    }
    if (-not (Test-Path -LiteralPath $Path)) {
        $res.reason = 'notfound'
        return $res
    }
    try {
        $bytes = [long]0
        $item = Get-Item -LiteralPath $Path -Force
        if ($item.PSIsContainer) {
            $bytes = (Get-DirStats -Path $Path).Bytes
        } else {
            $bytes = $item.Length
        }
        Add-Type -AssemblyName Microsoft.VisualBasic -ErrorAction SilentlyContinue
        $opt = [Microsoft.VisualBasic.FileIO.RecycleOption]::SendToRecycleBin
        if ($Permanent) { $opt = [Microsoft.VisualBasic.FileIO.RecycleOption]::DeletePermanently }
        if ($item.PSIsContainer) {
            [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteDirectory(
                $Path, [Microsoft.VisualBasic.FileIO.UIOption]::OnlyErrorDialogs, $opt)
        } else {
            [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteFile(
                $Path, [Microsoft.VisualBasic.FileIO.UIOption]::OnlyErrorDialogs, $opt)
        }
        $res.success = $true
        $res.freed = $bytes
        $res.recycled = (-not $Permanent)
    } catch {
        $res.reason = "error: $($_.Exception.Message)"
    }
    return $res
}

<#
.SYNOPSIS
  字节数转可读字符串（KB/MB/GB）
#>
function Format-FileSize {
    param([Parameter(Mandatory)][double]$Bytes)
    if ($Bytes -ge 1GB) { return "{0:N2} GB" -f ($Bytes / 1GB) }
    if ($Bytes -ge 1MB) { return "{0:N2} MB" -f ($Bytes / 1MB) }
    if ($Bytes -ge 1KB) { return "{0:N2} KB" -f ($Bytes / 1KB) }
    return "{0} B" -f $Bytes
}

<#
.SYNOPSIS
  统一 UTF-8 JSON 输出（控制台或写入文件），供 DSH agent 解析
#>
function Write-JsonResult {
    param(
        [Parameter(Mandatory)]$Data,
        [string]$FilePath
    )
    $json = $Data | ConvertTo-Json -Depth 6
    if ($FilePath) {
        [System.IO.File]::WriteAllText($FilePath, $json, [System.Text.UTF8Encoding]::new($false))
    } else {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        Write-Output $json
    }
}
