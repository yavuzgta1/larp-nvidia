[CmdletBinding()]
param(
    [string]$GamePath,
    [string]$DataDirectory,
    [switch]$Check
)
$ErrorActionPreference = 'Stop'
$exe = Join-Path $PSScriptRoot 'MiniXS.exe'
$expected = 'FFB6A637BDEF91749EB652102BB7139F3980273D09D776FB7982E8A8EE50A39E'
if ((Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash -ne $expected) {
    throw 'MiniXS.exe differs from the v2.1.1 release.'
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
$playArgs = @('play', $game.FullName, '--res', '2560x1440', '--dlss', 'quality',
    '--fg-type', 'dlss', '--framegen', '2', '--fps', '60',
    '--set', 'LARP_HW_RT=1', '--set', 'VICTORY_HW_RT=1',
    '--set', "LARP_DLSS_PATH=$runtime", '--set', 'LARP_DLSS_PRESET=K')
if ($DataDirectory) {
    $data = Get-Item -LiteralPath $DataDirectory
    if (!$data.PSIsContainer) { throw 'DataDirectory must be a save-data folder.' }
    $playArgs += @('--set', "LARP_DATA_DIR=$($data.FullName)")
}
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
