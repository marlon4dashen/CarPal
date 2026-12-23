"""Replay simulated observations. Run with python3 example.py [reopen-zone]."""
import json
import sys
from datetime import datetime
from zoneinfo import ZoneInfo


def observe(at, zone):
    return dict(zone=zone, offsetSeconds=int(at.astimezone(ZoneInfo(zone)).utcoffset().total_seconds()))


for case, destination, expected in [
    ("E10a", "America/Chicago", [-14400, -18000]),
    ("E10b", "America/Toronto", [-14400, -18000]),
    ("E10c", None, None),
]:
    times = [datetime.fromisoformat(f"2025-11-02T0{hour}:30:00+00:00") for hour in (5, 6)]
    payload = {}
    if destination:
        payload["clock"] = [observe(t, z) for t, z in zip(times, ["America/Toronto", destination])]
    saved = json.dumps(payload)
    print(case, "reopened at", times[-1].astimezone(ZoneInfo(sys.argv[1] if len(sys.argv)>1 else "Asia/Tokyo")))
    clock = json.loads(saved).get("clock")
    assert (clock and [item["offsetSeconds"] for item in clock]) == expected
    print(clock)
