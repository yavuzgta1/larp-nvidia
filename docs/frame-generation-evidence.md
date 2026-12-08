# Frame-generation evidence

The current launch message describes the initial setting. `dlssfg::switch` can change that setting during play. A backend can also keep drawing the title's frame when inputs are unavailable or creation fails. A generator-specific failure message can precede fallback to another generator. Parsing those messages as the displayed frame type can misclassify a movement interval.

Log each host DXGI Present result when explicitly requested. Record whether the presenter supplied the title's picture or a generated one, the requested and configured counts, and the current frame token. This identifies ordinary and generated submissions through window changes and fallback. A periodic configuration sample is the alternative. It is cheaper, but can miss a transition or a brief run of generated frames between samples.

For a future capture, set `LARP_FG_PRESENT_AUDIT=1`, `LARP_TRACE_RELEASE=1` and `LARP_LOG=info,larp_gpu::frame=trace`. Run the offline check on the movement timestamps:

```powershell
python scripts/audit_fg_present.py runtime.stderr.log --start 2026-12-06T10:00:01Z --end 2026-12-06T10:00:02Z
```

`requested` and `configured` are counts per title picture. Zero is off and one is 2×. `generated=false` identifies the title's picture, whether it came from the ordinary presenter or the frame generator's kept-frame path. `hresult=0` means plain DXGI success. For paced submissions, `token` is the current token at the call, while the picture may have originated at an earlier token.

The check requires matching multisets of counted title-frame tokens and plain successful title submissions. A missing row, duplicate on one side, clipped pair at the interval boundary, or non-plain result leaves off status unverified. A configured or requested backend and any generated attempts fail the strict off check. The evidence covers observed host submissions in the half-open interval. Display scan-out and any external generation need separate telemetry.

Five offline parser tests passed. The locked offline `larp-gpu` diagnostics test targets type-checked on Windows. Runtime evidence remains pending a dedicated capture with the audit enabled.
