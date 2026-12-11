# larp-nvidia for Windows

Play from your own Xbox Series game files on Windows x64. The launcher detects your graphics adapter, sets up the runtime components for your profile, and remembers your game and save locations.

[Download for Windows](https://github.com/yavuzgta1/larp-nvidia/releases/tag/v0.3.0) · [GTAHub mirror](https://git.gtahub.st/yavuzgta/larp-nvidia/releases/tag/v0.3.0)

## Set up and play

1. Download the **Windows x64 ZIP** and extract it into a writable folder.
2. Open **Larp/larp-nvidia-launcher.exe**. In **Game executable**, browse to **game_scarlett_master.exe** in your game installation.
3. Leave **Automatic** selected to use the detected graphics profile. If you already have saves, check **Save directory**. It defaults to `%LOCALAPPDATA%\victory\data`.
4. Click **Play**. The launcher checks the runtime components and installs missing ones before starting the game. Allow time for the first launch to build the local cache.

**Set up / repair** checks the installation without starting a session. **Warm pipelines** runs the renderer’s preload mode. **View log** opens the latest launcher run log. The cache lives in `%LOCALAPPDATA%\larp-nvidia\storefront-cache`.

## Graphics profiles

| | NVIDIA RTX | Compatibility |
| --- | --- | --- |
| Render resolution | 2560 × 1440 | 1920 × 1080 |
| Display resolution | 3840 × 2160 | 1920 × 1080 |
| Reconstruction | DLSS Quality, preset K | Native |
| Hardware ray tracing | On | Off |
| Frame generation | Off by default, with 2× and 3× options | Off |
| Frame rate cap | 60 FPS by default | 60 FPS by default |

Automatic selects the RTX profile when it detects an NVIDIA RTX adapter and Compatibility otherwise. You can select either profile manually.

## Renderer

This release uses the MiniXS-derived renderer at revision `195d37e`. Its RTX profile was tested at the nighttime storefront, where reconstructing 1440p to 4K improved the appearance of window edges. The renderer includes guarded DXR meshlet decoding, checks on overlapping alias allocations, and a memory-pressure limit for background pipeline workers.

## Performance

This renderer reached **23.3–27.0 rendered FPS** across five warm-cache samples on an RTX 5070 with the RTX profile and frame generation off. The longest interval between presents was **56.2 ms** across 664 frames. At 27.0 FPS the process used 9.92 GiB of RAM (working set), 22.67 GiB of private commit, and 9,283 MB of dedicated video memory on that system. A steady 60 rendered FPS is still a development target. First-run compilation, driving hitches, and shimmer on fine window trim remain known issues. Some outdoor sprinkler droplets can flash white. Extended driving and crash rates still need verification.

## Source and credits

The Windows ZIP includes the launcher source. The separate renderer source ZIP corresponds to the bundled MiniXS executable. Earlier Windows downloads remain available. [Previous prereleases](https://github.com/yavuzgta1/larp-nvidia/releases)

larp-nvidia builds on VIctory, LARP and MiniXS. [VIctory](https://github.com/Marvisak/VIctory) · [LARP](https://github.com/gamingwithhomie/larp) · [MiniXS](https://github.com/Androtim/MiniXS)
