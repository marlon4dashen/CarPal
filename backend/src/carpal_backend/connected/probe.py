"""One interactive Smartcar simulator verification. Run from the backend directory."""

from __future__ import annotations

import json
import os
import subprocess
import sys
import threading
import time
import webbrowser
from pathlib import Path
from typing import Any

import httpx
import uvicorn
from dotenv import load_dotenv
from fastapi import FastAPI, Request
from fastapi.responses import PlainTextResponse

from .signals import inspect_signals
from .smartcar import READ, Config, Refused, Smartcar


def callback_app(sc: Smartcar, ready: threading.Event) -> FastAPI:
    app = FastAPI(openapi_url=None, docs_url=None, redoc_url=None)

    @app.get("/connected/callback")
    async def callback(request: Request) -> PlainTextResponse:
        query = request.query_params
        headers = {
            "Cache-Control": "no-store",
            "Referrer-Policy": "no-referrer",
            "Content-Security-Policy": "default-src 'none'; frame-ancestors 'none'",
        }
        try:
            sc.accept(query.get("state", ""), query.get("user_id", ""), "error" in query)
        except Refused:
            if not sc.state:
                ready.set()
            return PlainTextResponse("Connect failed or expired. Return to CarPal.", 400, headers)
        ready.set()
        return PlainTextResponse(
            "Return to CarPal to verify this simulator connection.", 200, headers
        )

    return app


def authorize(sc: Smartcar) -> None:
    ready = threading.Event()
    server = uvicorn.Server(
        uvicorn.Config(
            callback_app(sc, ready),
            host="127.0.0.1",
            port=8765,
            access_log=False,
            log_level="critical",
            proxy_headers=False,
        )
    )
    worker = threading.Thread(target=server.run, daemon=True)
    worker.start()
    try:
        for _ in range(100):
            if server.started:
                break
            if not worker.is_alive():
                raise Refused("Cannot bind callback port 8765")
            time.sleep(0.05)
        if not server.started:
            raise Refused("Callback startup timed out")
        print("Opening Smartcar Connect. Use the exact Dashboard simulator login.")
        if not webbrowser.open(sc.connect_url()):
            raise Refused("Run on a local development machine with a browser")
        if not ready.wait(600) or not sc.user:
            raise Refused("Connect failed or timed out")
    finally:
        server.should_exit = True
        worker.join(3)


def touch_id(action: str) -> bool:
    if sys.platform != "darwin" or not sys.stdin.isatty():
        return False
    if input(f"Type {action.upper()} SIMULATOR to confirm: ") != action.upper() + " SIMULATOR":
        return False
    code = """
import LocalAuthentication
import Foundation
let context = LAContext()
context.localizedFallbackTitle = ""
let policy = LAPolicy.deviceOwnerAuthenticationWithBiometrics
guard context.canEvaluatePolicy(policy, error:nil) else { exit(1) }
context.evaluatePolicy(policy, localizedReason:"Confirm CarPal simulator ACTION") { ok, _ in
    exit(ok ? 0 : 1)
}
dispatchMain()
"""
    try:
        return (
            subprocess.run(
                ["/usr/bin/swift", "-e", code.replace("ACTION", action)],
                check=False,
                timeout=45,
                env={"PATH": "/usr/bin:/bin", "HOME": str(Path.home())},
            ).returncode
            == 0
        )
    except (OSError, subprocess.TimeoutExpired):
        return False


def audit(action: str, state: str) -> None:
    directory = Path(".smartcar")
    directory.mkdir(mode=0o700, exist_ok=True)
    fd = os.open(
        directory / "command-audit.jsonl",
        os.O_WRONLY | os.O_APPEND | os.O_CREAT | os.O_NOFOLLOW,
        0o600,
    )
    with os.fdopen(fd, "a") as out:
        out.write(
            json.dumps(dict(at=time.time(), action=action, state=state, mode="simulated")) + "\n"
        )


def save_validation(
    values: dict[str, dict[str, Any]], count: int, permissions: frozenset[str]
) -> None:
    """Export only reviewed metadata. Never copy full signal bodies or account identifiers."""
    directory = Path(".smartcar")
    directory.mkdir(mode=0o700, exist_ok=True)
    report = {
        "source": "Smartcar V3 simulator",
        "checkedAt": int(time.time()),
        "totalResources": count,
        "permissions": sorted(permissions.intersection((*READ, "control_security"))),
        "readings": {
            k: {field: v[field] for field in ("status", "unit", "freshness")}
            for k, v in values.items()
        },
    }
    fd = os.open(
        directory / "validation.json", os.O_WRONLY | os.O_CREAT | os.O_TRUNC | os.O_NOFOLLOW, 0o600
    )
    with os.fdopen(fd, "w") as out:
        json.dump(report, out, indent=2)


def fixture() -> None:
    from datetime import UTC, datetime

    now = time.time()
    parts = [{"row": 0, "column": 1, "isOpen": True}]
    samples = [
        ("closure-islocked", {"value": False}, 1800),
        ("closure-doors", {"rowCount": 2, "columnCount": 2, "doors": parts}, 30),
        ("closure-reartrunk", {"isOpen": False}, 60),
        ("closure-sunroof", {}, 120),
        ("internalcombustionengine-range", {"unit": "km", "value": 324}, 60),
        ("internalcombustionengine-fuellevel", {"unit": "percent", "value": 61}, 60),
        (
            "wheel-tires",
            {
                "rowCount": 2,
                "columnCount": 2,
                "unit": "kPa",
                "values": [{"row": 0, "column": 0, "tirePressure": 216}],
            },
            80,
        ),
    ]
    rows = [
        {
            "type": "signal",
            "id": key,
            "attributes": {
                "code": key,
                "body": body,
                "status": {"value": "SUCCESS" if body else "UNAVAILABLE"},
            },
            "meta": {"oemUpdatedAt": datetime.fromtimestamp(now - age, UTC).isoformat()},
        }
        for key, body, age in samples
    ]
    print(
        json.dumps(
            {
                "source": "LOCAL FIXTURE ONLY",
                "readings": inspect_signals(rows, frozenset(READ), now, source="Local fixture"),
            },
            indent=2,
        )
    )


def interactive(sc: Smartcar) -> None:
    sc.authenticate()
    authorize(sc)
    choices = sc.connections()
    if not choices:
        raise Refused("No eligible simulator connections. Check simulator credentials and consent.")
    for i, link in enumerate(choices, 1):
        print(i, json.dumps([link.make, link.model, link.year, link.status]))
    choice = int(input("Select simulator number: "))
    if not 1 <= choice <= len(choices):
        raise Refused("No such selection")
    vehicle = choices[choice - 1].vehicle
    if choices[choice - 1].status != "ACTIVE":
        if input("Inactive simulator. Type DISCONNECT to remove it: ") == "DISCONNECT":
            sc.disconnect(vehicle)
        return
    while True:
        link, rows = sc.signals(vehicle)
        values = inspect_signals(rows, link.permissions)
        save_validation(values, len(rows), link.permissions)
        if not rows:
            print("Empty signals. Verify the exact simulator login and consent in Dashboard.")
        elif not values:
            print("No recognized permitted signals. Inspect the simulated vehicle in Dashboard.")
        print(
            json.dumps(
                dict(
                    mode="simulated",
                    permissions=sorted(link.permissions),
                    returned=len(rows),
                    supportedReadings=values,
                ),
                indent=2,
            )
        )
        commands = vehicle == sc.config.command_vehicle and "control_security" in link.permissions
        if not commands:
            print("Commands disabled. Verify simulator capability, Vehicle Access and plan first.")
        option = input(
            "refresh / disconnect / " + ("lock / unlock / " if commands else "") + "Enter to exit: "
        )
        if option == "refresh":
            time.sleep(2)
            continue
        if option == "disconnect" and input("Type DISCONNECT to confirm: ") == "DISCONNECT":
            sc.disconnect(vehicle)
            print("Disconnected.")
        if commands and option in ("lock", "unlock"):
            audit(option, "requested")
            try:
                result = sc.command(vehicle, option, touch_id)
            except Refused:
                audit(option, "blocked")
                raise
            audit(option, result)
            print("Simulator outcome:", result)
            if result == "unknown":
                print("Check Dashboard before considering any further action. No retry sent.")
        break


def main() -> int:
    try:
        if sys.argv[1:] == ["--fixture"]:
            fixture()
            return 0
        load_dotenv(".env", interpolate=False)
        config = Config.from_env()
        if sys.argv[1:] == ["--check"]:
            print("Simulator configuration present. No network requests sent.")
            return 0
        if len(sys.argv) != 1 or not sys.stdin.isatty():
            raise Refused("An interactive terminal is required")
        with httpx.Client(timeout=12, follow_redirects=False, trust_env=False) as client:
            interactive(Smartcar(config, client))
        return 0
    except Refused as exc:
        print(str(exc), file=sys.stderr)
    except (ValueError, KeyError, TypeError, AttributeError, EOFError, OSError):
        print(
            "Unexpected input, simulator schema or local configuration. No automatic retry.",
            file=sys.stderr,
        )
    return 1


if __name__ == "__main__":
    sys.exit(main())
