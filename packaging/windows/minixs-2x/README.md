# MiniXS v2.1.1 Windows 2x profile

Extract the ZIP to a writable directory and open **Play-2x.cmd**. Select your existing **game_scarlett_master.exe** on first use. The launcher remembers that path. MiniXS uses its usual per-user cache and saves. To use another existing save-data root, run Play-2x.ps1 with -DataDirectory pointing to the folder containing the account directory. The first run downloads the NVIDIA runtime through the upstream get-dlss command if required.

The executable is the unmodified MiniXS v2.1.1 Windows release from Androtim. This larp-nvidia package adds a launch profile for 2560x1440 output, DLSS Quality preset K, hardware ray tracing, NVIDIA 2x frame generation and a 60 FPS cap. The game files, personal saves, generated caches and NVIDIA SDK are supplied separately. The upstream source archive for this executable accompanies the release. The private shader compiler experiments are separate.

On an RTX 5070, the tested session reached the world with 1712x960 DLSS input and 2560x1440 output. The runtime created the 2x FG feature. In the observed world segment the game reported about 25 rendered FPS. Displayed FPS was unverified. The player reported much cleaner shadows beneath a moving car, with slight residual instability, and slightly blurry or pixelated window edges. A sustained crash-free drive and a 33 ms maximum rendered-frame gap remain open.

[MiniXS binary release](https://github.com/Androtim/MiniXS/releases/tag/v2.1.1) · [Corresponding source](https://github.com/Androtim/MiniXS/tree/429399a417afa48695d3f4d3e610ad3c75b7c94a) · [larp-nvidia](https://github.com/yavuzgta1/larp-nvidia)

During 56 world-scene samples with at least 2,500 draws per frame, the process working set ranged from 8.55 to 9.86 GiB and private commit from 18.56 to 20.89 GiB. The runtime reported 6.39 to 7.76 GiB of dedicated GPU memory in use and 0.72 to 1.01 GiB of shared GPU memory. These figures describe one RTX 5070 session.
