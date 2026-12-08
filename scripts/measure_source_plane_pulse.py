"""Measure a single-frame change before the final compositor."""

import argparse
import csv
import json
import math
from pathlib import Path


COLUMNS = 32
BLOCKS = COLUMNS * 9


def measure(path: Path, frame: int, stable_cells: list[int]) -> dict:
    """Use the two contiguous neighbours of one recorded queue frame."""
    expected = {frame - 1, frame, frame + 1}
    by_frame = {}
    with path.open(encoding="utf-8-sig", newline="") as capture:
        for row in csv.DictReader(capture):
            number = int(row["queue_frame"])
            if number in expected:
                if number in by_frame:
                    raise ValueError(f"More than one source-plane sample for frame {number}.")
                by_frame[number] = row
    if by_frame.keys() != expected:
        raise ValueError("The source-plane capture lacks the requested contiguous triplet.")

    neighbours = [by_frame[number] for number in sorted(expected)]
    layout = tuple(int(neighbours[0][field]) for field in ("format", "width", "height"))
    if any(tuple(int(row[field]) for field in ("format", "width", "height")) != layout
           for row in neighbours):
        raise ValueError("The source-plane layout changed across the triplet.")
    samples = [[float(row[f"b{i}"]) for i in range(BLOCKS)] for row in neighbours]
    if not all(math.isfinite(value) for row in samples for value in row):
        raise ValueError("The source-plane triplet contains a non-finite luma sample.")

    def delta(cell: int) -> tuple[float, float]:
        before, center, after = (row[cell] for row in samples)
        return (center - before) * 255, (center - after) * 255

    def pulse_strength(cell: int) -> float:
        preceding, following = delta(cell)
        return min(abs(preceding), abs(following)) if preceding * following > 0 else 0.0

    def report(cell: int) -> dict:
        preceding, following = delta(cell)
        return {"column": cell % COLUMNS, "row": cell // COLUMNS,
                "delta_from_previous_code_levels": round(preceding, 3),
                "delta_from_next_code_levels": round(following, 3)}

    strongest = max(range(BLOCKS), key=pulse_strength)
    return {"queue_frame": frame, "source_layout": list(layout),
            "largest_reversible_change": report(strongest) if pulse_strength(strongest) > 0 else None,
            "stable_cells": [report(cell) for cell in stable_cells]}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("luma_csv", type=Path)
    parser.add_argument("queue_frame", type=int)
    parser.add_argument("--stable-cell", type=int, action="append", default=[])
    args = parser.parse_args()
    if any(cell < 0 or cell >= BLOCKS for cell in args.stable_cell):
        parser.error(f"Stable cells must be in 0 through {BLOCKS - 1}.")
    try:
        print(json.dumps(measure(args.luma_csv, args.queue_frame, args.stable_cell), indent=2))
    except (OSError, ValueError, KeyError) as exc:
        parser.error(str(exc))
