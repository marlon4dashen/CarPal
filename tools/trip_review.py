"""Read one local CarPal diagnostic export without printing arbitrary JSON or paths."""
import json
import sys
from pathlib import Path


def count(record, key):
    value = record.get(key)
    types = (int, float) if key == "longestOBDGapSeconds" else (int,)
    if value is not None and (type(value) not in types or not 0 <= value <= 100_000_000):
        raise ValueError
    return value


def display(value):
    return "unknown" if value is None else str(value)


def review(report):
    if not isinstance(report, dict) or type(report.get("simulated")) is not bool:
        raise ValueError
    capture = report.get("capture", {})
    if not isinstance(capture, dict):
        raise ValueError
    duration = count(report, "durationSeconds")
    if duration is None:
        raise ValueError
    lines = ["Simulation" if report["simulated"] else "Vehicle or phone recording",
             f"Trip duration (s)  {duration}"]

    def show(label, source, *keys):
        lines.append(label + "  " + " / ".join(display(count(source, k)) for k in keys))

    show("Speed coverage (s), OBD / phone", report, "obdSpeedSeconds", "gpsSpeedSeconds")
    show("OBD sweeps, background / foreground", capture, "backgroundOBDSweeps", "foregroundOBDSweeps")
    show("First / last OBD sweep (s)", capture, "firstOBDSecond", "lastOBDSecond")
    show("Intervals over 25 s / recorded adapter pauses", capture, "obdGapCount", "adapterGaps")
    show("Widest interval (s), length / start / end", capture,
         "longestOBDGapSeconds", "gapStartSecond", "gapEndSecond")
    last = count(capture, "lastOBDSecond")
    if last is not None and duration >= last:
        lines.append(f"Time from last sweep to trip end (s)  {duration - last}")
    show("Location updates, total / background", capture, "fixes", "backgroundFixes")
    show("Route points / first offset (s) / last offset (s)", report,
         "routePoints", "firstRouteOffset", "lastRouteOffset")
    show("Stale / inaccurate / filtered fixes / location errors", capture,
         "stale", "inaccurate", "filtered", "failures")
    if report.get("routeStatus") == "disabled":
        lines.append("Route recording was off at the last check.")
    elif report.get("routeStatus") == "permissionNeeded":
        lines.append("Location access was unavailable at the last check.")
    if not count(capture, "backgroundOBDSweeps"):
        lines.append("This export provides no positive evidence of background OBD sampling.")
    if count(capture, "obdGapCount"):
        lines.append("OBD sampling had gaps. Timing alone cannot identify the cause.")
    return "\n".join(lines)


def main(args):
    if len(args) != 1:
        print("Usage: python3 tools/trip_review.py EXPORT.json", file=sys.stderr)
        return 2
    try:
        with Path(args[0]).open("rb") as stream:
            raw = stream.read(1_000_001)
        if len(raw) > 1_000_000:
            raise ValueError
        print(review(json.loads(raw)))
    except (OSError, ValueError, RecursionError):
        print("Cannot read this trip diagnostics export.", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
