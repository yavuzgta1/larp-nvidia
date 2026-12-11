[CmdletBinding()]
param(
    [string]$GamePath,
    [string]$DataDirectory,
    [switch]$Check
)
$ErrorActionPreference = 'Stop'
$exe = Join-Path $PSScriptRoot 'MiniXS.exe'
$expected = '2FC4898D57BB6D106933203A9AB7858AAD5112E2A599AA22A8333ABF54FDB697'
if ((Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash -ne $expected) {
    throw 'MiniXS.exe differs from the tested storefront release.'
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
$runtime = Join-Path $env:LOCALAPPDATA 'victory/nvidia-sdk/Streamline/bin/x64'
$playArgs = @('play', $game.FullName, '--res', '3840x2160', '--dlss', 'quality',
    '--fg-type', 'dlss', '--framegen', 'off', '--fps', '60',
    '--set', 'LARP_HW_RT=1', '--set', 'VICTORY_HW_RT=1',
    '--set', "LARP_DLSS_PATH=$runtime", '--set', 'LARP_DLSS_PRESET=K')
if (!$DataDirectory) { $DataDirectory = Join-Path $env:LOCALAPPDATA 'victory/data' }
$cache = Join-Path $env:LOCALAPPDATA 'larp-nvidia/storefront-cache'
$playArgs += @('--set', "LARP_DATA_DIR=$DataDirectory", '--set', "LARP_CACHE_DIR=$cache",
    '--set', "VICTORY_CACHE_DIR=$cache", '--set', 'LARP_HALF_LOWERING=3',
    '--set', 'LARP_MOUSE_CAMERA=stick', '--set', 'LARP_KEYBOARD_DRIVING=0',
    '--set', 'LARP_FLIGHT_MOUSE=0', '--set', 'LARP_VEHICLE_AUTO_CENTER=1')
if ($Check) { $playArgs; return }
Set-Content -LiteralPath $config -Value $game.FullName -Encoding UTF8
Push-Location -LiteralPath $PSScriptRoot
try {
    if (!(Test-Path -LiteralPath (Join-Path $runtime 'nvngx_dlssg.dll')) -or
        !(Test-Path -LiteralPath (Join-Path $runtime 'nvngx_dlss.dll'))) {
        & $exe get-dlss
        if ($LASTEXITCODE -ne 0) { throw 'The NVIDIA runtime installation failed.' }
    }
    & $exe @playArgs
    exit $LASTEXITCODE
} finally { Pop-Location }
