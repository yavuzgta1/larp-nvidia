"""Check frame-generation state within a bounded capture interval."""

import argparse
from collections import Counter
from datetime import datetime
import json
from pathlib import Path
import re


AUDIT = re.compile(
    r"^(\S+)\s+INFO larp_gpu::frame: present: fg audit "
    r"token=(\d+) requested=(\d+) configured=(\d+) generated=(true|false) hresult=(-?\d+)\s*$"
)
COUNTED = re.compile(r"^(\S+)\s+TRACE larp_gpu::frame: present: counted token=(\d+)\b")


def timestamp(value):
    stamp = datetime.fromisoformat(value[:-1] + "+00:00" if value.endswith("Z") else value)
    if stamp.tzinfo is None:
        raise ValueError("an ISO timestamp with a timezone is required")
    return stamp


def audit_window(lines, begin, end):
    counted = Counter()
    accepted_title = Counter()
    requested = configured = attempted_generated = accepted_generated = non_plain = 0
    for line in lines:
        if match := AUDIT.match(line):
            stamp, token, asked, active, generated, result = match.groups()
            if not begin <= timestamp(stamp) < end:
                continue
            ok = int(result) == 0
            requested += int(asked) != 0
            configured += int(active) != 0
            non_plain += not ok
            if generated == "true":
                attempted_generated += 1
                accepted_generated += ok
            elif ok:
                accepted_title[int(token)] += 1
        elif (match := COUNTED.match(line)) and begin <= timestamp(match[1]) < end:
            counted[int(match[2])] += 1

    if requested or configured or attempted_generated:
        status = "not_off"
    elif not counted or counted != accepted_title or non_plain:
        status = "unverified"
    else:
        status = "off"
    return {
        "status": status,
        "counted_title_frames": sum(counted.values()),
        "plain_successful_title_presents": sum(accepted_title.values()),
        "counted_without_matching_success": sum((counted - accepted_title).values()),
        "success_without_matching_count": sum((accepted_title - counted).values()),
        "presents_with_generation_requested": requested,
        "presents_with_generation_configured": configured,
        "generated_present_attempts": attempted_generated,
        "generated_present_successes": accepted_generated,
        "non_plain_present_results": non_plain,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("runtime_log", type=Path)
    parser.add_argument("--start", required=True, type=timestamp)
    parser.add_argument("--end", required=True, type=timestamp)
    args = parser.parse_args()
    if args.start >= args.end:
        parser.error("--end must follow --start")
    with args.runtime_log.open(encoding="utf-8", errors="replace") as log:
        report = audit_window(log, args.start, args.end)
    print(json.dumps(report, indent=2))
    return {"off": 0, "not_off": 1, "unverified": 2}[report["status"]]


if __name__ == "__main__":
    raise SystemExit(main())
