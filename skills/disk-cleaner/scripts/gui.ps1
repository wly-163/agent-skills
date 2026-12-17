# disk-cleaner 桌面 GUI（WinForms 侧边导航式，复用 scan/clean/dupfind/privacy 引擎）
#Requires -Version 5.1
param([switch]$Test)

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

$script:SkillRoot = Split-Path $PSScriptRoot -Parent
$script:ScriptDir = $PSScriptRoot

# ---------------- 全局状态 ----------------
$script:Ops = @{
    home = @{}; junk = @{}; dev = @{}; big = @{}; dup = @{}; quick = @{}; privacy = @{}; report = @{}
}

# ---------------- 引擎调用封装 ----------------
function Invoke-Engine {
    param([string]$ScriptName, [string[]]$ArgumentList)
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = 'powershell.exe'
    # 子进程强制 UTF-8 输出，避免 GUI 读回中文乱码
    $psi.Arguments = "-NoProfile -ExecutionPolicy Bypass -Command `"[Console]::OutputEncoding=[Text.Encoding]::UTF8; & '$script:ScriptDir\$ScriptName' $($ArgumentList -join ' ')`""
    $psi.UseShellExecute = $false
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.CreateNoWindow = $true
    $psi.StandardOutputEncoding = [System.Text.Encoding]::UTF8
    $psi.StandardErrorEncoding = [System.Text.Encoding]::UTF8
    $p = [System.Diagnostics.Process]::Start($psi)
    $stdout = $p.StandardOutput.ReadToEnd()
    $stderr = $p.StandardError.ReadToEnd()
    $p.WaitForExit()
    return @{ exit = $p.ExitCode; stdout = $stdout; stderr = $stderr }
}

function Format-MB { param([double]$MB)
    if ($MB -ge 1024) { return "{0:N2} GB" -f ($MB/1024) }
    return "{0:N1} MB" -f $MB
}

# ---------------- 主窗体 ----------------
$form = New-Object System.Windows.Forms.Form
$form.Text = 'disk-cleaner 磁盘清理与隐私体检工具'
$form.Size = New-Object System.Drawing.Size(1000, 680)
$form.StartPosition = 'CenterScreen'
$form.MinimumSize = New-Object System.Drawing.Size(900, 600)
$form.Font = New-Object System.Drawing.Font('Microsoft YaHei UI', 9)

# ---- 左侧导航 ----
$nav = New-Object System.Windows.Forms.Panel
$nav.Dock = 'Left'; $nav.Width = 170; $nav.BackColor = [System.Drawing.Color]::FromArgb(32,32,40)
$form.Controls.Add($nav)

$title = New-Object System.Windows.Forms.Label
$title.Text = "  disk-cleaner"; $title.ForeColor = [System.Drawing.Color]::White
$title.Font = New-Object System.Drawing.Font('Microsoft YaHei UI', 11, [System.Drawing.FontStyle]::Bold)
$title.Dock = 'Top'; $title.Height = 48

$script:NavButtons = @{}
$pageDefs = @(
    @{ key='home';   label='总览' },
    @{ key='junk';   label='系统垃圾' },
    @{ key='dev';    label='开发缓存' },
    @{ key='big';    label='大文件' },
    @{ key='dup';    label='重复文件' },
    @{ key='privacy';label='个人隐私体检' },
    @{ key='report'; label='清理报告' },
    @{ key='about';  label='关于' }
)
$navList = @()
foreach ($pg in $pageDefs) {
    $b = New-Object System.Windows.Forms.Button
    $b.Text = $pg.label
    $b.Tag = $pg.key
    $b.FlatStyle = 'Flat'; $b.FlatAppearance.BorderSize = 0
    $b.ForeColor = [System.Drawing.Color]::Gainsboro
    $b.BackColor = [System.Drawing.Color]::FromArgb(32,32,40)
    $b.TextAlign = 'MiddleLeft'; $b.Padding = New-Object System.Windows.Forms.Padding(16,0,0,0)
    $b.Dock = 'Top'; $b.Height = 44
    $b.Cursor = 'Hand'
    $navList += $b
    $script:NavButtons[$pg.key] = $b
    $b.Add_Click({ Show-Page $this.Tag })
}
# WinForms 中索引越高的停靠控件越靠上：逆序加入按钮、最后加入标题，保证导航顺序与 pageDefs 一致
for ($i = $navList.Count - 1; $i -ge 0; $i--) { $nav.Controls.Add($navList[$i]) }
$nav.Controls.Add($title)

# ---- 右侧主区 ----
$main = New-Object System.Windows.Forms.Panel
$main.Dock = 'Fill'; $main.BackColor = [System.Drawing.Color]::FromArgb(245,246,248)
$form.Controls.Add($main)
$main.BringToFront()

# 底部状态栏
$status = New-Object System.Windows.Forms.StatusStrip
$script:StatusLabel = New-Object System.Windows.Forms.ToolStripStatusLabel
$script:StatusLabel.Text = '就绪'
$script:StatusLabel.Spring = $true
$script:StatusLabel.TextAlign = 'MiddleLeft'
[void]$status.Items.Add($script:StatusLabel)
$script:ProgressBar = New-Object System.Windows.Forms.ToolStripProgressBar
$script:ProgressBar.Width = 220
$script:ProgressBar.Visible = $false
[void]$status.Items.Add($script:ProgressBar)
$form.Controls.Add($status)

function Set-Status { param([string]$Text, [switch]$Busy)
    $form.BeginInvoke([Action]{
        $script:StatusLabel.Text = $Text
        $script:ProgressBar.Visible = [bool]$Busy
        if ($Busy) { $script:ProgressBar.Style = 'Marquee' } else { $script:ProgressBar.Value = 0 }
    })
}

# ---- 页面容器 ----
$script:Pages = @{}
foreach ($k in @('home','junk','dev','big','dup','privacy','report','about')) {
    $p = New-Object System.Windows.Forms.Panel
    $p.Dock = 'Fill'; $p.Visible = $false; $p.AutoScroll = $true
    $p.Padding = New-Object System.Windows.Forms.Padding(24)
    $main.Controls.Add($p)
    $script:Pages[$k] = $p
}

$script:State = @{ ScanResult = $null; DupResult = $null; Scanning = $false; CurrentPage = 'home' }

function Show-Page {
    param([string]$Key)
    foreach ($k in $script:Pages.Keys) { $script:Pages[$k].Visible = ($k -eq $Key) }
    foreach ($bk in $script:NavButtons.Keys) {
        if ($bk -eq $Key) {
            $script:NavButtons[$bk].BackColor = [System.Drawing.Color]::FromArgb(64,81,180)
            $script:NavButtons[$bk].ForeColor = [System.Drawing.Color]::White
        } else {
            $script:NavButtons[$bk].BackColor = [System.Drawing.Color]::FromArgb(32,32,40)
            $script:NavButtons[$bk].ForeColor = [System.Drawing.Color]::Gainsboro
        }
    }
    $script:State.CurrentPage = $Key
}

# ---------------- 公共控件工厂 ----------------
function New-H2 { param([string]$Text)
    $l = New-Object System.Windows.Forms.Label
    $l.Text = $Text; $l.Font = New-Object System.Drawing.Font('Microsoft YaHei UI', 13, [System.Drawing.FontStyle]::Bold)
    $l.Dock = 'Top'; $l.Height = 40; $l.ForeColor = [System.Drawing.Color]::FromArgb(32,32,40)
    return $l
}
function New-Hint { param([string]$Text)
    $l = New-Object System.Windows.Forms.Label
    $l.Text = $Text; $l.ForeColor = [System.Drawing.Color]::Gray
    $l.Dock = 'Top'; $l.Height = 28
    return $l
}
function New-PrimaryButton { param([string]$Text)
    $b = New-Object System.Windows.Forms.Button
    $b.Text = $Text; $b.BackColor = [System.Drawing.Color]::FromArgb(64,81,180)
    $b.ForeColor = [System.Drawing.Color]::White; $b.FlatStyle = 'Flat'; $b.FlatAppearance.BorderSize = 0
    $b.Height = 36; $b.Cursor = 'Hand'
    return $b
}

# 结果 ListView 工厂（[void] 吞掉 Columns.Add 的返回值，防管道污染）
function New-ResultList {
    $lv = New-Object System.Windows.Forms.ListView
    $lv.View = 'Details'; $lv.CheckBoxes = $true; $lv.FullRowSelect = $true
    $lv.GridLines = $true; $lv.Dock = 'Fill'
    [void]$lv.Columns.Add('路径', 560)
    [void]$lv.Columns.Add('大小', 110, 'Right')
    [void]$lv.Columns.Add('文件数', 80, 'Right')
    [void]$lv.Columns.Add('风险', 90)
    return $lv
}

function Add-ScanItem { param($Lv, $Item)
    $riskText = switch ($Item.risk) {
        'safe'      { '安全' }
        'confirm'   { '需确认' }
        'protected' { '受保护' }
        'readonly'  { '只列出' }
        default     { "$($Item.risk)" }
    }
    $li = New-Object System.Windows.Forms.ListViewItem($Item.path)
    [void]$li.SubItems.Add((Format-MB $Item.sizeMB))
    [void]$li.SubItems.Add("$($Item.fileCount)")
    [void]$li.SubItems.Add($riskText)
    if ($Item.risk -in 'protected','readonly') { $li.ForeColor = [System.Drawing.Color]::Gray }
    [void]$Lv.Items.Add($li)
    return $li
}

# ---------------- 总览页 ----------------
$pgHome = $script:Pages['home']
$lblHome = New-H2 '磁盘总览'
$flowDrives = New-Object System.Windows.Forms.FlowLayoutPanel
$flowDrives.Dock = 'Top'; $flowDrives.Height = 130

$btnQuickAll = New-PrimaryButton '一键快速清理（安全白名单）'
$btnQuickAll.Width = 320; $btnQuickAll.Dock = 'Top'
$hintHome = New-Hint "只清理用户临时目录中 7 天以上的旧文件（最安全）。扫描各类别请用左侧导航。"
# WinForms Dock 从上到下按添加顺序的反序排布：自下而上添加 Top 控件
$pgHome.Controls.Add($hintHome)
$pgHome.Controls.Add($btnQuickAll)
$pgHome.Controls.Add($flowDrives)
$pgHome.Controls.Add($lblHome)

function Refresh-HomeDrives {
    $flowDrives.Controls.Clear()
    foreach ($d in [System.IO.DriveInfo]::GetDrives()) {
        if ($d.DriveType -ne 'Fixed' -or -not $d.IsReady) { continue }
        $card = New-Object System.Windows.Forms.Panel
        $card.Size = New-Object System.Drawing.Size(230, 110)
        $lblName = New-Object System.Windows.Forms.Label
        $lblName.Text = "$($d.Name) $($d.VolumeLabel)"; $lblName.Font = New-Object System.Drawing.Font('Microsoft YaHei UI', 10, [System.Drawing.FontStyle]::Bold)
        $lblName.Dock = 'Top'; $lblName.Height = 26
        $card.Controls.Add($lblName)
        $pb = New-Object System.Windows.Forms.ProgressBar
        $pb.Dock = 'Top'; $pb.Height = 22
        $used = $d.TotalSize - $d.AvailableFreeSpace
        $pb.Value = [Math]::Min(100, [int]($used * 100 / $d.TotalSize))
        if ($pb.Value -gt 90) { $pb.ForeColor = [System.Drawing.Color]::Firebrick }
        $card.Controls.Add($pb)
        $lblDetail = New-Object System.Windows.Forms.Label
        $lblDetail.Text = "可用 {0:N1} GB / 共 {1:N0} GB" -f ($d.AvailableFreeSpace / 1GB), ($d.TotalSize / 1GB)
        $lblDetail.Dock = 'Top'; $lblDetail.Height = 24; $lblDetail.ForeColor = [System.Drawing.Color]::Gray
        $card.Controls.Add($lblDetail)
        $flowDrives.Controls.Add($card)
    }
}

# ---------------- 扫描结果页工厂（junk/dev 共用；状态袋模式避免闭包陷阱） ----------------
function New-ScanPage {
    param([string]$Key, [string]$TitleText, [string]$Mode, [string]$HintText)
    $pg = $script:Pages[$Key]
    $bag = $script:Ops[$Key]
    $bag.Mode = $Mode

    $h = New-H2 $TitleText
    $hint = New-Hint $HintText

    $btnPanel = New-Object System.Windows.Forms.Panel
    $btnPanel.Dock = 'Top'; $btnPanel.Height = 44
    $btnScan = New-PrimaryButton '扫描'
    $btnScan.Width = 130; $btnScan.Left = 0
    $btnPanel.Controls.Add($btnScan)
    $btnClean = New-PrimaryButton '清理勾选项'
    $btnClean.Width = 170; $btnClean.Left = 140
    $btnClean.BackColor = [System.Drawing.Color]::FromArgb(211,47,47)
    $btnClean.Enabled = $false
    $btnPanel.Controls.Add($btnClean)

    $lv = New-ResultList

    $pg.Controls.Add($lv)
    $pg.Controls.Add($btnPanel)
    $pg.Controls.Add($hint)
    $pg.Controls.Add($h)

    $bag.lv = $lv; $bag.btnScan = $btnScan; $bag.btnClean = $btnClean; $bag.cat = $null

    $btnScan.Tag = $Key
    $btnScan.Add_Click({
        $bag = $script:Ops[$this.Tag]
        $bag.btnScan.Enabled = $false
        Set-Status '正在扫描…' -Busy
        $rs = [runspacefactory]::CreateRunspace(); $rs.Open()
        $ps = [powershell]::Create().AddScript({
            param($Script, $Mode)
            & $Script -Mode $Mode -Json | Out-String
        }).AddArgument("$script:ScriptDir\scan.ps1").AddArgument($bag.Mode)
        $ps.Runspace = $rs
        $handle = $ps.BeginInvoke()
        $bag.rs = $rs; $bag.ps = $ps; $bag.handle = $handle
        $timer = New-Object System.Windows.Forms.Timer
        $timer.Interval = 500
        $timer.Tag = $this.Tag
        $timer.Add_Tick({
            $bag = $script:Ops[$this.Tag]
            if ($bag.handle.IsCompleted) {
                $this.Stop()
                try {
                    $raw = ($bag.ps.EndInvoke($bag.handle) | Out-String)
                    $j = ($raw -join "`n") | ConvertFrom-Json
                    $cat = $j.categories[0]
                    $bag.cat = $cat
                    $bag.lv.Items.Clear()
                    foreach ($it in $cat.items) {
                        $li = Add-ScanItem $bag.lv $it
                        if ($it.risk -eq 'safe') { $li.Checked = $true }
                    }
                    $bag.btnClean.Enabled = $bag.lv.CheckedItems.Count -gt 0
                    Set-Status "扫描完成：共 $($cat.items.Count) 项目标，可释放约 $(Format-MB $cat.totalSizeMB)"
                } catch {
                    Set-Status "扫描失败：$($_.Exception.Message)"
                }
                $bag.rs.Close()
                $bag.btnScan.Enabled = $true
            }
        })
        $timer.Start()
    })

    $btnClean.Tag = $Key
    $btnClean.Add_Click({
        $bag = $script:Ops[$this.Tag]
        if (-not $bag.cat) { return }
        $targets = @()
        foreach ($li in $bag.lv.CheckedItems) {
            $it = $bag.cat.items | Where-Object { $_.path -eq $li.Text }
            if ($it -and $it.risk -in 'safe','confirm') { $targets += $it }
        }
        if ($targets.Count -eq 0) {
            [System.Windows.Forms.MessageBox]::Show($script:Form, '请先勾选要清理的项（灰色受保护/只读项不可清理）', '提示') | Out-Null
            return
        }
        $total = ($targets | Measure-Object -Property sizeMB -Sum).Sum
        $msg = "即将清理 $($targets.Count) 项，共 $(Format-MB $total)，`n默认移入回收站（可恢复）。`n`n" + (($targets | ForEach-Object { $_.path }) -join "`n") + "`n`n确认执行？"
        $r = [System.Windows.Forms.MessageBox]::Show($script:Form, $msg, '确认清理', 'YesNo', 'Warning')
        if ($r -ne 'Yes') { return }
        Set-Status '正在清理…' -Busy
        $ok = 0; $fail = 0
        foreach ($t in $targets) {
            $res = Invoke-Engine 'clean.ps1' @("-Path `"$($t.path)`"", '-Confirmed')
            if ($res.exit -eq 0) { $ok++ } else { $fail++ }
        }
        Set-Status "清理完成：成功 $ok，失败 $fail，正在重新扫描…"
        $bag.btnScan.PerformClick()
    })
}

$script:Form = $form

New-ScanPage -Key 'junk' -TitleText '系统垃圾扫描' -Mode 'junk' -HintText '临时文件、缓存等。安全项默认勾选，受保护项不可清理。'
New-ScanPage -Key 'dev' -TitleText '开发缓存扫描' -Mode 'devcache' -HintText 'node_modules、npm/pip 缓存、构建产物。清理后可重新构建/安装恢复。'

# ---------------- 大文件页 ----------------
$pgBig = $script:Pages['big']
$hBig = New-H2 '大文件排行'
$pBigCtl = New-Object System.Windows.Forms.Panel; $pBigCtl.Dock = 'Top'; $pBigCtl.Height = 44
$lblMin = New-Object System.Windows.Forms.Label; $lblMin.Text = '大于'; $lblMin.Left = 0; $lblMin.Top = 8; $lblMin.Width = 36
$cmbMin = New-Object System.Windows.Forms.ComboBox; $cmbMin.Left = 40; $cmbMin.Top = 5; $cmbMin.Width = 70
[void]$cmbMin.Items.AddRange(@('100','500','1000'))
$cmbMin.Text = '100'
$lblMin2 = New-Object System.Windows.Forms.Label; $lblMin2.Text = 'MB 的文件，Top'; $lblMin2.Left = 115; $lblMin2.Top = 8; $lblMin2.Width = 90
$cmbTop = New-Object System.Windows.Forms.ComboBox; $cmbTop.Left = 205; $cmbTop.Top = 5; $cmbTop.Width = 60
[void]$cmbTop.Items.AddRange(@('20','50','100'))
$cmbTop.Text = '20'
$pBigCtl.Controls.AddRange(@($lblMin,$cmbMin,$lblMin2,$cmbTop))
$btnBigScan = New-PrimaryButton '扫描'; $btnBigScan.Width = 100; $btnBigScan.Left = 280
$pBigCtl.Controls.Add($btnBigScan)
$lvBig = New-ResultList
[void]$lvBig.Columns.Clear()
[void]$lvBig.Columns.Add('路径', 640); [void]$lvBig.Columns.Add('大小', 120, 'Right'); [void]$lvBig.Columns.Add('风险', 90)
$hintBig = New-Hint '全盘扫描耗时较长（机械盘数分钟）。大文件默认只列出——请确认内容无用后手动处理。'
# Fill 先加、Top 控件自下而上加
$pgBig.Controls.Add($lvBig)
$pgBig.Controls.Add($hintBig)
$pgBig.Controls.Add($pBigCtl)
$pgBig.Controls.Add($hBig)
$script:Ops['big'].lv = $lvBig; $script:Ops['big'].btnScan = $btnBigScan

$btnBigScan.Add_Click({
    $bag = $script:Ops['big']
    $bag.btnScan.Enabled = $false
    $bag.lv.Items.Clear()
    Set-Status '正在全盘扫描大文件（可能数分钟）…' -Busy
    $rs = [runspacefactory]::CreateRunspace(); $rs.Open()
    $ps = [powershell]::Create().AddScript({
        param($Script, $Min, $Top)
        & $Script -Mode bigfiles -MinSizeMB $Min -TopN $Top -Json | Out-String
    }).AddArgument("$script:ScriptDir\scan.ps1").AddArgument([int]$cmbMin.Text).AddArgument([int]$cmbTop.Text)
    $ps.Runspace = $rs
    $bag.rs = $rs; $bag.ps = $ps; $bag.handle = $ps.BeginInvoke()
    $timer = New-Object System.Windows.Forms.Timer
    $timer.Interval = 800
    $timer.Add_Tick({
        $bag = $script:Ops['big']
        if ($bag.handle.IsCompleted) {
            $this.Stop()
            try {
                $raw = ($bag.ps.EndInvoke($bag.handle) | Out-String)
                $j = ($raw -join "`n") | ConvertFrom-Json
                foreach ($f in $j.bigFiles) {
                    $li = New-Object System.Windows.Forms.ListViewItem($f.path)
                    [void]$li.SubItems.Add((Format-MB $f.sizeMB))
                    [void]$li.SubItems.Add('大文件')
                    [void]$bag.lv.Items.Add($li)
                }
                Set-Status "大文件扫描完成：Top $($j.bigFiles.Count)"
            } catch { Set-Status "扫描失败：$($_.Exception.Message)" }
            $bag.rs.Close()
            $bag.btnScan.Enabled = $true
        }
    })
    $timer.Start()
})

# ---------------- 重复文件页 ----------------
$pgDup = $script:Pages['dup']
$hDup = New-H2 '重复文件检测'
$pDupCtl = New-Object System.Windows.Forms.Panel; $pDupCtl.Dock = 'Top'; $pDupCtl.Height = 44
$lblDupPath = New-Object System.Windows.Forms.Label; $lblDupPath.Text = '目标目录:'; $lblDupPath.Left = 0; $lblDupPath.Top = 8; $lblDupPath.Width = 64
$txtDup = New-Object System.Windows.Forms.TextBox; $txtDup.Left = 68; $txtDup.Top = 5; $txtDup.Width = 520
$btnDupBrowse = New-Object System.Windows.Forms.Button; $btnDupBrowse.Text = '浏览…'; $btnDupBrowse.Left = 594; $btnDupBrowse.Top = 4; $btnDupBrowse.Width = 70
$btnDupScan = New-PrimaryButton '检测'; $btnDupScan.Width = 90; $btnDupScan.Left = 674
$pDupCtl.Controls.AddRange(@($lblDupPath,$txtDup,$btnDupBrowse,$btnDupScan))
$lvDup = New-ResultList
[void]$lvDup.Columns.Clear()
[void]$lvDup.Columns.Add('路径', 640); [void]$lvDup.Columns.Add('大小', 120, 'Right'); [void]$lvDup.Columns.Add('标记', 100)
$btnDupClean = New-PrimaryButton '清理勾选的重复项（回收站）'
$btnDupClean.Width = 280; $btnDupClean.Dock = 'Bottom'; $btnDupClean.BackColor = [System.Drawing.Color]::FromArgb(211,47,47)
$btnDupClean.Enabled = $false
$hintDup = New-Hint '同大小 -> 采样哈希 -> 全量 MD5 三级匹配。每组自动保留一份，其余可勾选清理。'
$pgDup.Controls.Add($lvDup)
$pgDup.Controls.Add($btnDupClean)
$pgDup.Controls.Add($hintDup)
$pgDup.Controls.Add($pDupCtl)
$pgDup.Controls.Add($hDup)
$script:Ops['dup'].lv = $lvDup; $script:Ops['dup'].txtPath = $txtDup; $script:Ops['dup'].btnScan = $btnDupScan; $script:Ops['dup'].btnClean = $btnDupClean

$btnDupBrowse.Add_Click({
    $fbd = New-Object System.Windows.Forms.FolderBrowserDialog
    $fbd.Description = '选择要检测重复文件的目录'
    if ($fbd.ShowDialog($script:Form) -eq 'OK') { $script:Ops['dup'].txtPath.Text = $fbd.SelectedPath }
})
$btnDupScan.Add_Click({
    $bag = $script:Ops['dup']
    if (-not $bag.txtPath.Text -or -not (Test-Path $bag.txtPath.Text)) {
        [System.Windows.Forms.MessageBox]::Show($script:Form, '请先选择有效目录', '提示') | Out-Null; return
    }
    $bag.btnScan.Enabled = $false; $bag.lv.Items.Clear()
    Set-Status '正在检测重复文件…' -Busy
    $rs = [runspacefactory]::CreateRunspace(); $rs.Open()
    $ps = [powershell]::Create().AddScript({
        param($Script, $Path)
        & $Script -Path $Path -Json | Out-String
    }).AddArgument("$script:ScriptDir\dupfind.ps1").AddArgument($bag.txtPath.Text)
    $ps.Runspace = $rs
    $bag.rs = $rs; $bag.ps = $ps; $bag.handle = $ps.BeginInvoke()
    $timer = New-Object System.Windows.Forms.Timer
    $timer.Interval = 600
    $timer.Add_Tick({
        $bag = $script:Ops['dup']
        if ($bag.handle.IsCompleted) {
            $this.Stop()
            try {
                $raw = ($bag.ps.EndInvoke($bag.handle) | Out-String)
                $j = ($raw -join "`n") | ConvertFrom-Json
                foreach ($g in $j.groups) {
                    foreach ($f in $g.files) {
                        $li = New-Object System.Windows.Forms.ListViewItem($f.path)
                        [void]$li.SubItems.Add((Format-MB $f.sizeMB))
                        if ($f.keep) {
                            [void]$li.SubItems.Add('保留')
                            $li.ForeColor = [System.Drawing.Color]::Green
                        } else {
                            [void]$li.SubItems.Add('重复')
                            $li.Checked = $true
                        }
                        [void]$bag.lv.Items.Add($li)
                    }
                }
                $bag.btnClean.Enabled = $bag.lv.CheckedItems.Count -gt 0
                $wasted = if ($j.wastedBytes -ge 1MB) { "{0:N2} MB" -f ($j.wastedBytes/1MB) } else { "$($j.wastedBytes) B" }
                Set-Status "检测完成：$($j.groupCount) 组重复，可回收 $wasted"
            } catch { Set-Status "检测失败：$($_.Exception.Message)" }
            $bag.rs.Close()
            $bag.btnScan.Enabled = $true
        }
    })
    $timer.Start()
})
$btnDupClean.Add_Click({
    $bag = $script:Ops['dup']
    $paths = @($bag.lv.CheckedItems | ForEach-Object { $_.Text })
    if ($paths.Count -eq 0) { return }
    $r = [System.Windows.Forms.MessageBox]::Show($script:Form, "将把 $($paths.Count) 个重复文件移入回收站（每组已保留一份），确认？", '确认清理', 'YesNo', 'Warning')
    if ($r -ne 'Yes') { return }
    Set-Status '正在清理重复文件…' -Busy
    $ok = 0
    foreach ($p in $paths) {
        $res = Invoke-Engine 'clean.ps1' @("-Path `"$p`"", '-Confirmed')
        if ($res.exit -eq 0) { $ok++ }
    }
    Set-Status "已清理 $ok 个重复文件"
    $bag.btnScan.PerformClick()
})

# ---------------- 个人隐私体检页（离职交还电脑前） ----------------
$pgPriv = $script:Pages['privacy']
$hPriv = New-H2 '离职交还电脑前 · 个人隐私体检'
$hintPriv = New-Hint '扫描个人文件、账号凭证、浏览器、聊天与网盘、系统痕迹。只有「个人文件」「账号凭证」可勾选删除（默认回收站）；其余仅检测并给出软件内手动清理步骤。'
$pPrivCtl = New-Object System.Windows.Forms.Panel; $pPrivCtl.Dock = 'Top'; $pPrivCtl.Height = 44
$btnPrivScan = New-PrimaryButton '开始体检扫描'
$btnPrivScan.Width = 160; $btnPrivScan.Left = 0
$btnPrivClean = New-PrimaryButton '清理勾选项（回收站）'
$btnPrivClean.Width = 200; $btnPrivClean.Left = 170
$btnPrivClean.BackColor = [System.Drawing.Color]::FromArgb(211,47,47); $btnPrivClean.Enabled = $false
$lblPrivStats = New-Object System.Windows.Forms.Label
$lblPrivStats.Left = 390; $lblPrivStats.Top = 8; $lblPrivStats.Width = 560; $lblPrivStats.Text = '尚未扫描'
$lblPrivStats.ForeColor = [System.Drawing.Color]::DimGray
$pPrivCtl.Controls.AddRange(@($btnPrivScan,$btnPrivClean,$lblPrivStats))

$tabPriv = New-Object System.Windows.Forms.TabControl
$tabPriv.Dock = 'Fill'

$tabDel = New-Object System.Windows.Forms.TabPage; $tabDel.Text = '可删除项（个人文件 / 账号凭证）'
$lvPriv = New-ResultList
[void]$lvPriv.Columns.Clear()
[void]$lvPriv.Columns.Add('类别', 80); [void]$lvPriv.Columns.Add('路径', 470); [void]$lvPriv.Columns.Add('大小', 90, 'Right'); [void]$lvPriv.Columns.Add('修改时间', 130); [void]$lvPriv.Columns.Add('说明', 260)
$tabDel.Controls.Add($lvPriv)
[void]$tabPriv.TabPages.Add($tabDel)

$tabGuide = New-Object System.Windows.Forms.TabPage; $tabGuide.Text = '仅检测项 · 手动清理步骤（浏览器 / 聊天 / 系统痕迹）'
$lvGuide = New-Object System.Windows.Forms.ListView
$lvGuide.View = 'Details'; $lvGuide.FullRowSelect = $true; $lvGuide.GridLines = $true
$lvGuide.Dock = 'Top'; $lvGuide.Height = 190
[void]$lvGuide.Columns.Add('名称', 180); [void]$lvGuide.Columns.Add('大小', 90, 'Right'); [void]$lvGuide.Columns.Add('检测到的痕迹', 300); [void]$lvGuide.Columns.Add('路径', 380)
$txtSteps = New-Object System.Windows.Forms.TextBox
$txtSteps.Multiline = $true; $txtSteps.ReadOnly = $true; $txtSteps.Dock = 'Fill'; $txtSteps.ScrollBars = 'Vertical'
$txtSteps.Font = New-Object System.Drawing.Font('Microsoft YaHei UI', 9)
$txtSteps.Text = '点击上方某个检测到的痕迹，这里会显示在软件内手动清理的步骤。'
# TabPage 内：先加 Fill，再加 Top
$tabGuide.Controls.Add($txtSteps)
$tabGuide.Controls.Add($lvGuide)
[void]$tabPriv.TabPages.Add($tabGuide)

# 页面内：Fill 先加，Top 控件自下而上加
$pgPriv.Controls.Add($tabPriv)
$pgPriv.Controls.Add($pPrivCtl)
$pgPriv.Controls.Add($hintPriv)
$pgPriv.Controls.Add($hPriv)

$script:Ops['privacy'].lv = $lvPriv
$script:Ops['privacy'].lvGuide = $lvGuide
$script:Ops['privacy'].txtSteps = $txtSteps
$script:Ops['privacy'].btnScan = $btnPrivScan
$script:Ops['privacy'].btnClean = $btnPrivClean
$script:Ops['privacy'].lblStats = $lblPrivStats
$script:Ops['privacy'].scan = $null
$script:Ops['privacy'].jsonPath = $null
$script:Ops['privacy'].guidance = @{}

$lvPriv.Add_ItemChecked({
    $bag = $script:Ops['privacy']
    $bag.btnClean.Enabled = ($bag.lv.CheckedItems.Count -gt 0)
})
$lvGuide.Add_SelectedIndexChanged({
    $bag = $script:Ops['privacy']
    if ($bag.lvGuide.SelectedItems.Count -eq 0) { return }
    $key = $bag.lvGuide.SelectedItems[0].Tag
    $g = $bag.guidance[$key]
    if (-not $g) { return }
    $sb = [System.Text.StringBuilder]::new()
    [void]$sb.AppendLine("【$($g.name)】处理方式：仅检测，不直接删除（请在软件内操作）")
    [void]$sb.AppendLine("检测到的痕迹：$((@($g.detected) -join '、'))")
    [void]$sb.AppendLine("相关路径：$((@($g.paths) -join '；'))")
    [void]$sb.AppendLine('')
    [void]$sb.AppendLine('手动清理步骤：')
    $n = 1
    foreach ($s in @($g.steps)) { [void]$sb.AppendLine("$n. $s"); $n++ }
    $bag.txtSteps.Text = $sb.ToString()
})

$btnPrivScan.Add_Click({
    $bag = $script:Ops['privacy']
    $bag.btnScan.Enabled = $false; $bag.btnClean.Enabled = $false
    $bag.lv.Items.Clear(); $bag.lvGuide.Items.Clear(); $bag.guidance = @{}
    $bag.txtSteps.Text = '扫描中…'
    $bag.lblStats.Text = '正在体检扫描（约 10 秒）…'
    Set-Status '正在体检扫描个人隐私痕迹…' -Busy
    $bag.jsonPath = Join-Path $env:TEMP 'dsh-privacy-scan-gui.json'
    $rs = [runspacefactory]::CreateRunspace(); $rs.Open()
    $ps = [powershell]::Create().AddScript({
        param($Script, $OutPath)
        $raw = & $Script -Category all -Json | Out-String
        [System.IO.File]::WriteAllText($OutPath, $raw, [System.Text.UTF8Encoding]::new($false))
        $raw
    }).AddArgument("$script:ScriptDir\privacy-scan.ps1").AddArgument($bag.jsonPath)
    $ps.Runspace = $rs
    $bag.rs = $rs; $bag.ps = $ps; $bag.handle = $ps.BeginInvoke()
    $timer = New-Object System.Windows.Forms.Timer
    $timer.Interval = 500
    $timer.Add_Tick({
        $bag = $script:Ops['privacy']
        if ($bag.handle.IsCompleted) {
            $this.Stop()
            try {
                $raw = ($bag.ps.EndInvoke($bag.handle) | Out-String)
                $j = ($raw -join "`n") | ConvertFrom-Json
                $bag.scan = $j
                $catName = @{ files='个人文件'; secrets='账号凭证' }
                foreach ($cat in @($j.categories)) {
                    if ($cat.level -eq 'deletable') {
                        foreach ($it in @($cat.items)) {
                            $li = New-Object System.Windows.Forms.ListViewItem([string]$catName[[string]$cat.id])
                            $li.Tag = $it.id
                            [void]$li.SubItems.Add($it.path)
                            [void]$li.SubItems.Add($it.size)
                            [void]$li.SubItems.Add($it.modified)
                            [void]$li.SubItems.Add($it.reason)
                            if ($it.sensitive) { $li.ForeColor = [System.Drawing.Color]::FromArgb(183,28,28) }
                            [void]$bag.lv.Items.Add($li)
                        }
                    } else {
                        foreach ($it in @($cat.items)) {
                            $key = [string]$it.id
                            $bag.guidance[$key] = $it
                            $li = New-Object System.Windows.Forms.ListViewItem($it.name)
                            $li.Tag = $key
                            [void]$li.SubItems.Add($it.size)
                            [void]$li.SubItems.Add((@($it.detected) -join '、'))
                            [void]$li.SubItems.Add((@($it.paths) -join '；'))
                            [void]$bag.lvGuide.Items.Add($li)
                        }
                    }
                }
                $stats = $j.stats
                $bag.lblStats.Text = "可删除 $($stats.deletableCount) 项（$($stats.deletableSize)）；仅检测 $($stats.guidanceCount) 项需手动处理"
                $bag.txtSteps.Text = '已扫描完成。请切换到「仅检测项」页签，点击某一行查看手动清理步骤；可删除项请到「可删除项」页签勾选后清理。'
                Set-Status "体检完成：可删除 $($stats.deletableCount) 项（$($stats.deletableSize)），仅检测 $($stats.guidanceCount) 项"
            } catch { Set-Status "扫描失败：$($_.Exception.Message)"; $bag.txtSteps.Text = "扫描失败：$($_.Exception.Message)" }
            $bag.rs.Close()
            $bag.btnScan.Enabled = $true
        }
    })
    $timer.Start()
})

$btnPrivClean.Add_Click({
    $bag = $script:Ops['privacy']
    if (-not $bag.scan -or -not $bag.jsonPath -or -not (Test-Path $bag.jsonPath)) {
        [System.Windows.Forms.MessageBox]::Show($script:Form, '请先执行体检扫描', '提示') | Out-Null; return
    }
    $ids = @($bag.lv.CheckedItems | ForEach-Object { [string]$_.Tag })
    if ($ids.Count -eq 0) {
        [System.Windows.Forms.MessageBox]::Show($script:Form, '请先勾选要删除的项（仅「可删除项」页签中的项支持清理）', '提示') | Out-Null; return
    }
    $totalBytes = [long]0
    $descLines = @()
    foreach ($li in $bag.lv.CheckedItems) {
        $it = @($bag.scan.categories | ForEach-Object { $_.items }) | Where-Object { $_.id -eq $li.Tag } | Select-Object -First 1
        $totalBytes += [long]$it.sizeBytes
        $descLines += "  - $($it.path)"
    }
    $totalText = if ($totalBytes -ge 1GB) { "{0:N2} GB" -f ($totalBytes/1GB) } elseif ($totalBytes -ge 1MB) { "{0:N1} MB" -f ($totalBytes/1MB) } else { "$totalBytes B" }
    $msg = "即将清理 $($ids.Count) 项个人文件/凭证，共 $totalText，默认移入回收站（可恢复）。`n`n" + (($descLines | Select-Object -First 20) -join "`n") + "`n`n确认执行？"
    $r = [System.Windows.Forms.MessageBox]::Show($script:Form, $msg, '确认隐私清理', 'YesNo', 'Warning')
    if ($r -ne 'Yes') { return }
    $bag.btnClean.Enabled = $false
    Set-Status '正在清理勾选项…' -Busy
    $reportPath = Join-Path ([Environment]::GetFolderPath('Desktop')) 'privacy-cleanup-report.md'
    $res = Invoke-Engine 'privacy-clean.ps1' @("-FromJson `"$($bag.jsonPath)`"", "-Select `"$($ids -join ',')`"", '-Confirmed', "-Report `"$reportPath`"")
    $done = ($res.stdout -split "`n" | Where-Object { $_ -match '报告已写入|释放' }) -join '；'
    Set-Status "隐私清理完成（exit $($res.exit)）：$done"
    [System.Windows.Forms.MessageBox]::Show($script:Form, "清理结果（exit $($res.exit)）：`n`n$($res.stdout)`n`n报告：$reportPath", '隐私清理完成', 'OK', 'Information') | Out-Null
    $bag.btnScan.PerformClick()
})

# ---------------- 报告页 ----------------
$pgReport = $script:Pages['report']
$hR = New-H2 '最近清理报告'
$txtReport = New-Object System.Windows.Forms.TextBox
$txtReport.Multiline = $true; $txtReport.ReadOnly = $true
$txtReport.Dock = 'Fill'; $txtReport.ScrollBars = 'Vertical'
$txtReport.Font = New-Object System.Drawing.Font('Consolas', 9)
$pRepCtl = New-Object System.Windows.Forms.Panel; $pRepCtl.Dock = 'Top'; $pRepCtl.Height = 44
$btnLoadReport = New-PrimaryButton '加载磁盘清理报告（disk-cleanup-report.md）'
$btnLoadReport.Width = 330; $btnLoadReport.Left = 0
$btnLoadPrivacy = New-PrimaryButton '加载隐私清理报告（privacy-cleanup-report.md）'
$btnLoadPrivacy.Width = 380; $btnLoadPrivacy.Left = 340
$btnLoadPrivacy.BackColor = [System.Drawing.Color]::FromArgb(76,175,80)
$pRepCtl.Controls.Add($btnLoadReport)
$pRepCtl.Controls.Add($btnLoadPrivacy)
$pgReport.Controls.Add($txtReport)
$pgReport.Controls.Add($pRepCtl)
$pgReport.Controls.Add($hR)
$script:Ops['report'].txt = $txtReport
$btnLoadReport.Add_Click({
    $rp = Join-Path ([Environment]::GetFolderPath('Desktop')) 'disk-cleanup-report.md'
    if (Test-Path $rp) {
        $script:Ops['report'].txt.Text = [System.IO.File]::ReadAllText($rp, [System.Text.Encoding]::UTF8)
        Set-Status '报告已加载'
    } else {
        [System.Windows.Forms.MessageBox]::Show($script:Form, "未找到 $rp", '提示') | Out-Null
    }
})
$btnLoadPrivacy.Add_Click({
    $rp = Join-Path ([Environment]::GetFolderPath('Desktop')) 'privacy-cleanup-report.md'
    if (Test-Path $rp) {
        $script:Ops['report'].txt.Text = [System.IO.File]::ReadAllText($rp, [System.Text.Encoding]::UTF8)
        Set-Status '隐私清理报告已加载'
    } else {
        [System.Windows.Forms.MessageBox]::Show($script:Form, "未找到 $rp", '提示') | Out-Null
    }
})

# ---------------- 关于页 ----------------
$pgAbout = $script:Pages['about']
$hA = New-H2 '关于 disk-cleaner'
$lblAbout = New-Object System.Windows.Forms.Label
$lblAbout.Text = "零依赖 PowerShell 磁盘扫描清理与离职隐私体检工具 v1.2（GUI 版）`n`n安全红线：`n- 硬黑名单：C:\Windows、Program Files、用户目录、盘符根永不清理`n- 确认后删除：所有清理需在对话框中二次确认`n- 回收站兜底：默认删除进回收站，可恢复`n- 应用缓存只列不清；重复文件每组保留一份`n- 隐私体检：浏览器/聊天软件/系统痕迹仅检测并给出手动步骤，脚本不直接删除`n`n配置：config\rules.json、config\privacy-rules.json（可自定义扫描规则）`n核心引擎：scripts\scan.ps1 / clean.ps1 / dupfind.ps1 / privacy-scan.ps1 / privacy-clean.ps1"
$lblAbout.Dock = 'Top'; $lblAbout.Height = 320
$pgAbout.Controls.Add($lblAbout)
$pgAbout.Controls.Add($hA)

# ---------------- 一键快速清理（总览页） ----------------
$btnQuickAll.Add_Click({
    $bag = $script:Ops['quick']
    $r = [System.Windows.Forms.MessageBox]::Show($script:Form, "将清理用户临时目录中 7 天以上的旧文件（白名单安全项），默认进回收站。`n`n确认执行？", '一键快速清理', 'YesNo', 'Warning')
    if ($r -ne 'Yes') { return }
    Set-Status '正在快速清理（可能需要几分钟）…' -Busy
    $btnQuickAll.Enabled = $false
    $rs = [runspacefactory]::CreateRunspace(); $rs.Open()
    $ps = [powershell]::Create().AddScript({
        param($Script)
        & $Script -Quick -Confirmed | Out-String
    }).AddArgument("$script:ScriptDir\clean.ps1")
    $ps.Runspace = $rs
    $bag.rs = $rs; $bag.ps = $ps; $bag.handle = $ps.BeginInvoke()
    $timer = New-Object System.Windows.Forms.Timer
    $timer.Interval = 1000
    $timer.Add_Tick({
        $bag = $script:Ops['quick']
        if ($bag.handle.IsCompleted) {
            $this.Stop()
            try {
                $raw = ($bag.ps.EndInvoke($bag.handle) | Out-String)
                $j = ($raw -join "`n") | ConvertFrom-Json
                $freed = if ($j.freedBytes -ge 1GB) { "{0:N2} GB" -f ($j.freedBytes/1GB) } elseif ($j.freedBytes -ge 1MB) { "{0:N1} MB" -f ($j.freedBytes/1MB) } else { "$($j.freedBytes) B" }
                Set-Status "快速清理完成：释放 $freed，删除 $($j.deleted.Count) 项，跳过 $($j.skipped.Count) 项（占用中）"
                [System.Windows.Forms.MessageBox]::Show($script:Form, "清理完成！`n`n释放空间: $freed`n删除: $($j.deleted.Count) 项（进回收站）`n跳过: $($j.skipped.Count) 项（被占用）", '清理完成', 'OK', 'Information') | Out-Null
            } catch { Set-Status "清理出错：$($_.Exception.Message)" }
            $btnQuickAll.Enabled = $true
        }
    })
    $timer.Start()
})

# ---------------- 启动 ----------------
$form.Add_Shown({ Refresh-HomeDrives; Show-Page 'home'; Set-Status '就绪 — 点击左侧导航开始' })

if ($Test) {
    # 测试模式：显示 3 秒后自动关闭并输出 OK
    $form.Add_Shown({
        $t = New-Object System.Windows.Forms.Timer
        $t.Interval = 3000
        $t.Add_Tick({ $this.Stop(); $script:Form.Close() })
        $t.Start()
    })
    [void]$form.ShowDialog()
    Write-Output 'GUI-TEST-OK'
} else {
    [void]$form.ShowDialog()
}
