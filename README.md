# larp-nvidia

larp-nvidia runs an Xbox Series title on Windows x64 using the game files you supply. This NVIDIA build descends from VIctory through LARP and MiniXS. Its current profile keeps hardware ray tracing and reconstructs a 4K image from a 1440p render. Development now focuses on steady 60 FPS at that visual quality.

[Download for Windows](https://github.com/yavuzgta1/larp-nvidia/releases/tag/v0.3.0-storefront.1) - [GTAHub mirror](https://git.gtahub.st/yavuzgta/larp-nvidia/releases/tag/v0.3.0-storefront.1)

## Quick start

1. Download the Windows x64 ZIP and extract it to a writable folder.
2. Open **Larp/Play.cmd** and select **game_scarlett_master.exe** from your game installation. The launcher remembers the path.
3. Allow the NVIDIA runtime installer to finish if prompted. The first session builds a local cache. Later sessions reuse it.

## Graphics and controls

| Setting | Windows profile |
| --- | --- |
| Render / display resolution | 2560 x 1440 / 3840 x 2160 |
| Reconstruction | DLSS Quality, preset K |
| Ray tracing | Hardware DXR |
| Frame generation | Off |
| Frame rate cap | 60 FPS |
| Driving camera | Automatic recentering enabled |

The profile was tested on Windows with a GeForce RTX 5070. It reads existing saves from `%LOCALAPPDATA%\victory\data`. To choose another save directory, run `Play.ps1 -DataDirectory <folder>` from the extracted Larp folder. The portable launcher uses its own cache under `%LOCALAPPDATA%\larp-nvidia\storefront-cache`.

## Performance and known issues

The player approved the nighttime storefront on this build. In five consecutive in-world samples spanning 664 frames, the RTX 5070 reported **23.3 to 27.0 FPS** with frame generation off. The longest interval between presents was **56.2 ms**. At 27.0 FPS, the process reported a 9.92 GiB working set and 22.67 GiB private commit. The adapter reported 9283 MB of dedicated memory in use.

First-run compilation and driving hitches remain. Fine window trim can still shimmer in motion. The sample used a warm cache. Sustained driving stability and a steady 60 rendered FPS still need verification.

## Build changes

This custom MiniXS build includes bounds checks for ray-traced meshlet geometry, tighter handling of overlapping graphics-memory allocations, and fewer background pipeline workers under Windows memory pressure. The corresponding source archive includes the 155 embedded shader files and the build feature list.

## Source and earlier builds

The release source ZIP corresponds to executable revision `195d37e`. The previous native 1440p DLAA profile remains available with NVIDIA 2x frame generation. [Previous Windows release](https://github.com/yavuzgta1/larp-nvidia/releases/tag/v0.2.0-minixs2x.2)

Upstream projects supply the Xbox compatibility layer, graphics translation and NVIDIA integration. [VIctory](https://github.com/Marvisak/VIctory) - [LARP](https://github.com/gamingwithhomie/larp) - [MiniXS](https://github.com/Androtim/MiniXS)
