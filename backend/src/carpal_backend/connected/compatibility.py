"""Public model-level evidence for the initial CA trial. Never grants command access."""

from __future__ import annotations

import gzip
import json
from typing import Any

import httpx

URL = "https://compatibility.api.smartcar.com/v3/compatible-vehicles"


def evidence(
    payload: dict[str, Any], make: str, model: str, year: int, region: str, powertrain: str
) -> dict[str, Any]:
    results = []
    for row in payload["data"]:
        a = row["attributes"]
        if (
            a["make"].casefold() == make.casefold()
            and a["model"].casefold() == model.casefold()
            and a["region"] == region
            and a["powertrainType"] == powertrain
            and a["years"]["start"] <= year <= a["years"]["end"]
        ):
            results.append(
                {
                    "years": a["years"],
                    "capabilities": [
                        {
                            "kind": cap["type"],
                            "code": cap["capability"],
                            "permission": cap.get("permission"),
                        }
                        for cap in a["capabilities"]
                        if cap["type"] in ("command", "signal")
                    ],
                }
            )
    return {
        "source": "Public model compatibility only",
        "rows": len(payload["data"]),
        "total": payload["meta"]["totalCount"],
        "target": [make, model, year, region, powertrain],
        "matches": results,
    }


def trial() -> None:
    response = httpx.get(URL, params={"filter[make]": "LEXUS", "filter[region]": "CA"}, timeout=15)
    response.raise_for_status()
    body = response.content
    if body.startswith(b"\x1f\x8b"):
        body = gzip.decompress(body)
    print(json.dumps(evidence(json.loads(body), "Lexus", "NX 300", 2020, "CA", "ICE"), indent=2))


if __name__ == "__main__":
    trial()
