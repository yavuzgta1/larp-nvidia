# larp-nvidia

[GitHub repository](https://github.com/yavuzgta1/larp-nvidia) | [GTAHub mirror](https://git.gtahub.st/yavuzgta/larp-nvidia)

[![GPL license](https://img.shields.io/badge/license-GPL--3.0--or--later-blue)](LICENSE)

larp-nvidia is a Windows compatibility build derived from **LARP**, which grew out of **VIctory**. LARP and VIctory provide the foundation that loads the Xbox Series executable and translates its graphics commands and shaders for PC hardware. larp-nvidia builds on that work. It reads game files supplied by the player. [LARP source](https://github.com/gamingwithhomie/larp) · [VIctory source](https://github.com/Marvisak/VIctory)

## Player-tested Windows 2x profile

The v0.2.0-minixs2x.2 prerelease packages the original MiniXS v2.1.1 executable with the player’s preferred native 1440p DLAA K profile, hardware RT and NVIDIA 2× frame generation. The storefront test verified the in-world render size, output size and NGX configuration. Window edges can still shimmer or appear soft. Extract the ZIP and run **Play-2x.cmd**. [Windows DLAA prerelease](https://github.com/yavuzgta1/larp-nvidia/releases/tag/v0.2.0-minixs2x.2) · [Previous Quality prerelease](https://github.com/yavuzgta1/larp-nvidia/releases/tag/v0.2.0-minixs2x.1) · [Profile details](packaging/windows/minixs-2x/README.md).

## Quick start for Windows

The renamed source is available now. Once a tested Windows FULL archive appears on the releases page, use these steps.

1. Extract the entire archive to a writable folder.
2. Open the extracted Larp folder and run **configure.cmd**. Select your existing game folder containing **game_scarlett_master.exe**.
3. Run **series-x.cmd**. A fresh install builds its own cache during play. The first launch can spend several minutes on one frame while it compiles pipelines. In one RTX 5070 test, waits on the first heavy frame spanned 7 minutes 28 seconds. Keep the portable cache for subsequent runs.

[Release notes and known issues](https://github.com/yavuzgta1/larp-nvidia/releases) · [Portable setup and prepared-cache instructions](packaging/windows/README.txt)

## What larp-nvidia changes

- **Pipeline preparation.** larp-nvidia can use a recorded plan to prepare selected graphics and compute pipelines during startup. The plan pairs each game pipeline with a cached driver binary. We check whether it is ready when the game first draws with it. A fresh installation can also build its own cache during play.
- **Frame pacing.** We measure the longest gap between completed frames on repeatable routes and count gaps above 50, 100, 250 and 500 ms. Driving tests also track whether the CPU submitted the work for a late frame in time. This helps distinguish a compilation wait from a frame that took longer to render on the GPU.
- **Image quality.** Our reference is the Xbox Series X presentation at a 2560×1440 scene resolution with hardware ray tracing and frame generation off. We compare lighting, shadows, water and texture detail against an accepted capture when testing a pacing change. The Windows output resolution is measured separately.
- **Windows presentation.** The launcher uses a top-center pipeline progress bar based on LARP’s layout. The intended game caption is **Americas | larp-nvidia**, followed by live frame statistics.

## Current status

In local play, official LARP looked slightly better overall and larp-nvidia felt smoother. Those observations came from different sessions. A matched driving route is still needed to quantify the difference. Long stalls, occasional GPU device loss and lighting that changes as traffic passes remain open issues. Repeatable driving below a 50 ms maximum rendered-frame gap is the project target.

## Series X profile

The Windows launcher displays preload progress before frames appear. It shows a count for a prepared pipeline plan. The game window uses the larp-nvidia name and retains its live frame statistics.

The Series X profile requests a 2560×1440 scene and resolve, hardware DXR, a 60 FPS title cap and 2× DLSS frame generation by default. In options.ini, set frame_generation to 3 for the borderless DLSS profile, or set frame_rate to 30 and frame_generation to off to reproduce the native timing reference. The measured build presented to a 3840×2160 swap chain. A fresh extraction creates its own cache as you play. Instructions for reusing a compatible prepared cache are in the [portable guide](packaging/windows/README.txt).

In a prepared-cache NVIDIA test, 3× mode reached 72.29 displayed FPS from 24.09 original FPS at a stationary sunset viewpoint. A four-second walk from the same save reached 66.14 displayed FPS and a 43.67 ms longest display interval. Windows used independent flip throughout. Picture spacing varied, and high-speed driving needs a longer test.

## Measured memory use

On December 9 we sampled the first minute in-world on an RTX 5070 with 12 GB VRAM and 32 GB installed RAM, at native 2560x1440 with hardware RT and frame generation off. The Windows process working set ranged from **22.24 to 22.62 GiB** and private committed memory from **21.30 to 23.13 GiB** across 20 samples. Across 30 NVIDIA driver samples in that same minute, **total dedicated memory used on the GPU was 9.41 to 10.04 GiB**, including the desktop and other applications. These observations come from one development run and do not establish a minimum requirement, a leak, or the cause of a crash.

## Known issues

At the gas-station storefront, the shop windows and wall can shimmer while the character stands still with frame generation off. The reflected window showed more temporal variation than the sampled upper wall. Shadows near the tires of moving vehicles can also fluctuate with frame generation off. The GPU device can be lost while driving. Vehicle body lighting can change abruptly as traffic passes. The release includes resource-only NVIDIA Aftermath diagnostics. Loading and frame times depend on the route, driver and cache history.

## Source layout

| Directory | Contents |
| --- | --- |
| [apps](apps) | The LARP command-line application used by larp-nvidia |
| [crates](crates) | The Windows compatibility runtime, renderer and shader translation |
| [shaders](shaders) | Shader sources and replacement materials |
| [locales](locales) | Runtime translations |
| [docs](docs) | Setup, controls, configuration and troubleshooting |
| [packaging/windows](packaging/windows) | Portable launchers, release settings, shader overrides and manifest |

The release source is based on LARP revision `dd8115d42859b1359cc628301d109a28dab9c2eb`. The crate and executable retain their upstream names. Use the pinned Rust toolchain and the upstream [build instructions](README-upstream.md). For the release configuration the Cargo command is `cargo build --release -p larp --features aftermath`. The portable archive includes the runtime dependencies listed in its manifest.

The source is distributed under the [GNU GPL](LICENSE). Upstream credits and third-party notices are in the [LARP README](README-upstream.md) and [portable notices](packaging/windows/licenses).

