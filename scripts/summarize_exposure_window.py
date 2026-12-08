"""Report readback and upscaler metadata from an already marked title-frame window."""

import argparse
import json
import re
from pathlib import Path


READBACK = "readback: mapped texture copy state "
UPSCALER = "upscaler: a dispatch asks other than the one before it "
FIELD = re.compile(r"(\w+)=(\S+)")


def readback_event(fields: dict[str, str]) -> dict:
    frame = int(fields["frame"])
    completed = int(fields["completed_frame_plus_one"])
    oldest = int(fields["oldest_recorded_frame_plus_one"])
    pending = int(fields["pending"])
    if min(frame, completed, oldest, pending) < 0 or bool(oldest) != bool(pending):
        raise ValueError("Inconsistent readback copy metadata.")
    return {
        "frame": frame,
        "resource": int(fields["resource"]),
        "format": int(fields["format"]),
        "extent": [int(fields["width"]), int(fields["height"])],
        "last_relayed_copy_frame": completed - 1 if completed else None,
        "oldest_pending_copy_frame": oldest - 1 if oldest else None,
        "pending_copies": pending,
        "pending_two_or_more_frames": oldest > 0 and frame >= oldest + 1,
    }


def upscaler_event(fields: dict[str, str]) -> dict:
    return {
        "frame": int(fields["frame"]),
        "exposure_resource": int(fields["exposure"], 16),
        "title_pre_exposure": fields["pre_exposure"],
        "title_frame_ms": fields["frame_ms"],
        "reset": fields["reset"],
    }


def measure(path: Path, first: int, last: int) -> dict:
    if first < 0 or last < first:
        raise ValueError("Expected a nonnegative inclusive frame range.")
    maps, changes = [], []
    with path.open(encoding="utf-8-sig", errors="replace") as capture:
        for number, line in enumerate(capture, 1):
            try:
                if READBACK in line:
                    marker, parse, samples = READBACK, readback_event, maps
                elif UPSCALER in line:
                    marker, parse, samples = UPSCALER, upscaler_event, changes
                else:
                    continue
                fields = dict(FIELD.findall(line.partition(marker)[2]))
                if first <= int(fields["frame"]) <= last:
                    samples.append(parse(fields))
            except (KeyError, ValueError) as exc:
                raise ValueError(f"Line {number}: {exc}") from exc
    return {
        "title_frame_range": [first, last],
        "successful_read_map_observations": len(maps),
        "read_maps_before_any_relayed_copy": sum(row["last_relayed_copy_frame"] is None for row in maps),
        "read_maps_with_copy_pending_two_or_more_frames": sum(row["pending_two_or_more_frames"] for row in maps),
        "read_maps": maps,
        "upscaler_dispatch_change_observations": len(changes),
        "upscaler_dispatch_changes": changes,
    }


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("runtime_log", type=Path)
    parser.add_argument("first_frame", type=int)
    parser.add_argument("last_frame", type=int)
    args = parser.parse_args()
    try:
        print(json.dumps(measure(args.runtime_log, args.first_frame, args.last_frame), indent=2))
    except (OSError, ValueError) as exc:
        parser.error(str(exc))
