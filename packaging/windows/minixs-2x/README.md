# MiniXS v2.1.1 Windows 2x profile

Extract the ZIP to a writable directory and open **Play-2x.cmd**. Select your existing **game_scarlett_master.exe** on first use. The launcher remembers that path. MiniXS uses its usual per-user cache and saves. To use another existing save-data root, run Play-2x.ps1 with -DataDirectory pointing to the folder containing the account directory. The first run downloads the NVIDIA runtime through the upstream get-dlss command if required.

This profile uses Androtim's original MiniXS v2.1.1 Windows executable. It renders at native 2560×1440 with DLAA preset K, hardware ray tracing, NVIDIA 2× frame generation and a 60 FPS cap.

The RTX 5070 storefront test reached the world and confirmed 2560×1440 render and output and one generated frame per rendered frame requested by NGX. The cap is a setting. Displayed FPS and sustained crash-free driving remain unverified. Window edges can still shimmer or appear soft. The player preferred DLAA. The recorded reflection differences prevented a controlled measurement of the change in edge clarity. The 33 ms maximum rendered-frame gap remains a development target.

The earlier Quality K release uses a 1712×960 internal resolution on this configuration. Its measured resource use during one player session was 8.55–9.86 GiB working set, 18.56–20.89 GiB private commit, 6.39–7.76 GiB dedicated GPU memory and 0.72–1.01 GiB shared GPU memory. Those values apply to the earlier Quality session.

[Previous Quality profile](https://github.com/yavuzgta1/larp-nvidia/releases/tag/v0.2.0-minixs2x.1) · [Original MiniXS binary](https://github.com/Androtim/MiniXS/releases/tag/v2.1.1) · [Corresponding source](https://github.com/Androtim/MiniXS/tree/429399a417afa48695d3f4d3e610ad3c75b7c94a)
