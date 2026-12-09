param(
    [switch]$Intro,
    [switch]$SeriesS,
    [string]$GameDir,
    [string]$PreparedCache,
    [switch]$PlanOnly
)

$ErrorActionPreference = 'Stop'
$bin = $PSScriptRoot
$here = Split-Path -Parent $bin
if (!$GameDir) {
    $config = Join-Path $here 'game-dir.txt'
    if (!(Test-Path -LiteralPath $config -PathType Leaf)) { throw 'Run configure.cmd first.' }
    $GameDir = (Get-Content -LiteralPath $config -TotalCount 1).Trim()
}
if (!$GameDir) { throw 'The game directory is empty. Run configure.cmd again.' }
if (![IO.Path]::IsPathRooted($GameDir)) { $GameDir = Join-Path $here $GameDir }
$gameExe = Join-Path $GameDir 'game_scarlett_master.exe'
if (!(Test-Path -LiteralPath $gameExe -PathType Leaf)) { throw "Game executable is missing at $gameExe." }
$gameExe = (Resolve-Path -LiteralPath $gameExe).ProviderPath

$settings = @{
    frame_rate = '60'; stream_budget = 'default'; resolution = '2560x1440';
    scene_scale = '1.0'; upscaler = 'dlss'; frame_generation = '2'
}
foreach ($line in (Get-Content -LiteralPath (Join-Path $here 'options.ini'))) {
    $entry = ($line -replace '[;#].*$', '').Trim()
    if (!$entry) { continue }
    $name, $value = $entry -split '=',2 | ForEach-Object { $_.Trim() }
    if (!$value -or !$settings.ContainsKey($name)) { throw "Invalid options.ini entry: $line" }
    $settings[$name] = $value
}
if ($settings.frame_rate -notin '30','40','60' -or $settings.stream_budget -notmatch '^(default|[1-9][0-9]{0,6})$' -or
    $settings.resolution -notmatch '^[1-9][0-9]{2,4}x[1-9][0-9]{2,4}$' -or
    $settings.scene_scale -notmatch '^(0\.[0-9]+|1(\.0+)?)$' -or
    $settings.upscaler -notin 'dlss','fsr' -or $settings.frame_generation -notin 'off','2','3') {
    throw 'Invalid portable render settings in options.ini.'
}

$manifest = Get-Content -LiteralPath (Join-Path $here 'manifest.json') -Raw | ConvertFrom-Json
foreach ($file in $manifest.files) {
    $path = Join-Path $here $file.path
    if (!(Test-Path -LiteralPath $path -PathType Leaf)) { throw "Package file is missing: $($file.path)" }
}
$binary = Join-Path $bin 'larp.exe'
if ((Get-FileHash -LiteralPath $binary).Hash -ne $manifest.executable_sha256) { throw 'Executable checksum mismatch.' }
$cache = Join-Path $here 'cache'
$logDir = Join-Path $here ('logs/' + (Get-Date -Format 'yyyyMMdd-HHmmss-fff'))
$runtime = [ordered]@{
    LARP_GAME_DIR = Split-Path -Parent $gameExe
    LARP_DATA_DIR = Join-Path $here 'data'
    LARP_CACHE_DIR = $cache
    LARP_SHADER_REPLACE = Join-Path $bin 'shader-replace'
    LARP_DLSS_PATH = Join-Path $bin 'dlss'
    LARP_FSR_PATH = Join-Path $bin 'fsr'
    LARP_FRAME_RATE = $settings.frame_rate
    LARP_RESOLUTION = $settings.resolution
    LARP_UPSCALER_SCALE = $settings.scene_scale
    LARP_UPSCALER = $settings.upscaler
    LARP_FRAME_GENERATION = $settings.frame_generation
    LARP_DSTORAGE_CACHE_GB = '0'
    LARP_DISPLAY_MODE = 'windowed'
    LARP_PRELOAD_THREADS = '2'
    LARP_PIPELINES_ON_DEMAND = '1'
    LARP_SERIAL_COLD_PIPELINES = '1'
    LARP_AFTERMATH_PATH = Join-Path $bin 'aftermath'
    LARP_AFTERMATH = Join-Path $logDir 'aftermath'
    LARP_AFTERMATH_RESOURCE_ONLY = '1'
    LARP_FG_PRESENT_AUDIT = '1'
    LARP_TRACE_RELEASE = '1'
    LARP_TRACE_NATIVE_BINDINGS = '1'
    LARP_TRACE_PSO_HITCH_MS = '25'
    LARP_LOG = 'info,larp_hle::modules::gameinput::script=debug,larp_gpu::frame=trace,larp_gpu::rt=debug,larp_gpu::dlss=debug,larp_gpu::pipeline::make=debug,larp_gpu::aftermath=debug'
}
if ($settings.frame_generation -ne 'off') {
    $runtime['LARP_FRAME_GENERATOR'] = 'dlss'
}
if ($settings.frame_generation -eq '3') {
    $runtime['LARP_DISPLAY_MODE'] = 'borderless'
    $runtime['LARP_FG_PACE_AFTER_COPY'] = '1'
    $runtime['LARP_FG_REMAINING_INTERVAL'] = '1'
}
$cacheMode = 'on-demand'
if ($PreparedCache) {
    if ($SeriesS) { throw 'The captured preload plan uses the Series X profile.' }
    $existing = (Resolve-Path -LiteralPath $PreparedCache).ProviderPath
    $pipelineDir = Join-Path $existing 'pipelines'
    foreach ($inputFile in 'created-pipelines.bin','created-shaders.bin') {
        if (!(Test-Path -LiteralPath (Join-Path $pipelineDir $inputFile) -PathType Leaf)) {
            throw "Prepared cache is missing $inputFile. Omit -PreparedCache for normal on-demand startup."
        }
    }
    $sample = Get-ChildItem -LiteralPath (Join-Path $pipelineDir 'blobs') -File -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
    if (!$sample) { throw 'Prepared cache contains no native pipeline blobs.' }
    $runtime.LARP_CACHE_DIR = $existing
    $runtime['LARP_LIVE_PIPELINE_PLAN'] = Join-Path $bin 'profiles/prepared.plan'
    $runtime['LARP_LIVE_MESH_PREPARE'] = '1'
    $runtime['LARP_MIN_PHASE_HOLD_MS'] = '420000'
    $runtime['LARP_PHASE_WARMUP_MS'] = '3600000'
    $runtime['LARP_ARCHIVE_MESH_RECIPE'] = 'unregistered'
    $runtime['LARP_ARCHIVE_QUAD_WITH_BASE'] = '1'
    $runtime['LARP_ARCHIVE_DIRECT_RECIPES'] = '3e1221d183a0bae690bf40a7dde15927'
    $runtime['LARP_BIND_VERIFY'] = '1'
    $runtime['LARP_BIND_VERIFY_MEASURE'] = '1'
    $runtime['LARP_DETAILED_BARRIER_STATS'] = '1'
    $runtime['LARP_TRACE_LIST_HANDOFF'] = '1'
    $runtime['LARP_TRACE_PRESENT_PLANE_WRITES'] = '1'
    $runtime['LARP_TRACE_REQUEST_WORKER'] = '1'
    $runtime['LARP_QUEUE_SNAPSHOTS'] = '1'
    $runtime['LARP_QUEUE_SNAPSHOTS_SHORT'] = '1'
    $cacheMode = 'prepared'
}

$console = if ($SeriesS) { 'series-s' } else { 'series-x' }
$args_ = @('run', ('"{0}"' -f $gameExe), '--execute', '--console', $console)
if ($settings.stream_budget -ne 'default') { $args_ += @('--stream-budget', $settings.stream_budget) }
if (!$Intro) { $args_ += @('--', '-skipToIIS') }
$plan = [ordered]@{ Executable=$binary; Arguments=$args_; WorkingDirectory=$here; Revision=$manifest.source; CacheMode=$cacheMode; Environment=$runtime; Logs=$logDir }
if ($PlanOnly) {
    $plan | ConvertTo-Json -Depth 5
    return
}
if (Get-Process larp,darner,leonida,leonida_sm,game_scarlett_master -ErrorAction SilentlyContinue) {
    throw 'A game runtime is already active.'
}
[void](New-Item -ItemType Directory -Path $runtime.LARP_CACHE_DIR,$runtime.LARP_DATA_DIR,$logDir -Force)
foreach ($setting in (Get-ChildItem Env: | Where-Object { $_.Name -like 'LARP_*' -or $_.Name -eq 'RUST_LOG' })) {
    [Environment]::SetEnvironmentVariable($setting.Name, $null, 'Process')
}
foreach ($setting in $runtime.GetEnumerator()) {
    [Environment]::SetEnvironmentVariable($setting.Key, $setting.Value, 'Process')
}
$game = Start-Process -FilePath $binary -WorkingDirectory $here -ArgumentList $args_ -NoNewWindow -PassThru -RedirectStandardOutput (Join-Path $logDir 'runtime.stdout.log') -RedirectStandardError (Join-Path $logDir 'runtime.stderr.log')
[void]$game.Handle
$uiArgs = @('-NoProfile', '-STA', '-ExecutionPolicy', 'Bypass', '-File', ('"{0}"' -f (Join-Path $bin 'startup.ps1')),
    '-GameProcess', $game.Id, '-StartTicks', $game.StartTime.ToUniversalTime().Ticks,
    '-RuntimeLog', ('"{0}"' -f (Join-Path $logDir 'runtime.stderr.log')))
if ($PreparedCache) { $uiArgs += @('-PipelinePlan', ('"{0}"' -f $runtime.LARP_LIVE_PIPELINE_PLAN)) }
Start-Process powershell.exe -ArgumentList $uiArgs -WindowStyle Hidden
$plan['Process'] = $game.Id
$plan | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $logDir 'run.json') -Encoding UTF8
Write-Host "Game logs are recording in $logDir"
$game.WaitForExit()
exit $game.ExitCode

