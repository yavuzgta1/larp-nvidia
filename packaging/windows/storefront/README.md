# larp-nvidia for Windows

Run your own Xbox Series game files on Windows x64. The launcher lets you configure the renderer, install graphics components and select your local save directory.

[Windows v0.3.1 launcher prerelease](https://github.com/yavuzgta1/larp-nvidia/releases/tag/v0.3.1) · [GTAHub mirror](https://git.gtahub.st/yavuzgta/larp-nvidia/releases/tag/v0.3.1) · [Stable v0.3.0](https://github.com/yavuzgta1/larp-nvidia/releases/tag/v0.3.0)

## Set up and play

1. Download **larp-nvidia-v0.3.1-windows-x64.zip**, extract it into a writable folder, and open **Larp/larp-nvidia-launcher.exe**.
2. In **Installation**, browse to **game_scarlett_master.exe** in your game folder. The save directory defaults to `%LOCALAPPDATA%\victory\data`. Choose your existing directory if your saves are elsewhere.
3. In **Graphics**, review the detected adapter, memory and driver. **Apply recommended settings** chooses a starting profile for your hardware. To reproduce the reviewed RTX visual settings, select **Apply approved RTX storefront settings**.
4. Choose **Play**. The launcher checks required components and fetches missing supported runtimes. Use **Set up / repair runtimes** to check these separately or **Warm pipelines** to preload known pipelines. First runs can take longer as the local cache fills.

**Save settings** remembers your choices in the extracted folder. Each run takes a snapshot of its settings so changes you make during a session apply to the next launch. **View log** opens the last operation in the current launcher session. The default shader cache lives in `%LOCALAPPDATA%\larp-nvidia\storefront-cache`.

## Graphics and hardware

| | Recommended settings | Approved RTX storefront settings |
| --- | --- | --- |
| Output | 1080p starting point, with higher RTX resolutions on suitable displays and memory configurations | 3840 × 2160 |
| Reconstruction | DLSS Quality on RTX, native on other adapters | DLSS Quality, preset K, 2560 × 1440 input |
| Hardware ray tracing | Enabled on RTX with sufficient reported RAM and VRAM | On |
| Frame generation | Off | Off |
| Frame rate cap | 60 FPS | 60 FPS |

**Apply native 1080p compatibility settings** selects 1920 × 1080 with native rendering and hardware ray tracing off. You can set custom output dimensions, DLAA or DLSS mode, model preset, ray tracing, Series S profile, frame cap, frame generation backend and multiplier. Feature support depends on the renderer, hardware, driver and installed libraries. **Advanced** includes language, VRAM and streaming budgets, and per-run `LARP_` or `VICTORY_` overrides. Apply a profile again to restore its graphics defaults.

**Find and download applicable driver** queries Windows Update for display drivers matched to your hardware. Windows may already have the newest driver in its catalog. An administrator can confirm individual downloads. Standard accounts can open Optional Updates from the launcher. Driver installation is handled by Windows. Direct3D 12, NVIDIA Streamline and AMD FidelityFX graphics components are checked separately during runtime setup.

## Renderer

This release uses the MiniXS-derived renderer at revision `195d37e`. Its RTX profile was tested at the nighttime storefront, where reconstructing 1440p to 4K improved the appearance of window edges. The renderer includes guarded DXR meshlet decoding, checks on overlapping alias allocations, and a memory-pressure limit for background pipeline workers.

## Performance

This renderer reached **23.3–27.0 rendered FPS** across five warm-cache samples on an RTX 5070 with the RTX profile and frame generation off. The longest interval between presents was **56.2 ms** across 664 frames. At 27.0 FPS the process used 9.92 GiB of RAM (working set), 22.67 GiB of private commit, and 9,283 MB of dedicated video memory on that system. A steady 60 rendered FPS is still a development target. First-run compilation, driving hitches, and shimmer on fine window trim remain known issues. Some outdoor sprinkler droplets can flash white. Extended driving and crash rates still need verification.

## Source and credits

The Windows ZIP includes the launcher source and PowerShell scripts. The separate renderer source ZIP corresponds to the bundled MiniXS executable. Earlier Windows downloads remain available. [Previous prereleases](https://github.com/yavuzgta1/larp-nvidia/releases)

larp-nvidia builds on VIctory, LARP and MiniXS. [VIctory](https://github.com/Marvisak/VIctory) · [LARP](https://github.com/gamingwithhomie/larp) · [MiniXS](https://github.com/Androtim/MiniXS)
