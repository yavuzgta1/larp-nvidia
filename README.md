# Prism

Prism is a Windows compatibility build derived from **LARP**, which grew out of **VIctory**. LARP and VIctory provide the foundation that loads the Xbox Series executable and translates its graphics commands and shaders for PC hardware. Prism builds on that work. It reads game files supplied by the player. [LARP source](https://github.com/gamingwithhomie/larp) · [VIctory source](https://github.com/Marvisak/VIctory)

## What Prism changes

- **Pipeline preparation.** Prism can use a recorded plan to prepare selected graphics and compute pipelines during startup. The plan pairs each game pipeline with a cached driver binary. We check whether it is ready when the game first draws with it. A fresh installation can also build its own cache during play.
- **Frame pacing.** We measure the longest gap between completed frames on repeatable routes and count gaps above 50, 100, 250 and 500 ms. Driving tests also track whether the CPU submitted the work for a late frame in time. This helps distinguish a compilation wait from a frame that took longer to render on the GPU.
- **Image quality.** Our reference is the Xbox Series X presentation at a 2560×1440 scene resolution with hardware ray tracing and frame generation off. We compare lighting, shadows, water and texture detail against an accepted capture when testing a pacing change. The Windows output resolution is measured separately.
- **Windows presentation.** The launcher uses a top-center pipeline progress bar based on LARP’s layout. The intended game caption is **Americas | Prism**, followed by live frame statistics.

## Current status

In local play, official LARP looked slightly better overall and Prism felt smoother. Those observations came from different sessions. A matched driving route is still needed to quantify the difference. Long stalls, occasional GPU device loss and lighting that changes as traffic passes remain open issues. Repeatable driving below a 50 ms maximum rendered-frame gap is the project target.

## Credits and license

Credit for the compatibility layer belongs to the LARP and VIctory contributors. Prism retains their GNU GPL license and upstream project notes. [License](LICENSE) · [Upstream README](README-upstream.md)
