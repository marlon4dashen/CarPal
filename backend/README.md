# CarPal Backend

The Python prototype is a development reference. The iPhone app uses bundled
Swift services for registration and diagnostics and runs independently of this
server.

FastAPI service for VIN enrichment, diagnostic-profile resolution, and
standard OBD response parsing.

## Local setup

```bash
cd backend
python3 -m venv .venv
.venv/bin/python -m pip install -e '.[dev]'
```

## Run

```bash
.venv/bin/uvicorn carpal_backend.main:app --host 0.0.0.0 --port 8000 --reload
```

Interactive API documentation is available at `http://127.0.0.1:8000/docs`.
The backend prints privacy-safe request and diagnostic summaries to this console,
including a request ID, endpoint, result counts, status, and duration. Raw ELM
responses and VIN values are deliberately excluded. The same request ID is
returned in the `X-Request-ID` response header.

## Verify

```bash
.venv/bin/ruff check .
.venv/bin/ruff format --check .
.venv/bin/mypy src tests
.venv/bin/pytest
```

Tests replace the external vPIC provider with deterministic fixtures. They do
not require internet access or send VINs outside the test process.

## DTC catalog

Plain-language DTC knowledge lives in
`src/carpal_backend/data/dtc_catalog.json`. The catalog is schema validated,
rejects duplicate or malformed codes, and provides fallback text for valid
codes without a curated description. Increment `catalog_version` whenever an
entry or fallback meaning changes; parsing responses include that version.

## Live-data manifests and Mode 06

`POST /v1/diagnostics/live-data/manifest` establishes a deterministic manifest
by intersecting the vehicle-reported PID list, the versioned
`data/live_data_catalog.json`, active profile restrictions, and the finite
decoder transforms supported by the app. The response gives the phone commands,
byte counts, safe transforms, units, precision, and polling guidance. The phone
then samples and graphs locally; live values are not sent to this endpoint.

`POST /v1/diagnostics/mode-06/parse` accepts raw Mode 06 evidence. Definitions
come from `data/mode06_catalog.json` and are profile-scoped. Records without a
matching definition remain `uninterpreted` and never receive guessed units,
scaled values, or pass/fail meaning.
