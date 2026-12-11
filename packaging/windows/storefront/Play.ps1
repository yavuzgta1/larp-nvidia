[CmdletBinding()]
param(
    [string]$GamePath,
    [string]$SettingsFile,
    [string]$DataDirectory,
    [ValidateSet('off','2','3','4')][string]$FrameGeneration = 'off',
    [ValidateRange(1, 1000)][int]$FpsCap = 60,
    [ValidateSet('auto','rtx','native')][string]$Profile = 'auto',
    [ValidateSet('play','setup','warm')][string]$Action = 'play',
    [switch]$Check
)
$ErrorActionPreference = 'Stop'
$exe = Join-Path $PSScriptRoot 'MiniXS.exe'
$expected = '2FC4898D57BB6D106933203A9AB7858AAD5112E2A599AA22A8333ABF54FDB697'
if ((Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash -ne $expected) {
    throw 'MiniXS.exe differs from the tested storefront release.'
}
if ($SettingsFile) {
    $settings = Get-Content -LiteralPath $SettingsFile -Raw | ConvertFrom-Json
    if (!$GamePath) { $GamePath = $settings.Game }
    if (!$DataDirectory) { $DataDirectory = $settings.Data }
    if ($settings.Cap -notmatch '^[0-9]{1,4}$' -or [int]$settings.Cap -lt 1 -or [int]$settings.Cap -gt 1000) { throw 'FPS cap must be between 1 and 1000.' }
    $FpsCap = [int]$settings.Cap
}
$config = Join-Path $PSScriptRoot 'game-path.txt'
if (!$GamePath -and (Test-Path -LiteralPath $config)) {
    $GamePath = (Get-Content -LiteralPath $config -Raw).Trim()
}
if (!$GamePath) {
    Add-Type -AssemblyName System.Windows.Forms
    $dialog = New-Object System.Windows.Forms.OpenFileDialog
    $dialog.Title = 'Select your Xbox Series game executable'
    $dialog.Filter = 'Xbox Series game executable|game_scarlett_master.exe'
    if ($dialog.ShowDialog() -ne 'OK') { return }
    $GamePath = $dialog.FileName
    $dialog.Dispose()
}
if (Test-Path -LiteralPath $GamePath -PathType Container) {
    $GamePath = Join-Path $GamePath 'game_scarlett_master.exe'
}
$game = Get-Item -LiteralPath $GamePath
if ($game.PSIsContainer -or $game.Name -ne 'game_scarlett_master.exe') {
    throw 'Select game_scarlett_master.exe from your game directory.'
}
$victoryHome = if ($env:VICTORY_HOME) { $env:VICTORY_HOME } else { Join-Path $env:LOCALAPPDATA 'victory' }
$runtime = Join-Path $victoryHome 'nvidia-sdk/Streamline/bin/x64'
if (![Environment]::Is64BitOperatingSystem) { throw 'This build requires 64-bit Windows.' }
if ($Profile -eq 'auto') {
    $adapters = @(Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Name)
    $Profile = if ($adapters -match 'NVIDIA.*RTX') { 'rtx' } else { 'native' }
}
$isRtx = $Profile -eq 'rtx'
if ($isRtx) {
    $playArgs = @('play', $game.FullName, '--res', '3840x2160', '--dlss', 'quality',
        '--fg-type', 'dlss', '--framegen', $FrameGeneration, '--fps', $FpsCap.ToString(),
        '--set', 'LARP_HW_RT=1', '--set', 'VICTORY_HW_RT=1',
        '--set', "LARP_DLSS_PATH=$runtime", '--set', 'LARP_DLSS_PRESET=K')
} else {
    $playArgs = @('play', $game.FullName, '--res', '1920x1080', '--dlss', 'off',
        '--framegen', 'off', '--fps', $FpsCap.ToString(),
        '--set', 'LARP_HW_RT=0', '--set', 'VICTORY_HW_RT=0')
}
$usesFsr = $false
if ($SettingsFile) {
    $settings = Get-Content -LiteralPath $SettingsFile -Raw | ConvertFrom-Json
    $GameResolution = [string]$settings.Resolution
    if ($GameResolution -notmatch '^(native|[1-9][0-9]{2,4}x[1-9][0-9]{2,4})$') { throw 'Invalid output resolution.' }
    if ($settings.Upscaler -notin @('off','dlaa','quality','balanced','performance','ultra-quality','ultra-performance')) { throw 'Invalid upscaler.' }
    if ($settings.Backend -notin @('auto','dlss','fsr','xess','mvfg','ditto')) { throw 'Invalid frame generation backend.' }
    if ($settings.Multiplier -notin @('off','2','3','4')) { throw 'Invalid frame generation multiplier.' }
    if ($settings.Preset -notmatch '^(default|[A-M])$') { throw 'Invalid DLSS preset.' }
    if ($settings.Language -notmatch '^(auto|[a-z]{2}(-[A-Za-z]{2})?)$') { throw 'Invalid language.' }
    if ($settings.RayTracing -isnot [bool] -or $settings.SeriesS -isnot [bool] -or $settings.FgReady -isnot [bool]) { throw 'Invalid hardware profile.' }
    $FrameGeneration = $settings.Multiplier
    $rt = [int]$settings.RayTracing
    $playArgs = @('play',$game.FullName,'--res',$GameResolution,'--dlss',$settings.Upscaler,
        '--fg-type',$settings.Backend,'--framegen',$FrameGeneration,'--fps',$FpsCap.ToString(),
        '--set',"LARP_HW_RT=$rt",'--set',"VICTORY_HW_RT=$rt",'--lang',$settings.Language)
    $fgEnabled = $FrameGeneration -ne 'off' -or $settings.FgReady
    $autoRtx = $settings.Backend -eq 'auto' -and $Profile -eq 'rtx'
    $isRtx = $settings.Upscaler -ne 'off' -or ($fgEnabled -and ($settings.Backend -eq 'dlss' -or $autoRtx))
    $usesFsr = $fgEnabled -and $settings.Backend -eq 'fsr'
    if ($isRtx) { $playArgs += @('--set',"LARP_DLSS_PATH=$runtime") }
    if ($settings.Preset -ne 'default') { $playArgs += @('--set',"LARP_DLSS_PRESET=$($settings.Preset)") }
    if ($settings.SeriesS) { $playArgs += '--series-s' }
    if ($settings.FgReady) { $playArgs += '--framegen-ready' }
    if ($settings.StreamBudget -notmatch '^(title|off|[0-9]{1,6})$') { throw 'Invalid stream budget.' }
    if ($settings.StreamBudget -ne 'title') { $playArgs += @('--stream-budget',$settings.StreamBudget) }
    if ($settings.CardBudget -notmatch '^[0-9]{1,6}$') { throw 'Invalid GPU budget.' }
    if ([int]$settings.CardBudget -gt 0) { $playArgs += @('--card-budget',$settings.CardBudget) }
}
if (!$DataDirectory) { $DataDirectory = Join-Path $env:LOCALAPPDATA 'victory/data' }
$cache = Join-Path $env:LOCALAPPDATA 'larp-nvidia/storefront-cache'
$playArgs += @('--set', "LARP_DATA_DIR=$DataDirectory", '--set', "LARP_CACHE_DIR=$cache",
    '--set', "VICTORY_CACHE_DIR=$cache", '--set', 'LARP_HALF_LOWERING=3',
    '--set', 'LARP_MOUSE_CAMERA=stick', '--set', 'LARP_KEYBOARD_DRIVING=0',
    '--set', 'LARP_FLIGHT_MOUSE=0', '--set', 'LARP_VEHICLE_AUTO_CENTER=1')
if ($SettingsFile) {
    $seen = @{}
    foreach ($entry in ([string]$settings.Overrides -split '\r?\n')) {
        if (!$entry.Trim()) { continue }
        if ($entry -notmatch '^((LARP|VICTORY)_[A-Z0-9_]+)=(.*)$') { throw 'Use KEY=value for each advanced override.' }
        $key = $Matches[1]
        if ($seen.ContainsKey($key)) { throw "Duplicate override: $key" }
        $seen[$key] = $true
        for ($i = $playArgs.Count - 2; $i -ge 0; $i--) {
            if ($playArgs[$i] -eq '--set' -and $playArgs[$i+1].StartsWith("$key=")) {
                $playArgs[$i+1] = $entry
                break
            }
        }
        if ($i -lt 0) { $playArgs += @('--set',$entry) }
    }
}
if ($Action -eq 'warm') { $playArgs += '--preload' }
if ($Check) { $playArgs; return }
function Ensure-Runtime([string]$Directory, [string[]]$Libraries, [string]$Command) {
    $missing = @($Libraries | Where-Object { !(Test-Path -LiteralPath (Join-Path $Directory $_) -PathType Leaf) })
    if ($missing.Count) {
        Write-Output "STEP Installing components with $Command..."
        & $exe $Command
        if ($LASTEXITCODE -ne 0) { throw "Runtime setup failed during $Command." }
        foreach ($file in $Libraries) {
            if (!(Test-Path -LiteralPath (Join-Path $Directory $file) -PathType Leaf)) {
                throw "Setup could not locate $file after $Command."
            }
        }
    }
}
Set-Content -LiteralPath $config -Value $game.FullName -Encoding UTF8
Push-Location -LiteralPath $PSScriptRoot
try {
    Write-Output "STEP Preparing $Profile graphics profile..."
    Ensure-Runtime (Join-Path $PSScriptRoot 'D3D12') @('D3D12Core.dll','d3d12SDKLayers.dll') 'get-d3d12'
    if ($isRtx) {
        $libraries = @('nvngx_dlss.dll','sl.common.dll','sl.interposer.dll','sl.dlss.dll')
        if (($FrameGeneration -ne 'off' -or ($settings -and $settings.FgReady)) -and (!$SettingsFile -or $settings.Backend -in @('dlss','auto'))) { $libraries += @('nvngx_dlssg.dll','sl.dlss_g.dll','sl.reflex.dll','sl.pcl.dll') }
        Ensure-Runtime $runtime $libraries 'get-dlss'
    }
    if ($usesFsr) {
        Ensure-Runtime (Join-Path $victoryHome 'amd-fidelityfx') @('amd_fidelityfx_loader_dx12.dll','amd_fidelityfx_framegeneration_dx12.dll','amd_fidelityfx_upscaler_dx12.dll') 'get-fsr'
    }
    [void][IO.Directory]::CreateDirectory($cache)
    [void][IO.Directory]::CreateDirectory($DataDirectory)
    if ($Action -eq 'setup') { Write-Output 'Setup complete.'; return }
    if ($Action -eq 'warm') { Write-Output 'STEP Warming known pipelines...' }
    else { Write-Output 'STEP Starting game...' }
    & $exe @playArgs
    exit $LASTEXITCODE
} finally { Pop-Location }
