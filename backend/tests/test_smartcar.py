from __future__ import annotations

import asyncio
import json
import threading
import time
from datetime import UTC, datetime
from pathlib import Path
from typing import Any
from urllib.parse import parse_qs, urlsplit

import httpx
import pytest

from carpal_backend.connected.probe import callback_app, save_validation
from carpal_backend.connected.signals import inspect_signals, timestamp
from carpal_backend.connected.smartcar import TOKEN, Config, Refused, Smartcar


def signal(code: str, body: dict[str, Any], at: float | None = None) -> dict[str, Any]:
    return {
        "type": "signal",
        "id": code,
        "attributes": {"code": code, "body": body, "status": {"value": "SUCCESS"}},
        "meta": {
            "oemUpdatedAt": datetime.fromtimestamp(
                time.time() if at is None else at, UTC
            ).isoformat()
        },
    }


class Simulator:
    def __init__(self) -> None:
        self.sc = Smartcar(
            Config("app", "client", "private", "https://site.test/connected/callback", "vehicle"),
            httpx.Client(transport=httpx.MockTransport(self.respond)),
        )
        self.sc.accept(self.sc.state, "owner", False)
        self.owner = "owner"
        self.external = self.sc.external
        self.mode = "simulated"
        self.status = "ACTIVE"
        self.permissions = ["read_security", "control_security"]
        self.response = "SUCCESS"
        self.sent = 0
        self.tokens = 0
        self.removed = False

    def respond(self, req: httpx.Request) -> httpx.Response:
        if str(req.url) == TOKEN:
            self.tokens += 1
            assert req.method == "POST"
            assert parse_qs(req.content.decode()) == {
                "grant_type": ["client_credentials"],
                "client_id": ["client"],
                "client_secret": ["private"],
            }
            return httpx.Response(200, json={"access_token": "access", "expires_in": 3600})
        assert req.headers["Authorization"] == "Bearer access"
        assert req.url.host == "vehicle.api.smartcar.com"
        model = {"make": "Lexus", "model": "NX 300", "year": 2020, "mode": self.mode}
        if req.url.path == "/v3/connections":
            assert req.url.params["filter[userId]"] == "owner"
            return httpx.Response(
                200,
                json={
                    "meta": {"totalCount": 1},
                    "data": [
                        {
                            "type": "connection",
                            "id": "connection",
                            "attributes": {
                                "vehicle": model,
                                "permissions": self.permissions,
                                "status": {"name": self.status},
                                "user": {"id": self.owner, "externalId": self.external},
                            },
                            "relationships": {"vehicle": {"data": {"id": "vehicle"}}},
                        }
                    ],
                },
            )
        if req.url.path == "/v3/connections/connection":
            assert req.method == "DELETE"
            self.removed = True
            return httpx.Response(204)
        assert req.headers["sc-user-id"] == "owner"
        if req.url.path == "/v3/vehicles/vehicle/signals":
            return httpx.Response(
                200,
                json={
                    "included": {"vehicle": {"id": "vehicle", "attributes": model}},
                    "data": [
                        signal(
                            "closure-islocked",
                            {"value": self.sent == 0},
                            time.time() - 30 if self.response == "OLD" else None,
                        )
                    ],
                },
            )
        assert (
            req.method == "POST" and req.url.path == "/v3/vehicles/vehicle/commands/security/unlock"
        )
        self.sent += 1
        if self.response == "TIMEOUT":
            raise httpx.ReadTimeout("private detail")
        return httpx.Response(
            202 if self.response == "PENDING" else 200,
            json={
                "data": {
                    "attributes": {
                        "vehicleId": "vehicle",
                        "userId": "owner",
                        "commandType": "security-unlock",
                        "status": {"value": "SUCCESS" if self.response == "OLD" else self.response},
                    }
                }
            },
        )


def test_connect_callback() -> None:
    sc = Smartcar(
        Config("app", "client", "private", "https://site.test/connected/callback"), httpx.Client()
    )
    url = urlsplit(sc.connect_url())
    assert url.hostname == "connect.smartcar.com"
    args = parse_qs(url.query)
    assert args["mode"] == ["simulated"] and args["response_type"] == ["none"]
    assert not any(v in url.query for v in ("private", "read_location", "control_security"))
    ready = threading.Event()

    async def run() -> None:
        transport = httpx.ASGITransport(app=callback_app(sc, ready))
        async with httpx.AsyncClient(transport=transport, base_url="https://site.test") as client:
            path = "/connected/callback"
            assert (
                await client.get(path, params={"state": "wrong", "user_id": "owner"})
            ).status_code == 400
            assert not ready.is_set()
            params = {"state": sc.state, "user_id": "owner"}
            assert (await client.get(path, params=params)).status_code == 200
            assert ready.is_set() and sc.user == "owner"
            assert (await client.get(path, params=params)).status_code == 400

    asyncio.run(run())


def test_export_omits_values(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.chdir(tmp_path)
    perms = frozenset({"read_security", "unknown-private-field"})
    rows = [signal("closure-islocked", {"value": True})]
    save_validation(inspect_signals(rows, perms), 1, perms)
    data = json.loads(Path(".smartcar/validation.json").read_text())
    assert data["permissions"] == ["read_security"]
    assert set(data["readings"]["closure-islocked"]) == {"unit", "status", "freshness"}


def test_config_blocks_live_and_http(monkeypatch: pytest.MonkeyPatch) -> None:
    for name in ("APPLICATION_ID", "CLIENT_ID", "CLIENT_SECRET"):
        monkeypatch.setenv("SMARTCAR_" + name, "test")
    monkeypatch.setenv("SMARTCAR_REDIRECT_URI", "http://example.org/connected/callback")
    with pytest.raises(Refused):
        Config.from_env()
    monkeypatch.setenv("SMARTCAR_REDIRECT_URI", "https://example.org/connected/callback")
    monkeypatch.setenv("SMARTCAR_MODE", "live")
    with pytest.raises(Refused):
        Config.from_env()


def test_connect_denied() -> None:
    sc = Smartcar(
        Config("app", "client", "private", "https://site.test/connected/callback"), httpx.Client()
    )
    with pytest.raises(Refused):
        sc.accept(sc.state, "owner", True)
    assert not sc.user and not sc.state


@pytest.mark.parametrize(
    ("key", "value"),
    [
        ("owner", "other"),
        ("external", "else"),
        ("mode", "live"),
        ("status", "DISABLED"),
        ("status", "DEGRADED"),
        ("permissions", ["read_security"]),
    ],
)
def test_denied(key: str, value: Any) -> None:
    sim = Simulator()
    setattr(sim, key, value)
    with pytest.raises(Refused):
        sim.sc.command("vehicle", "unlock", lambda _: True)
    assert sim.sent == 0


@pytest.mark.parametrize(
    ("reply", "expected"),
    [
        ("SUCCESS", "verified"),
        ("FAILED", "failed"),
        ("PENDING", "unknown"),
        ("TIMEOUT", "unknown"),
        ("OLD", "unknown"),
    ],
)
def test_command(reply: str, expected: str) -> None:
    sim = Simulator()
    sim.response = reply
    assert sim.sc.command("vehicle", "unlock", lambda _: True) == expected
    with pytest.raises(Refused):
        sim.sc.command("vehicle", "unlock", lambda _: True)
    assert sim.sent == sim.tokens == 1


def test_cancel_and_disconnect() -> None:
    sim = Simulator()
    with pytest.raises(Refused):
        sim.sc.command("vehicle", "unlock", lambda _: False)
    assert sim.sent == 0
    with pytest.raises(Refused):
        sim.sc.disconnect("foreign")
    sim.sc.disconnect("vehicle")
    assert sim.removed


def test_signal_inspection() -> None:
    readings = [
        signal("closure-islocked", {"value": False}, 10),
        signal(
            "closure-doors",
            {"rowCount": 2, "columnCount": 2, "values": [{"row": 0, "column": 1, "isOpen": False}]},
        ),
        signal("closure-fronttrunk", {"isOpen": False}),
        signal("closure-sunroof", {}),
        signal("closure-enginecover", {"isOpen": "false"}),
        signal("internalcombustionengine-range", {"value": 300, "unit": "km"}),
        signal(
            "wheel-tires",
            {
                "rowCount": 2,
                "columnCount": 2,
                "values": [{"row": 1, "column": 0, "tirePressure": 210}],
                "unit": "kPa",
            },
        ),
        signal("vehicleidentification-vin", {"value": "3SC12345678901234"}),
        signal("location-preciselocation", {"latitude": 44, "longitude": 11}),
    ]
    result = inspect_signals(
        readings, frozenset({"read_security", "read_tires", "read_vin", "read_location"})
    )
    assert result["closure-islocked"]["freshness"] == "stale"
    assert result["closure-doors"]["value"] == {"frontRight": False}
    assert result["closure-sunroof"]["freshness"] == "unavailable"
    assert result["closure-enginecover"]["value"] is None
    assert result["wheel-tires"]["value"] == {"rearLeft": 210}
    assert "3SC12345678901234" not in json.dumps(result)
    assert not any(
        k in result
        for k in (
            "closure-fronttrunk",
            "internalcombustionengine-range",
            "location-preciselocation",
        )
    )
    assert timestamp("invalid") is None


def test_missing_observation_never_fresh() -> None:
    row = signal("closure-islocked", {"value": True})
    row["meta"] = {"retrievedAt": datetime.now(UTC).isoformat()}
    permissions = frozenset({"read_security"})
    assert inspect_signals([row], permissions)["closure-islocked"]["freshness"] == "unknown"
    row["attributes"]["status"]["value"] = "ERROR"
    assert inspect_signals([row], permissions)["closure-islocked"]["value"] is None


def test_auth_failure_redacted() -> None:
    client = httpx.Client(
        transport=httpx.MockTransport(lambda _: httpx.Response(401, text="private"))
    )
    sc = Smartcar(
        Config("app", "client", "private", "https://site.test/connected/callback"), client
    )
    with pytest.raises(Refused, match="HTTP 401") as err:
        sc.authenticate()
    assert "private" not in str(err.value)


def test_compatibility_cannot_infer_sibling_models() -> None:
    from carpal_backend.connected.compatibility import evidence

    attr = {
        "make": "LEXUS",
        "model": "NX 300",
        "region": "CA",
        "powertrainType": "ICE",
        "years": {"start": 2018, "end": 2021},
        "capabilities": [{"type": "command", "capability": "closure-lock", "permission": ""}],
    }
    payload = {"data": [{"attributes": attr}], "meta": {"totalCount": 1}}
    assert len(evidence(payload, "Lexus", "NX 300", 2020, "CA", "ICE")["matches"]) == 1
    for model, year, region in [("NX", 2020, "CA"), ("NX 300", 2020, "US"), ("NX 300", 2022, "CA")]:
        assert not evidence(payload, "Lexus", model, year, region, "ICE")["matches"]
