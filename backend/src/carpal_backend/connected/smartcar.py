"""Smartcar V3, restricted to a single interactive simulator verification session."""

from __future__ import annotations

import os
import re
import secrets
import time
from collections.abc import Callable
from dataclasses import dataclass, field
from typing import Any
from urllib.parse import urlencode, urlsplit

import httpx

TOKEN = "https://iam.smartcar.com/oauth2/token"
VEHICLE = "https://vehicle.api.smartcar.com/v3"
CONNECT = "https://connect.smartcar.com/oauth/authorize"
READ = (
    "read_vehicle_info",
    "read_vin",
    "read_security",
    "read_fuel",
    "read_odometer",
    "read_speedometer",
    "read_tires",
)
ID = re.compile(r"[A-Za-z0-9_-]{1,128}")


class Refused(Exception):
    """Safe to show without URL, VIN, tokens or OEM payload."""


def identifier(value: object) -> str:
    if not isinstance(value, str) or not ID.fullmatch(value):
        raise Refused("Invalid resource identifier")
    return value


@dataclass(frozen=True)
class Config:
    application: str
    client: str = field(repr=False)
    secret: str = field(repr=False)
    redirect: str
    # Only enable after checking simulator command support and plan in Dashboard.
    command_vehicle: str = ""

    @classmethod
    def from_env(cls) -> Config:
        keys = ("APPLICATION_ID", "CLIENT_ID", "CLIENT_SECRET", "REDIRECT_URI")
        values = [os.environ.get("SMARTCAR_" + key, "").strip() for key in keys]
        missing = ["SMARTCAR_" + key for key, val in zip(keys, values, strict=True) if not val]
        if missing:
            raise Refused("Missing " + ", ".join(missing))
        url = urlsplit(values[3])
        if (
            url.scheme != "https"
            or not url.hostname
            or url.username
            or url.password
            or url.query
            or url.fragment
            or url.path != "/connected/callback"
        ):
            raise Refused("Register an HTTPS redirect ending in /connected/callback")
        if os.getenv("SMARTCAR_MODE", "simulated") != "simulated":
            raise Refused("This verification tool only accepts simulated mode")
        allowed = os.getenv("SMARTCAR_SIMULATOR_COMMAND_VEHICLE", "")
        return cls(
            values[0],
            values[1],
            values[2],
            values[3],
            command_vehicle=identifier(allowed) if allowed else "",
        )


@dataclass(frozen=True, repr=False)
class Connection:
    connection: str
    vehicle: str
    user: str
    make: str
    model: str
    year: int
    permissions: frozenset[str]
    status: str


class Smartcar:
    def __init__(self, config: Config, client: httpx.Client):
        self.config = config
        self.client = client
        self.token = ""
        self.until = 0.0
        self.external = secrets.token_hex(24)
        self.state = secrets.token_urlsafe(32)
        self.deadline = time.monotonic() + 600
        self.user = ""
        self.requests = 0
        self.command_attempted = False

    def connect_url(self, *, no_redirect: bool = False) -> str:
        scopes = list(READ)
        if self.config.command_vehicle:
            scopes.append("control_security")
        return (
            CONNECT
            + "?"
            + urlencode(
                dict(
                    application_id=self.config.application,
                    **({} if no_redirect else {"redirect_uri": self.config.redirect}),
                    response_type="none",
                    mode="simulated",
                    country="CA",
                    state=self.state,
                    external_id=self.external,
                    scope=" ".join(scopes),
                )
            )
        )

    def accept(self, state: str, user: str, error: bool) -> None:
        if (
            not self.state
            or time.monotonic() >= self.deadline
            or not secrets.compare_digest(self.state.encode(), state.encode())
        ):
            raise Refused("Invalid or expired Connect request")
        self.state = ""
        if error:
            raise Refused("Connect declined or failed")
        self.user = identifier(user)

    def _send(self, method: str, url: str, **kwargs: Any) -> httpx.Response:
        if self.requests >= 20:
            raise Refused("Session request ceiling reached")
        self.requests += 1
        try:
            response = self.client.request(method, url, follow_redirects=False, **kwargs)
        except httpx.HTTPError:
            raise Refused("Smartcar network error") from None
        if not response.is_success:
            if response.status_code == 401:
                self.token = ""
            raise Refused(f"Smartcar returned HTTP {response.status_code}")
        return response

    def authenticate(self) -> None:
        if self.token and time.monotonic() < self.until:
            return
        issued = time.monotonic()
        data = self._send(
            "POST",
            TOKEN,
            data=dict(
                grant_type="client_credentials",
                client_id=self.config.client,
                client_secret=self.config.secret,
            ),
        ).json()
        token = data["access_token"]
        if not isinstance(token, str) or not token:
            raise Refused("No application token")
        self.until = issued + max(0, min(3600, int(data["expires_in"])) - 60)
        self.token = token

    def _api(self, method: str, path: str, scoped: bool = False, **kwargs: Any) -> httpx.Response:
        self.authenticate()
        headers = {"Authorization": "Bearer " + self.token}
        if scoped:
            headers["sc-user-id"] = identifier(self.user)
        return self._send(method, VEHICLE + path, headers=headers, **kwargs)

    def connections(self) -> list[Connection]:
        user = identifier(self.user)
        result = {}
        count = 0
        for page in range(1, 5):
            payload = self._api(
                "GET",
                "/connections",
                params={"filter[userId]": user, "page[number]": page, "page[size]": 10},
            ).json()
            for item in payload["data"]:
                count += 1
                a = item["attributes"]
                owner = a["user"]
                model = a["vehicle"]
                if (
                    item["type"] != "connection"
                    or owner["id"] != user
                    or owner.get("externalId") not in (None, self.external)
                    or model["mode"] != "simulated"
                ):
                    continue
                vid = identifier(item["relationships"]["vehicle"]["data"]["id"])
                result[vid] = Connection(
                    identifier(item["id"]),
                    vid,
                    user,
                    model["make"],
                    model["model"],
                    int(model["year"]),
                    frozenset(a["permissions"]),
                    a["status"]["name"],
                )
            if count >= payload["meta"]["totalCount"] or not payload["data"]:
                break
        return list(result.values())

    def discover_without_redirect(self) -> list[Connection]:
        """Find only this session's opaque external ID after hosted completion."""
        payload = self._api("GET", "/connections", params={
            "filter[user.externalId]": self.external,
            "filter[vehicle.mode]": "simulated",
            "page[size]": 10,
        }).json()
        matches = []
        for item in payload["data"]:
            owner = item["attributes"]["user"]
            if owner.get("externalId") == self.external:
                self.user = identifier(owner["id"])
                matches = self.connections()
                break
        return matches

    def owned(self, vehicle: str, active: bool = True) -> Connection:
        for link in self.connections():
            if link.vehicle == vehicle:
                if active and link.status != "ACTIVE":
                    raise Refused("Connection needs reauthorization")
                return link
        raise Refused("No matching simulator connection for this session")

    def signals(self, vehicle: str) -> tuple[Connection, list[dict[str, Any]]]:
        link = self.owned(vehicle)
        payload = self._api("GET", f"/vehicles/{link.vehicle}/signals", True).json()
        v = payload["included"]["vehicle"]
        if v["id"] != link.vehicle or v["attributes"]["mode"] != "simulated":
            raise Refused("Unexpected vehicle or mode")
        return link, payload["data"]

    def disconnect(self, vehicle: str) -> None:
        link = self.owned(vehicle, active=False)
        self._api("DELETE", "/connections/" + link.connection)

    def command(self, vehicle: str, action: str, confirm: Callable[[str], bool]) -> str:
        """At most one command attempt per interactive test. Never invoked by a route."""
        from .signals import inspect_signals

        if (
            action not in ("lock", "unlock")
            or not vehicle
            or vehicle != self.config.command_vehicle
        ):
            raise Refused("No confirmed simulator command capability")
        if self.command_attempted:
            raise Refused("Command already submitted. Check the simulator manually.")
        link, rows = self.signals(vehicle)
        before = inspect_signals(rows, link.permissions).get("closure-islocked", {})
        if (
            "control_security" not in link.permissions
            or before.get("freshness") != "fresh"
            or before["value"] == (action == "lock")
        ):
            raise Refused("Permission, fresh lock evidence or change required")
        if not confirm(action):
            raise Refused("Confirmation cancelled")
        latest = self.owned(vehicle)
        if latest != link:
            raise Refused("Connection changed")
        self.command_attempted = True
        submitted = time.time()
        try:
            result = self._api("POST", f"/vehicles/{link.vehicle}/commands/security/{action}", True)
            data = result.json()["data"]["attributes"]
            if (
                data["userId"] != link.user
                or data["vehicleId"] != vehicle
                or data["commandType"] != "security-" + action
            ):
                return "unknown"
            status = data["status"]["value"]
            if status == "FAILED":
                return "failed"
            if result.status_code != 200 or status != "SUCCESS":
                return "unknown"
            verified, signals = self.signals(vehicle)
            after = inspect_signals(signals, verified.permissions).get("closure-islocked", {})
            if (
                after.get("freshness") == "fresh"
                and after["observed"] > submitted
                and after["value"] == (action == "lock")
            ):
                return "verified"
        except (Refused, ValueError, TypeError, KeyError, AttributeError):
            pass
        return "unknown"
