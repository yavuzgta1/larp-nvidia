PRISM PC | Local Windows FULL package | Resource-only Aftermath

1. Extract Larp to a writable folder.
2. Run configure.cmd and select the external game folder containing your
   game_scarlett_master.exe.
3. Run series-x.cmd. The launcher creates data, cache and logs under Larp.
   The game installation stays in its existing folder.

The executable and 155 shader files match the manual Series X resource-capture
run. The launch defaults request 2560x1440 scene and DLSS resolve, scale 1.0,
30 FPS, hardware DXR, frame generation off and resource-only Aftermath. The
capture used legacy 3840x2160 DXGI presentation. Series S is available through
series-s.cmd. Only the Series X configuration is pinned to the capture.

Cold cache and prepared capture

A clean extraction starts with ordinary on-demand pipeline creation and writes
its own cache. Missing driver blobs skip archive restore. The first run can
load or hitch differently from the prepared capture. Normal repeat play reuses
the portable folder's cache. Cache availability depends on the route, driver
and adapter.

The exact 5,534-entry lookup plan is included as bin/profiles/prepared.plan.
To reproduce the prepared loading settings with a compatible cache from the
same build, driver and adapter, run:

  series-x.cmd -PreparedCache "D:\path\to\existing-cache"

This mode requires the pipeline catalog and native blobs. It uses the capture's
seven-minute minimum hold and one-hour preparation budget. A plan entry alone
does not establish cache readiness. Prefer a separate copy of the cache if
another runtime is using it.

The package includes no title files, saves, capture dumps or warmed caches.
The package launcher does not replay input or enforce the capture harness's
42 GiB private-memory limit. A PlanOnly check resolves the configuration
without starting the game:

  series-x.cmd -PlanOnly

Check SHA256SUMS.txt for the exact file inventory and vendor notices in
licenses. The Aftermath SDK and approved shader hashes are in manifest.json.

Startup display

The Windows launcher shows a separate Prism progress bar so it can update before the game produces frames. With a compatible prepared cache it counts distinct pipeline recipes from the preparation log. During stages without a known total it shows a moving bar. The bar closes when the renderer reports that its loading phases have finished. The game window displays Prism and retains the runtime frame statistics.
