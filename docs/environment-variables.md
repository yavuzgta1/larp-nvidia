# CLI Commands & Environment Variables Reference

---

## 1. CLI Subcommands (`larp.exe`)

| Command | Description |
|---|---|
| `larp.exe run "<game_exe>" --execute [--console series-x\|series-s] [--stream-budget <MB>]` | Runs the title (normally invoked via `series-s.cmd` / `series-x.cmd`). |
| `larp.exe nv-profile` | Shows the current NVIDIA driver shader heap (`0x001ABC0F`) setting for `larp.exe` (no Admin needed). |
| `larp.exe nv-profile --mb 2048` *(or `1024`)* | Creates/updates the `"Larp (shader heap)"` NVIDIA driver profile (run from **Administrator** PowerShell/CMD). |
| `larp.exe nv-profile --remove` | Removes the `"Larp (shader heap)"` NVIDIA profile (requires Administrator). |
| `larp.exe zip-logs` | Bundles `logs/*.log`, `options.ini`, `controls.ini`, `crashes.log`, and `settings.ini` into `Larp\logs\larp-logs-<timestamp>.zip` with your Windows username stripped out. |
| `larp.exe config` | Displays active `LARP_GAME_DIR`, `LARP_CACHE_DIR`, and `LARP_DATA_DIR` paths. |

---

## 2. Environment Variables (`LARP_*`)

Set these in `Larp\bin\launch.ps1` (or in your shell before running `larp.exe run`):

### Input, Mouse & DualSense
| Variable | Values | Default | Description |
|---|---|---|---|
| `LARP_CONTROLS` | `auto`, `mnk`, `pad` | `auto` | `mnk` forces PC Mouse & Keyboard mode; `pad` disables Raw Input mouse capture; `auto` uses KB+M until a gamepad is used. |
| `LARP_MOUSE_SENS` | float (e.g. `1.0`, `1.5`) | `1.0` | Mouse look sensitivity multiplier (can also be set in `controls.ini`). |
| `LARP_MOUSE_INVERT_Y` | `0`, `1` | `0` | Inverts vertical mouse look when `1`. |
| `LARP_WHEEL_SCROLL_INVERT` | `0`, `1` | `0` | Inverts scroll-wheel weapon/radio cycling direction. |
| `LARP_VEHICLE_AUTO_CENTER` | `0`, `1` | `1` | Set `0` to disable camera auto-center nudge behavior. |
| `LARP_PROMPTS` | `auto`, `playstation`, `keys`, `xbox` | `auto` | In-game button icon style (`auto` = PlayStation symbols if DualSense/DS4 connected; `keys` = PC keyboard key caps). |
| `LARP_DS_TRIGGERS` | `0`, `1` | `0` (`1` in `launch.ps1`) | Enables DualSense adaptive triggers over USB & Bluetooth. |
| `LARP_DS_TRIGGER_RUMBLE` | `0`, `1` | `0` | Mirrors controller rumble onto DualSense triggers. |
| `LARP_DS_LIGHTBAR` | `RRGGBB` hex or `off` | blue | Custom DualSense LED lightbar color (e.g. `FF0080`) or `off`. |

### Display, HDR, Upscaling & Frame Generation
| Variable | Values | Default | Description |
|---|---|---|---|
| `LARP_DISPLAY_MODE` | `windowed`, `borderless`, `fullscreen` | `windowed` | Automatically enters Borderless or Exclusive Fullscreen at startup. |
| `LARP_DISPLAY_REFRESH` | `<Hz>` (`24..500`) | desktop | Target refresh rate when `LARP_DISPLAY_MODE=fullscreen`. |
| `LARP_DARK_TITLE` | `auto`, `1`, `0` | `auto` | Applies Windows 10/11 dark title bar (`auto` follows system theme). |
| `LARP_EXPOSURE` | `-2.0` .. `+2.0` | `0.0` | Live brightness offset in EV (also adjustable live in the `F10` menu). |
| `LARP_HDR` | `0`, `1` | `0` | Enables native HDR10 (`DXGI_COLOR_SPACE_RGB_FULL_G2084_NONE_P2020`) when Windows HDR is on. |
| `LARP_HDR_MAX_NITS` | `200..10000` | EDID | Overrides display peak luminance reported to the title in HDR10 mode. |
| `LARP_HDR_PAPER_WHITE` | `80..500` | `150` | SDR HUD / UI brightness in nits when `LARP_HDR=1`. |
| `LARP_MFG_UNLOCKER` | `0`, `1` | `0` | Loads `winmm.dll` from `mfg\` before D3D12/NGX init to unlock DLSS Frame Gen on RTX 30-series GPUs. |
| `LARP_MFG_UNLOCKER_DLL` | `<path>` | unset | Explicit path to MFGUnlocker `winmm.dll`. |
| `LARP_CVV` | `0`, `1`, `off`, `on` | `0` (`off`) | Opt-in NVIDIA NVAPI CPU-Visible VRAM (CVV) for NVIDIA GPUs with Resizable BAR / expanded BAR1 (> 256 MiB) when D3D12 `GPU_UPLOAD` is unavailable (e.g. RTX 20 Turing or Windows 10 / pre-24H2 RTX 30/40/50; also toggleable in `F10` -> `nvapi_cvv`, applies on next start). |
| `LARP_FG_HUDLESS` | `0`, `off`, `false`, `no` to disable | on | Frame generation excludes the title's interface (DLSS-G `HUDLess` / FSR `HUDLessColor`) by capturing the frame before the UI composite. Set to `0` only if that capture misbehaves; frame generation then works as before it existed. |
| `LARP_MOUSE_CAMERA` | `direct`, `1`, `native` | unset (right stick) | Opt-in direct 1:1 mouse camera (no stick deadzone/smoothing) ported from Darner; `LARP_MOUSE_CAMERA_SENS` sets radians per mouse count (default `0.0015`). |
| `LARP_MAP_MOUSE` | `0` to disable | on (mouse & keyboard) | Mouse on the world map: click = waypoint, drag = pan, wheel = zoom, right click = back. |
| `LARP_FIRST_PERSON` | `0`, `1` | `0` | The title's own first-person view (also the `F10` `first_person` row and `F7` in game). Game build 1.0.2.1 only. |

### Mods, AMD Workarounds, Performance & Diagnostics
| Variable | Values | Default | Description |
|---|---|---|---|
| `LARP_NO_MODS` | `0`, `1` | `0` | Skips loading `.dll`/`.asi` files from `mods\` when `1`. |
| `LARP_HOST_NAME` | `<file name>` (e.g. `host.exe`) | unset | From the start of `run --execute` until the mods are loaded (a `winmm.dll` proxy beside `larp.exe`, MFG Unlocker, `mods\`; a library loaded early, such as NVIDIA's, can pull the proxy in on its own), the process' main module goes by this file name, in the same folder, for mods that only start in a host program they know (`GetModuleFileNameW(NULL)` in their `DllMain`). Put back right after, so larp's own path is unchanged. `winmm.dll` is delay-loaded, so a proxy beside `larp.exe` is loaded by full path at that point instead of at process start; the log and the run summary name the `winmm.dll` in use. |
| `LARP_TRAINER` | `0`, `1` | `0` | Maps Z-ROX shared controller-hold page at `0x5A52_4F58_0000`. |
| `LARP_AMD_GLASS_PREPASS` | `0`, `1` | `0` | Keeps breakable-glass shader `cad3ecfdcdcf2a7d` on AMD GPUs when `1` (skipped by default on AMD to prevent `amdxc64` crash). |
| `LARP_LEAVE_OUT` | `<hash1>,<hash2>` | unset | Comma-separated 16-hex-char shader hashes whose pipelines should be skipped. |
| `LARP_PRELOAD_THREADS` | `low`, `medium`, `high`, `max`, `<1..32>` | `high` (75%) | Worker thread count for background shader/pipeline compilation. |
| `LARP_PIPELINE_WAIT_MS` | `<ms>` (e.g. `8`) | `0` (off) | Opt-in per-frame wait budget (ms) for non-lasting graphics pipelines to eliminate shader-compilation hitches while driving. |
| `LARP_LANGUAGE` | `auto`, `en`, `de`, `fr`, `es`, `pl`, `pt-BR`, `tr`, `zh-CN`, `zh-TW` | `auto` (OS UI) | UI/overlay/CLI language (also switchable live in the `F10` menu or via `--lang`). |
| `LARP_DSTORAGE_WORKERS` | `<1..64>` | logical cores | Worker thread count for DirectStorage decompression. |
| `LARP_DSTORAGE_STAGING_MB` | `<16..512>` | `32` | DirectStorage staging buffer size in MiB for fast NVMe drives. |
| `LARP_NO_ADVISOR` | `0`, `1` | `0` | Silences startup NVIDIA shader heap and XMP/EXPO RAM speed warnings. |
| `LARP_D3D12_DEBUG` | `0`, `1` | `0` | Enables the Windows D3D12 debug layer (requires Graphics Tools optional feature). |
| `LARP_QUEUE_SNAPSHOTS` | `1` | Off | Samples queue fence progress, recorded wait targets, and DXGI memory budgets. Reports samples around counted-present gaps of at least 250 ms, on watchdog stalls, and on device removal. |
| `LARP_QUEUE_SNAPSHOTS_SHORT` | 1 | Off | With queue snapshots enabled, samples fences every 12 ms and reports around counted-present gaps from 40 ms. Omits adapter budget queries and retains about 190 ms of history for short-gap diagnosis. |
| `LARP_TRACE_PRESENT_PLANE_WRITES` | `1` | Off | With queue snapshots, reports the latest submitted writable command use of a known first present plane on each host queue. |
| `LARP_PRESENT_SCENE_SIZE` | `1` | Off | Uses the scene plane dimensions when the maximum plane extent has the same aspect ratio. Retains the legacy base-plane composition path. [Native output comparison](output-isolation.md) |
| `LARP_FG_PRESENT_AUDIT` | `1` | Off | Logs frame-generation state and DXGI results for each host present. See [frame-generation evidence](frame-generation-evidence.md) for interval verification. |
| `LARP_TRACE_NATIVE_BINDINGS` | `1` | Off | Reports cumulative translated ray-query bindings to native and empty top levels, plus dropped bindings, at the ordinary present report cadence. These are recorded binding events. |
| `LARP_QUAD_VARIANT_ASYNC` | 1 | Off | Uses the base pipeline until a non-lasting quad mask variant is ready. This can temporarily change the pixels covered by a masked draw. |
| `LARP_TRACE_PSO_HITCH_MS` | Positive integer milliseconds | Off | Logs existing first-use pipeline waits that reach the threshold with the frame tokens, waiting thread, stable recipe, shader IDs, elapsed time and wait outcome. Requests with a recording context also log its list ID, which the host reports with the queue and fence after sending that recording. |
| `LARP_TRACE_LIST_HANDOFF` | `1` | Off | Adds title close, title queue entry and host lock timestamps for recording IDs marked by the first-use pipeline wait trace. Enable with `LARP_TRACE_PSO_HITCH_MS`. |
| `LARP_PHASE_WARMUP_MS` | Positive integer milliseconds | Off | With an on-demand live pipeline plan, admits up to 64 planned objects in plan order at the render-phase loading barrier. Stops admitting jobs at the deadline and lets an active native call finish. No planned jobs start after this window closes. |
| `LARP_TRACE_EXPOSURE_READBACK` | `1` | Off | Logs successful texture read Maps with their layouts and latest relayed/oldest pending copy frames at DEBUG. Does not inspect GPU-written bytes or wait for a copy. |
| `LARP_LIVE_PIPELINE_PLAN` | Path | Off | With on-demand pipelines, reads `direct` or `quad` rows containing the guest recipe and native key. The runtime checks an existing cached blob before publishing a prepared pipeline. |

### Queue progress snapshots

Device-removal reports can name pending command lists even when the driver returns no completed breadcrumbs. At that point a D3D12 fence can also return the removal sentinel. Enable queue snapshots to capture progress before that point. The sampler runs separately from submission and retains 16 samples spaced about 250 ms apart. It leaves submission order and rendering unchanged.

Match a long-gap record to the counted-present token that ended it. Its process-relative timestamp and duration can be compared with the timestamps of the samples printed below it. The observer includes the nearest sample on either side when retained. A busy observer can miss a report. Each sample includes the current submission phase and the number of host submit callers between starting a submission mutex acquisition and obtaining it. Preparation can be active before the submission start counter advances. Treat these as nearby point observations. The count does not cover title queue work before the host submit call or all other users of the mutex. The sampled fence values show progress over an interval while the recorded wait targets alone give no proof of which command held the queue.

For a plain present with a matching origin token, the gap report includes entry into the title present, completion of its held-queue drains, and the start, end and HRESULT of DXGI Present. A nonzero serial and graphics fence belong to that frame's own asynchronous composition list. This identifies its required back-buffer work. It does not identify an earlier producer, establish when the fence completed, or imply scan-out. A zero pair gives no asynchronous fence identity. Frame-generated and unmatched present calls leave the path absent.

The plane-write trace watches each primary plane texture from its first observed present. The asynchronous composition submission samples the latest tracked writable command use on each host queue. A barrier alone is excluded. Compare recording IDs and fence values with pipeline and handoff events. The trace covers the exact texture object, without alias tracking, writes outside the recorded command-use path, or later planes. A compute-queue observation needs separate dependency evidence before it can explain a graphics wait.

For command-list handoff, join the recording ID from the first-use wait to the title close, title queue entry and host handoff fields. The close applies to the whole title list, including its split parts. Compare host submission and fence numbers when a title resubmits the same recording. The queue-entry timestamp precedes any time held by the runtime waiting for dependencies. These events identify timing boundaries for observed recordings. The producer of a presented plane still requires separate evidence.

Compare the host's first observed stall with the queue fence positions and wait targets in these samples. A pending wait can explain why a queue could not advance once it reached that wait. Its presence alone cannot place the queue at that command. A high reported memory usage can guide a residency trace. It cannot identify an eviction or a faulting resource. The debug layer is an alternative when the failure occurs quickly and produces validation messages. [Fence completion values](https://learn.microsoft.com/en-us/windows/win32/api/d3d12/nf-d3d12-id3d12fence-getcompletedvalue) · [Queue wait semantics](https://learn.microsoft.com/en-us/windows/win32/api/d3d12/nf-d3d12-id3d12commandqueue-wait)
