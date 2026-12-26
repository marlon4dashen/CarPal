# Smartcar V3 simulator acceptance

## Boundary

The current build is a backend verification tool. It has no production command route or iOS credentials. The phone app remains local and the normal FastAPI server is unchanged. The probe runs a temporary FastAPI callback in the same Python package. Run it on a Mac with a browser. One operator owns one in-memory session. No API client can supply a vehicle ID to the listener. A public deployment needs authenticated CarPal accounts and persistent ownership checks before exposing any vehicle route.

## Prepare the simulator

1. In [Smartcar Dashboard](https://dashboard.smartcar.com/), create an application and record its Application ID. Issue V3 API credentials for that application. The Client ID and Client Secret are used for the [application token](https://smartcar.com/docs/getting-started/how-to/api-authentication). Keep them on the backend.
2. Register a dedicated HTTPS redirect ending in `/connected/callback`. Configure your HTTPS reverse proxy to forward only that GET path and its query to `http://127.0.0.1:8765/connected/callback`. Disable query logging, request capture and analytics. The local listener is started by the probe. Use an HTTPS endpoint under your control. Do not expose the rest of the development backend.
3. In [Vehicle Simulator](https://smartcar.com/docs/getting-started/dashboard/simulator), choose an available ICE simulator. Select the option to connect via Smartcar Connect simulation. Copy the simulator login for use in the browser. An automatic Dashboard connection without this flow does not carry the probe's one-time external ID. Incorrect credentials can produce an empty test vehicle.
4. Start with read access only. The probe requests vehicle info, VIN, security, fuel, odometer, speed and tires. This explicit scope overrides Dashboard defaults. Decline optional categories to test missing consent. No location or service records are requested. See [Connect](https://smartcar.com/docs/connect/redirect-to-connect) and [permissions](https://smartcar.com/docs/api-reference/permissions).
5. Check [pricing](https://smartcar.com/pricing) and the actual Dashboard entitlements. Free lists one connected vehicle, three simulated vehicles and limited signals. Build lists a shared command allowance and possible overages. Do not upgrade for this test.

## Local setup

From the repository root, use the existing backend virtual environment. For a fresh checkout use Python 3.12 or later.

```sh
cd backend
python3 -m venv .venv
.venv/bin/python -m pip install -e '.[dev]'
test -f .env || (umask 077 && cp .env.example .env)
chmod 600 .env
export PYTHONPATH=src
```

Edit backend/.env locally. Shell variables take precedence. Never paste secrets, callback URLs containing query parameters, or simulator credentials into chat or issue reports.

| Variable | Purpose |
|---|---|
| SMARTCAR_APPLICATION_ID | Connect application identifier |
| SMARTCAR_CLIENT_ID | V3 client credentials grant |
| SMARTCAR_CLIENT_SECRET | Secret paired with that Client ID |
| SMARTCAR_REDIRECT_URI | Exact registered HTTPS URL including callback path |
| SMARTCAR_MODE | Only simulated is accepted |
| SMARTCAR_SIMULATOR_COMMAND_VEHICLE | Optional single simulator vehicle ID, empty by default |

```sh
# Offline checks
.venv/bin/python -m carpal_backend.connected.probe --fixture
.venv/bin/python -m carpal_backend.connected.probe --check
.venv/bin/python -m pytest -o addopts='' -q
# Optional one-shot public lookup without credentials
.venv/bin/python -m carpal_backend.connected.compatibility
# Interactive official simulation
.venv/bin/python -m carpal_backend.connected.probe
```

The simulator session authenticates, opens the browser, waits up to ten minutes, and checks the returned user against the connection's user ID, opaque external ID and mode. Select the vehicle number in Terminal. API requests are capped at 20 per run. Data refresh is manual. The probe does not log raw responses, VIN or access tokens. Only normalized simulator readings are printed. The local fixture is synthetic and does not write acceptance evidence.

The operator can select **disconnect** and explicitly confirm to remove the selected simulator connection. Exiting clears the in-memory session but does not revoke Dashboard access. For another Connect run use Dashboard's simulated Connect option again. Remove any remaining test connections from Dashboard when finished.

## Phase 1 exit checks

- Verify a nonempty signal response and the granted permissions. Compare readings with Dashboard. Change a simulator value, refresh once and check the observation timestamp. OEM observation time governs freshness. Retrieval time alone leaves freshness unknown. The private file `backend/.smartcar/validation.json` stores the latest sanitized resource counts, recognized codes, units and status. Empty or unrecognized responses need investigation. A successful HTTP status alone does not pass this check.
- Verify denial, revoked permission, and disconnect. Unknown fields and units remain unavailable. The parser only assigns wheel or closure positions for a two-row, two-column layout. Odometer and speed unit expectations still require simulator confirmation.
- Optional command test only after verifying plan, capability and ownership in Dashboard. Set the single simulator ID and reconnect with `control_security` and `read_security`. The operator chooses lock or unlock, enters the exact confirmation text and approves Touch ID on macOS. Without Touch ID the operation is blocked. One submission at most per run. A positive result requires the matching execution identity and a newer, fresh lock observation. Pending, timeout and missing evidence leave the outcome unknown. Verify in Dashboard before taking further action. No automatic retries. Clear the optional ID after testing. Audit entries in `backend/.smartcar/command-audit.jsonl` contain action, time, mode and outcome. Remove private test files after review.
- Never use a real Lexus login with this probe. The [Canadian reference](https://smartcar.com/product/compatible-vehicles/ca) is indicative. The [public API](https://smartcar.com/docs/api-reference/compatible-vehicles) returned 16 Canadian Lexus rows and no exact 2020 NX 300 ICE match in this check. Real vehicle enrollment requires a later live-mode backend, a supported Canadian OEM account, VIN confirmation and explicit consent.

## Following milestones after acceptance

1. Reuse the backend client behind authenticated user routes. Bind a connection and VIN to an existing SwiftData garage UUID. Allow cloud-only registration without fabricating OBD eligibility. Persist each signal with its source, observation and receipt times. Select per signal and show cache age. Keep Smartcar out of OBD trip detection.
2. Add Connected Services to Settings, overview indicators and historical labels to the NX scene and individual wheel panel. Separate closure states from health warnings. Require device-bound biometric approval, server-side command authorization, durable idempotency and audit before enabling production controls.
3. Add an independently hosted webhook route. Verify [SC-Signature](https://smartcar.com/docs/integrations/webhooks/payload-verification) over raw bytes before answering a VERIFY challenge. Route by authorized user and vehicle, deduplicate by event ID and order by per-signal observation time. Handle revocation and avoid location history. Webhooks must never dispatch remote commands.
