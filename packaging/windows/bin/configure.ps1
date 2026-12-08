param([string]$GameDir)
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $PSScriptRoot
if (!$GameDir) { $GameDir = Read-Host 'Folder containing your game_scarlett_master.exe' }
$GameDir = $GameDir.Trim().Trim('"')
if (!$GameDir) { throw 'A game folder is required.' }
if (!(Test-Path -LiteralPath (Join-Path $GameDir 'game_scarlett_master.exe') -PathType Leaf)) {
    throw "No game_scarlett_master.exe in $GameDir."
}
$resolved = (Resolve-Path -LiteralPath $GameDir).ProviderPath
Set-Content -LiteralPath (Join-Path $here 'game-dir.txt') -Value $resolved -Encoding UTF8
Write-Host 'Game folder saved. Open series-x.cmd to launch.'
