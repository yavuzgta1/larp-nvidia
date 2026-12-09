param([int]$GameProcess, [long]$StartTicks, [string]$RuntimeLog, [string]$PipelinePlan)
$ErrorActionPreference = 'Stop'
Add-Type -Path (Join-Path $PSScriptRoot 'Startup.cs') -ReferencedAssemblies System.Windows.Forms,System.Drawing,System.Core
[LarpNvidia.Startup]::Run($GameProcess, $StartTicks, $RuntimeLog, $PipelinePlan)
