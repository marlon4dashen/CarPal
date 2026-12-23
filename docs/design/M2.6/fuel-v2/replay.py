"""Offline design checks. Optional paths to parked CarPal scan JSONs in observation order."""
import json
import sys
from math import isclose
from pathlib import Path


def candidate(payload):
    raw = bytes.fromhex(payload)
    if len(raw) != 4:
        raise ValueError("Expected four bytes")
    return tuple(int.from_bytes(word, "big") * 0.02 for word in (raw[:2], raw[2:]))


def inspect_scan(path):
    scan = json.loads(Path(path).read_text())
    if scan.get("simulated") is not False or scan.get("state") != "complete":
        return "Incomplete or simulated scan excluded"
    matches = [r for r in scan["checks"] if r["command"] == "019D"]
    if len(matches) != 1 or matches[0]["outcome"] != "received":
        return "No usable 019D response"
    payloads = matches[0]["payloads"]
    if len(payloads) != 1:
        return "Ambiguous response"
    try:
        engine, vehicle = candidate(payloads[0])
    except ValueError:
        return "Malformed response"
    return (f"{payloads[0]} → candidate engine {engine:.2f}, vehicle {vehicle:.2f} g/s "
            "(scale, responder and reserved codes unverified)")


def synthetic_grams(samples):
    grams = seconds = 0
    for (t0, segment0, a), (t1, segment1, b) in zip(samples, samples[1:]):
        if segment0 == segment1 and 0 < t1 - t0 <= 10 and None not in (a, b):
            grams += (t1 - t0) * (a + b) / 2
            seconds += t1 - t0
    return grams, seconds


if __name__ == "__main__":
    assert candidate("000D000D") == (0.26, 0.26)
    assert candidate("000D001A") == (0.26, 0.52)
    # One selected signal only. Units are seconds, recording segment and grams/second.
    trace = [(s, 1, 0.26) for s in range(0, 3601, 5)]
    grams, seconds = synthetic_grams(trace)
    assert isclose(grams, 936) and seconds == 3600
    assert synthetic_grams([(0, 1, 0), (5, 1, 1), (10, 1, None), (15, 1, 1),
                            (16, 2, 1), (30, 2, 1), (35, 2, 1)]) == (7.5, 10)
    print(f"Synthetic hour at 0.26 g/s = {grams:.0f} g, {grams/730:.2f} L at 730 g/L. Gap test passed.")
    for index, path in enumerate(sys.argv[1:], 1):
        print(f"Scan {index}", inspect_scan(path))
