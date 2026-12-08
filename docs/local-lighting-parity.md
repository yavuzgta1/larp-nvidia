# Matched lighting checks

The reported doorway change appeared with the same replacement shaders and with and without mirror preparation. The archived fixed garage view also shows a one-frame light change in the source plane at ordinary present cadence. The accepted indoor crop and the newer hallway crop place the door and wall at different screen coordinates. Their mean colors cannot establish a lighting regression on their own.

Compare captures at the same view and time after crossing the threshold. Align their sample timestamps to a shared checkpoint, then verify geometry with brightness-insensitive edges in static areas. Measure changes in a matte surface and a nearby stable light separately. Full-frame RGB distance is the simpler alternative. It is sensitive to the camera, changing objects, brightness and overlay placement at once.

The GPU-to-CPU exposure path remains a distinct candidate. The title can read a persistently mapped buffer before a pending copy completes. Consult the existing readback age checks alongside the paired visual capture before changing that path. The title's pre-exposure setting alone says little about the exposure texture values or the indirect-lighting input. [Direct3D 12 readback](https://learn.microsoft.com/en-us/windows/win32/direct3d12/readback-data-using-heaps) · [DLSS exposure inputs](https://github.com/NVIDIA-RTX/Streamline/blob/main/docs/ProgrammingGuideDLSS.md)

The existing readback summary averages several classes of textures across a report. It cannot identify the texture or frame present at a doorway change. Trace successful CPU read Maps with their layout and the relay's completed-copy and oldest pending-copy frames. This can show whether exposure-compatible targets are uninitialized or have a delayed update at the transition. The summary is the lower-overhead alternative when coarse totals are sufficient. Keep the original mapped address and collect metadata without inspecting its GPU-written contents.

## Image comparison

Record each checkpoint independently. Use matching camera, doorway, save and time of day. Capture several images before input, just inside the threshold and after a fixed warm wait. Use the first image of each clipped capture as the time origin or supply the checkpoint's UTC microsecond timestamp with the two origin arguments. Run the existing render trace checks separately to verify native 2560×1440 scene, resolve and swap chain, hardware DXR and frame generation off.

Use the existing capture CSV format with an image filename and its UTC microseconds. The images can be relative to their CSV or absolute paths. This example uses the fixed garage view as a fixture. Choose equivalent static landmarks and diffuse or emissive patches for each doorway viewpoint.

`garage-regions.json`

```json
[
  {"name":"tube-edge","role":"anchor","box":[0.338,0.096,0.130,0.090]},
  {"name":"post-edge","role":"anchor","box":[0.575,0.200,0.153,0.265]},
  {"name":"post","role":"matte","box":[0.640,0.260,0.044,0.151]},
  {"name":"car","role":"matte","box":[0.711,0.655,0.154,0.070]},
  {"name":"tube","role":"light","box":[0.368,0.126,0.082,0.015]}
]
```

```powershell
.\scripts\Compare-LightingCapture.ps1 -ReferenceFrames .\control\frames.csv `
    -CandidateFrames .\candidate\frames.csv -Regions .\garage-regions.json `
    -Checkpoint 'garage-standstill' -Samples 6 -MaxPairDeltaMs 100
```

Each box is normalized `[x, y, width, height]` in the captured client image. Select textured anchor edges away from moving actors or glare. Likewise keep one matte patch and an unclipped light if both are available. The output reports signed candidate-minus-reference log-ratios of linearized SDR screenshot luminance. It also reports clipped pixel fractions. An unchanged clipped highlight alone cannot establish stable exposure. The patch tolerance is a diagnostic comparison threshold and makes no claim about physical exposure or an HDR monitor's tone mapping.

The script exits 0 when all requested samples align and pass the patch tolerance, 1 on an aligned lighting difference, and 2 for missing timed pairs or unmatched geometry. Fixture checks matched all six sampled frames from the independent archived 09:46 and 10:11 garage captures with a worst patch difference of 0.2425 EV. The garage-to-kitchen negative rejected all six views. A synthetic same-view case flagged a 0.406 EV wall darkening with a stable lamp. Moving an anchor or dropping timed frames produced distinct rejection reasons.

## Source plane

Use the existing F8 luminance recorder to see whether a fluctuation already occurs before final composition. Select the corresponding queue frame using the recorder and accepted-present anchors. The helper measures that frame relative to both contiguous neighbours in the recorder's 32×9 grid. Pass stable cells as optional references. The output is in normalized source code levels scaled by 255.

```powershell
python .\scripts\measure_source_plane_pulse.py .\capture\luma.csv 1636 `
    --stable-cell 44 --stable-cell 45 --stable-cell 46
```

In the 10:11 archive, source-plane frame 1636 contains a positive pulse at column 13, row 5 that is more than 71 code levels above both neighbours. The three tube cells vary by less than one code level. The recorded present gap is 46.66 ms. The archived DLSS CSV has no pre/post sample pairs. This finding locates the pulse before final composition. Its position relative to DLSS and the cause of the separate doorway transition remain unknown.

## Readback and temporal state

For a future matched capture, use these settings on a build containing the readback trace. The GPU operations and title-visible addresses stay the same. The trace records successful texture read Maps. Resource, format and dimensions help identify exposure-compatible surfaces. A small floating-point texture can serve another purpose.

```powershell
$env:LARP_TRACE_EXPOSURE_READBACK = '1'
$env:LARP_TRACE_RELEASE = '1'
$env:LARP_LOG = 'info,larp_gpu::copyback::buffers=debug,larp_gpu::dlss=debug,larp_gpu::frame=trace'
```

After the capture, choose an inclusive title-frame range using the transition marker and frame trace. Supply one range per checkpoint.

```powershell
python .\scripts\summarize_exposure_window.py .\runtime.stderr.log 1635 1637
```

The last relayed copy frame records when that copy was submitted. The host has observed its fence completion by the time this metadata is visible. The oldest pending copy frame names a recorded copy whose completion the host has yet to report. It can include work still awaiting submission. The diagnostic reports an old pending copy at two or more title frames of age, matching the existing diagnostic convention. This age is a possible exposure-input delay. It cannot identify the value actually consumed between Map and Unmap.

The diagnostics feature also reports changed DLSS dispatch inputs, including the exposure resource, title pre-exposure scalar and reset flag. Those change records have limited coverage. The summary shows record counts for each stream. Zero observations leave that stream unmeasured. The 10:11 source-plane pulse window (1635 through 1637) had zero such dispatch-change records and was recorded before the new readback trace. Keep the frame limits and the capture before and after each crossing, including a settled sample at the matching view.

The source-plane recorder is in the capture branch with `LARP_RECORD_LUMA=1` and F8. The separate `0bcef0a` tap adds `LARP_RECORD_NGX_LUMA=1` for eligible paired DLSS samples. Check the CSV coverage before comparing stages. The garage tap's regions cover the car and sky. They do not match an arbitrary doorway. A late exposure-compatible read Map at the measured transition would warrant tracing that resource through its producer and reader. A repeatable source-plane shift with timely, identified readbacks directs investigation to the lighting passes or the temporal-resolve input and output.
