"""Conservative V3 signal inspection. No location, VIN or raw payload in reports."""

from __future__ import annotations

import contextlib
import math
import re
import time
from datetime import datetime
from typing import Any, TypeGuard

ACCESS = {
    **{
        "closure-" + k: "read_security"
        for k in ("doors", "windows", "islocked", "reartrunk", "enginecover", "sunroof")
    },
    **{
        "internalcombustionengine-" + k: "read_fuel"
        for k in ("range", "amountremaining", "fuellevel")
    },
    "wheel-tires": "read_tires",
    "vehicleidentification-vin": "read_vin",
    "odometer-traveleddistance": "read_odometer",
    "motion-currentspeed": "read_speedometer",
}
UNITS = {
    "internalcombustionengine-range": "km",
    "internalcombustionengine-amountremaining": "liters",
    "internalcombustionengine-fuellevel": "percent",
    "odometer-traveleddistance": "km",
    "motion-currentspeed": "km/h",
}
TTL = {"wheel-tires": 1800, "odometer-traveleddistance": 86400, "motion-currentspeed": 30}
POSITIONS = ("frontLeft", "frontRight", "rearLeft", "rearRight")


def timestamp(value: Any) -> float | None:
    if not isinstance(value, str):
        return None
    try:
        dt = datetime.fromisoformat(value)
        return dt.timestamp() if dt.tzinfo else None
    except (ValueError, OverflowError, OSError):
        return None


def number(v: Any) -> TypeGuard[int | float]:
    return type(v) in (int, float) and 0 <= v < 1e10 and math.isfinite(v)


def decode(code: str, body: dict[str, Any]) -> tuple[Any, str | None]:
    value = body.get("value")
    if code == "vehicleidentification-vin":
        if isinstance(value, str) and re.fullmatch("[A-HJ-NPR-Z0-9]{17}", value):
            return "present", None
    elif code in UNITS:
        if (
            body.get("unit") == UNITS[code]
            and number(value)
            and (UNITS[code] != "percent" or value <= 100)
        ):
            return value, UNITS[code]
    elif code in ("closure-doors", "closure-windows", "wheel-tires"):
        tires = code == "wheel-tires"
        if body.get("rowCount") != 2 or body.get("columnCount") != 2:
            return None, None
        if tires and body.get("unit") != "kPa":
            return None, None
        parts = {}
        for item in body["values"]:
            r, c = item["row"], item["column"]
            if type(r) is not int or type(c) is not int or r not in (0, 1) or c not in (0, 1):
                return None, None
            key = POSITIONS[2 * r + c]
            if key in parts:
                return None, None
            v = item.get("tirePressure" if tires else "isOpen")
            if number(v) if tires else isinstance(v, bool):
                parts[key] = v
        return parts or None, "kPa" if tires else None
    elif code.startswith("closure-"):
        flag = body.get("value" if code == "closure-islocked" else "isOpen")
        if isinstance(flag, bool):
            return flag, None
    return None, None


def inspect_signals(
    rows: list[dict[str, Any]],
    permissions: frozenset[str],
    now: float | None = None,
    *,
    source: str = "Smartcar simulator",
) -> dict[str, dict[str, Any]]:
    now = time.time() if now is None else now
    out = {}
    for row in rows:
        if not isinstance(row, dict) or row.get("type") != "signal":
            continue
        a = row.get("attributes")
        if not isinstance(a, dict):
            continue
        code = a.get("code")
        if not isinstance(code, str) or ACCESS.get(code) not in permissions:
            continue
        meta = row.get("meta") or {}
        if not isinstance(meta, dict) or not isinstance(a.get("status"), dict):
            continue
        observed = timestamp(meta.get("oemUpdatedAt"))
        retrieved = timestamp(meta.get("retrievedAt"))
        status = (a.get("status") or {}).get("value")
        body = a.get("body")
        value = unit = None
        if status == "SUCCESS" and isinstance(body, dict):
            with contextlib.suppress(TypeError, KeyError, AttributeError):
                value, unit = decode(code, body)
        freshness = "unavailable"
        if value is not None:
            ttl = TTL.get(code, 120 if code.startswith("closure-") else 3600)
            freshness = (
                "unknown"
                if observed is None or observed > now
                else "stale"
                if now - observed > ttl
                else "fresh"
            )
        out[code] = dict(
            source=source,
            value=value,
            unit=unit,
            observed=observed,
            retrieved=retrieved,
            received=now,
            freshness=freshness,
            status=status if status in ("SUCCESS", "ERROR", "UNAVAILABLE") else "UNKNOWN",
        )
    return out
