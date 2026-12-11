[CmdletBinding()]
param([switch]$CheckUI)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms,System.Drawing
[Windows.Forms.Application]::EnableVisualStyles()
$root = $PSScriptRoot
$settingsPath = Join-Path $root 'launcher-settings.json'
$gameFile = Join-Path $root 'game-path.txt'
$form = New-Object Windows.Forms.Form
$form.Text = 'larp-nvidia'
$form.Font = New-Object Drawing.Font('Segoe UI',10)
$form.StartPosition = 'CenterScreen'
$form.ClientSize = New-Object Drawing.Size(744,620)
$form.MinimumSize = New-Object Drawing.Size(630,540)
$tabs = New-Object Windows.Forms.TabControl
$tabs.Dock = 'Fill'
$form.Controls.Add($tabs)
$inputs = @{}
function Page($name) {
    $page = New-Object Windows.Forms.TabPage($name)
    $page.Padding = New-Object Windows.Forms.Padding(12)
    $page.AutoScroll = $true
    $tabs.TabPages.Add($page)
    $grid = New-Object Windows.Forms.TableLayoutPanel
    $grid.Dock = 'Top'; $grid.AutoSize = $true; $grid.ColumnCount = 2
    [void]$grid.ColumnStyles.Add((New-Object Windows.Forms.ColumnStyle('Percent',36)))
    [void]$grid.ColumnStyles.Add((New-Object Windows.Forms.ColumnStyle('Percent',64)))
    $page.Controls.Add($grid)
    return $grid
}
function Row($grid,$label,$widget) {
    $i = $grid.RowCount
    $grid.RowCount++
    $caption = New-Object Windows.Forms.Label
    $caption.Text = $label; $caption.AutoSize = $true; $caption.Anchor = 'Left'
    $widget.Anchor = 'Left, Right'; $widget.Margin = New-Object Windows.Forms.Padding(3,5,3,5)
    $grid.Controls.Add($caption,0,$i); $grid.Controls.Add($widget,1,$i)
}
function Choice($grid,$key,$label,$values,[bool]$editable=$false) {
    $box = New-Object Windows.Forms.ComboBox
    if (!$editable) { $box.DropDownStyle = 'DropDownList' }
    $box.Items.AddRange([object[]]$values); $box.SelectedIndex = 0
    $box.Name=$key; $box.AccessibleName=$label; $inputs[$key] = $box; Row $grid $label $box
}
function TextField($grid,$key,$label,$value) {
    $box = New-Object Windows.Forms.TextBox
    $box.Text = $value; $box.Name=$key; $box.AccessibleName=$label; $inputs[$key] = $box; Row $grid $label $box
}
function Toggle($grid,$key,$label) {
    $box = New-Object Windows.Forms.CheckBox
    $box.Name=$key; $box.AccessibleName=$label; $inputs[$key] = $box; Row $grid $label $box
}
function Button($name,$handler) {
    $b = New-Object Windows.Forms.Button
    $b.Text = $name; $b.AutoSize = $true; $b.Add_Click($handler)
    return $b
}
function Write-Preferences {
    $data = [ordered]@{}
    foreach ($key in $inputs.Keys) {
        $c = $inputs[$key]
        $data[$key] = if ($c -is [Windows.Forms.CheckBox]) { $c.Checked } else { $c.Text }
    }
    $tmp = "$settingsPath.$PID.tmp"
    [IO.File]::WriteAllText($tmp,($data | ConvertTo-Json))
    if ([IO.File]::Exists($settingsPath)) { [IO.File]::Replace($tmp,$settingsPath,$nullBackup) }
    else { [IO.File]::Move($tmp,$settingsPath) }
}
function Assign($values) {
    foreach ($item in $values.PSObject.Properties) {
        $c = $inputs[$item.Name]
        if (!$c) { continue }
        if ($c -is [Windows.Forms.CheckBox]) { $c.Checked = [bool]$item.Value }
        else { $c.Text = [string]$item.Value }
    }
}
function VideoProfile([bool]$approved) {
    $rtx = $adapter.Name -match 'NVIDIA.*RTX'
    $resolution = '1920x1080'; $rt = $false; $dlss = 'off'; $preset = 'default'; $backend = 'auto'
    if ($rtx) {
        $dlss = 'quality'; $preset = 'K'; $backend = 'dlss'
        $rt = $vram -ge 7.5 -and $ram -ge 23
        if ($width -ge 2560 -and $vram -ge 9.5 -and $ram -ge 23) { $resolution = '2560x1440' }
        if ($width -ge 3840 -and $vram -ge 11.5 -and $ram -ge 31) { $resolution = '3840x2160' }
    }
    if ($approved) { $rt = $true; $resolution = '3840x2160'; $dlss = 'quality'; $preset = 'K'; $backend = 'dlss' }
    Assign ([pscustomobject]@{Resolution=$resolution;Upscaler=$dlss;Preset=$preset;RayTracing=$rt;Backend=$backend;Multiplier='off';Cap='60';SeriesS=$false;FgReady=$false;CardBudget='0';StreamBudget='title';Overrides=''})
}
$graphics = Page 'Graphics'
Choice $graphics Resolution 'Output resolution' @('native','1280x720','1600x900','1920x1080','2560x1440','3840x2160') $true
Choice $graphics Upscaler 'DLSS mode' @('off','dlaa','quality','balanced','performance','ultra-quality','ultra-performance')
Choice $graphics Preset 'DLSS model preset' (@('default') + @([char[]](65..77) | ForEach-Object { [string]$_ }))
Toggle $graphics RayTracing 'Hardware ray tracing'
Choice $graphics Backend 'Frame generation backend' @('auto','dlss','fsr','xess','mvfg','ditto')
Choice $graphics Multiplier 'Frame generation multiplier' @('off','2','3','4')
Choice $graphics Cap 'Frame rate cap (1-1000)' @('30','40','60','90','120','144','240') $true
Toggle $graphics FgReady 'Prepare frame generation hooks'
Toggle $graphics SeriesS 'Series S hardware profile'
$setup = Page 'Installation'
TextField $setup Game 'Game executable' ''
Row $setup '' (Button 'Browse for game...' {
    $d = New-Object Windows.Forms.OpenFileDialog
    try { $d.Filter='Xbox Series game|game_scarlett_master.exe'; if ($d.ShowDialog($form) -eq 'OK') { $inputs.Game.Text=$d.FileName } } finally { $d.Dispose() }
})
TextField $setup Data 'Save directory' (Join-Path $env:LOCALAPPDATA 'victory/data')
Row $setup '' (Button 'Browse for save directory...' {
    $d = New-Object Windows.Forms.FolderBrowserDialog
    try { if ($d.ShowDialog($form) -eq 'OK') { $inputs.Data.Text=$d.SelectedPath } } finally { $d.Dispose() }
})
$advanced = Page 'Advanced'
Choice $advanced Language 'Game language' @('auto','en','tr','de','fr','es','it','pl','pt-BR','zh-CN','zh-TW') $true
TextField $advanced CardBudget 'GPU budget (MiB, 0 = automatic)' '0'
TextField $advanced StreamBudget 'Streaming budget (MiB or title)' 'title'
TextField $advanced Overrides 'LARP_ or VICTORY_ overrides (one KEY=value per line)' ''
$inputs.Overrides.Multiline=$true; $inputs.Overrides.Height=125; $inputs.Overrides.ScrollBars='Vertical'
$adapters = @(Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue)
$adapter = $adapters | Sort-Object @{Expression={ [bool]$_.CurrentHorizontalResolution };Descending=$true},@{Expression={ $_.Name -match 'RTX|Radeon RX|Intel.*Arc' };Descending=$true} | Select-Object -First 1
$reg = Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}\0*' -ErrorAction SilentlyContinue | Where-Object DriverDesc -eq $adapter.Name | Select-Object -First 1
$vram = [math]::Round(([double]$reg.'HardwareInformation.qwMemorySize')/1GB,1)
$ram = [math]::Round(([double](Get-CimInstance Win32_ComputerSystem -ErrorAction SilentlyContinue).TotalPhysicalMemory)/1GB)
$width = $adapter.CurrentHorizontalResolution
if (!$vram -and $adapter.AdapterRAM) { $vram=[math]::Round([double]$adapter.AdapterRAM/1GB,1) }
$info = New-Object Windows.Forms.Label
$info.AutoSize=$true
$info.Text = "$($adapter.Name)  |  $vram GiB dedicated  |  $ram GiB system RAM`nDriver $($adapter.DriverVersion)"
Row $graphics 'Detected adapter' $info
Row $graphics '' (Button 'Apply recommended settings' { VideoProfile $false; Save-Now 'Hardware recommendations applied.' })
Row $graphics '' (Button 'Apply approved RTX storefront settings' { VideoProfile $true; Save-Now 'Approved 4K storefront profile applied.' })
Row $graphics '' (Button 'Apply native 1080p compatibility settings' {
    VideoProfile $false
    Assign ([pscustomobject]@{Resolution='1920x1080';Upscaler='off';Preset='default';RayTracing=$false;Backend='auto'})
    Save-Now 'Native compatibility settings applied.'
})
Row $setup 'Graphics components' (Button 'Set up / repair runtimes' { Run-Task setup })
Row $setup 'Display driver' (Button 'Find and download applicable driver...' { Run-Task driver })
Row $setup '' (Button 'Open Windows Update' { Start-Process 'ms-settings:windowsupdate' })
$footer = New-Object Windows.Forms.FlowLayoutPanel
$footer.Dock='Bottom'; $footer.AutoSize=$true; $footer.Padding=New-Object Windows.Forms.Padding(8)
$form.Controls.Add($footer)
$footer.Controls.Add((Button 'Play' { Run-Task play }))
$footer.Controls.Add((Button 'Warm pipelines' { Run-Task warm }))
$footer.Controls.Add((Button 'Save settings' { Save-Now 'Settings saved.' }))
$footer.Controls.Add((Button 'View log' { if ($script:lastLog) { Start-Process notepad.exe -ArgumentList ('"'+$script:lastLog+'"') } }))
$status = New-Object Windows.Forms.Label
$status.Dock='Bottom'; $status.Height=44; $status.Padding=New-Object Windows.Forms.Padding(8,3,8,3)
$form.Controls.Add($status)
$status.Text='Select your installation, then choose Play.'
$nullBackup = [System.Management.Automation.Language.NullString]::Value
function Save-Now($message) {
    try { Write-Preferences; $status.Text=$message } catch { $status.Text=$_.Exception.Message }
}
function Run-Task($action) {
    if ($script:running) { return }
    try {
        $out = Join-Path $root 'logs'
        [void][IO.Directory]::CreateDirectory($out)
        $stamp=Get-Date -Format 'yyyyMMdd-HHmmss-fff'
        $script:lastLog = Join-Path $out "$stamp.log"
        $script:errLog = Join-Path $out "$stamp.err"
        $ps = Join-Path $PSHOME 'powershell.exe'
        if ($action -eq 'driver') { $arguments = '-NoProfile -STA -ExecutionPolicy Bypass -File "'+(Join-Path $root 'DisplayDriver.ps1')+'"' }
        else {
            if (!$inputs.Game.Text.Trim() -or !(Test-Path -LiteralPath $inputs.Game.Text -PathType Leaf) -or [IO.Path]::GetFileName($inputs.Game.Text) -ne 'game_scarlett_master.exe') {
                $tabs.SelectedTab=$setup.Parent; throw 'Select game_scarlett_master.exe on the Installation tab.'
            }
            if (!$inputs.Data.Text.Trim() -or $inputs.Data.Text.Contains('"')) { throw 'Choose a valid save directory.' }
            Write-Preferences
            $snapshot=Join-Path $out "$stamp.settings.json"
            Copy-Item -LiteralPath $settingsPath -Destination $snapshot
            $arguments = '-NoProfile -ExecutionPolicy Bypass -File "'+(Join-Path $root 'Play.ps1')+'" -SettingsFile "'+$snapshot+'" -Action '+$action
        }
        $script:running=Start-Process $ps -ArgumentList $arguments -WorkingDirectory $root -WindowStyle Hidden -RedirectStandardOutput $script:lastLog -RedirectStandardError $script:errLog -PassThru
        [void]$script:running.Handle
        $status.Text='Running '+$action+'...'
        $timer.Start()
    } catch { $status.Text=$_.Exception.Message }
}
$timer = New-Object Windows.Forms.Timer
$timer.Interval=800
$timer.Add_Tick({
    $tail = Get-Content -LiteralPath $script:lastLog -Tail 1 -ErrorAction SilentlyContinue
    if ($tail) { $status.Text=[string]$tail }
    if ($script:running.HasExited) {
        $timer.Stop()
        $script:running.WaitForExit()
        $errors = Get-Content -LiteralPath $script:errLog -ErrorAction SilentlyContinue
        if ($errors) { Add-Content -LiteralPath $script:lastLog -Value $errors }
        if ($script:running.ExitCode -ne 0) { $status.Text='Operation failed. '+($errors | Select-Object -First 1) }
        $script:running.Dispose(); $script:running=$null
    }
})
VideoProfile $false
if (Test-Path -LiteralPath $gameFile) { $inputs.Game.Text=(Get-Content -LiteralPath $gameFile -Raw).Trim() }
try {
    if (Test-Path -LiteralPath $settingsPath) { Assign (Get-Content -LiteralPath $settingsPath -Raw | ConvertFrom-Json) }
    elseif (Test-Path -LiteralPath (Join-Path $root 'launcher-settings.txt')) {
        $old=@(Get-Content -LiteralPath (Join-Path $root 'launcher-settings.txt'))
        if ($old.Count -ge 3) {
            if ($old[3] -eq '1' -or (($old.Count -lt 4 -or $old[3] -eq '0') -and $adapter.Name -match 'RTX')) { VideoProfile $true }
            if ($old.Count -ge 4 -and $old[3] -eq '2') { Assign ([pscustomobject]@{Resolution='1920x1080';Upscaler='off';Preset='default';RayTracing=$false;Backend='auto'}) }
            $inputs.Data.Text=$old[0]; $inputs.Multiplier.Text=@('off','2','3')[[int]$old[1]]; $inputs.Cap.Text=$old[2]
        }
    }
} catch { $status.Text='Could not restore saved settings. '+$_.Exception.Message }
if (!$inputs.Game.Text) { $tabs.SelectedTab=$setup.Parent }
if ($CheckUI) {
    $form.CreateControl()
    Write-Output "$($info.Text) | $($inputs.Resolution.Text) $($inputs.Upscaler.Text) | $($inputs.Count) editable settings"
    $form.Dispose(); return
}
[void]$form.ShowDialog()
$form.Dispose()
