# CarPal MVP Tech Stack

## iOS App

* Swift 6 and SwiftUI for the app on iOS 17 and later.
* CoreBluetooth for Veepeak BLE discovery and ELM traffic.
* Swift structured concurrency and actors for adapter serialization and scan
  lifecycles.
* Codable and bundled, versioned JSON for vehicle profiles, DTC knowledge,
  live PID manifests, and Mode 06 definitions.
* Swift Charts for bounded live graphs.
* SwiftData for the confirmed vehicle and final assessment history.
* Swift Testing and XCTest for unit, integration, and UI verification.
* URLSession for the optional, explicitly confirmed NHTSA vPIC lookup.

## System Boundary

```mermaid
flowchart LR
    ECU[Vehicle ECUs] --> BLE[Veepeak BLE]
    BLE --> CAPS[Local OBD Capabilities]
    CAPS --> TOOLS[Diagnostic Tools]
    CAPS --> SCANS[Quick and Health Scans]
    CAPS --> ID[Local Vehicle Identification]
    VPIC[Optional direct vPIC lookup] --> ID
    REG[Bundled Catalogs and Profile Registry] --> CAPS
    REG --> ID
    REG --> SCANS
    ID --> STORE[SwiftData Profile and Summaries]
    SCANS --> STORE
```

The app resolves scan eligibility and parses diagnostic evidence on-device.
The shared scheduler controls ELM timing. Bundled profiles and rules control
applicability, diagnostic thresholds, findings, and status policy. The Python
prototype under `backend/` is retained for development comparison.

## Data and Assessment

Quick Scan assembles a typed diagnostic snapshot. Health Scan processes
ordered observations and rolling windows in bounded app memory. Persist
source-attributed vehicle identity and final summaries only. Record profile,
catalog, and policy versions for traceability.

Deterministic rules produce findings, status, confidence, limitations, and
next actions. Rule metadata records applicability and evidence authority.
ECU evidence and interpretable ECU limits take precedence over generic
heuristics. On-device templates turn validated findings into plain language.

Optional VIN lookup sends VIN and the user-confirmed model year directly to
[NHTSA vPIC](https://vpic.nhtsa.dot.gov/api/Home/Index) over HTTPS, after user
confirmation. App logs and diagnostic history exclude raw lookup payloads.

## Verification

* Register from OBD and the bundled catalog offline on a fresh simulator install.
* Exercise all five tools from shared OBD capabilities and bundled data.
* Verify known and unknown Mode 06 results, exact and ambiguous profile
  matches, versioned catalog loading, and clean cancellation.
* Use a fixture to test provider success, partial results, and failure.
* Repeat hardware tests on the Veepeak OBDCheck BLE and 2020 Lexus NX 300,
  collecting evidence on supported signals, timing, and session stability.
