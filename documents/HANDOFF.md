# CarPal development handoff · 2026-12-19

Read CLAUDE.md, README.md and documents/Impl/Background_OBD.md. Inspect git status and recent commits before editing. The last verified push to master was a04f3c7. Pre-existing local Smartcar backend, project logs, design materials and other changes are separate. Preserve them and stage only relevant files. Keep secrets, private photos, personal routes and chat logs out of Git.

## Current priority
Validate one-time setup for automatic trips on a Canadian 2020 Lexus NX 300 with Veepeak OBDCheck BLE. The goal is pocket/locked-phone operation after registration, with optional iPhone travel detection continuing a single trip through Bluetooth outages. Never fabricate missing OBD data. Require matching VIN for telemetry. Do not re-register an existing vehicle.

The SwiftUI/SwiftData app remembers the verified peripheral, attempts Core Bluetooth restoration and reconnect, wakes the existing monitor on callbacks, and exports foreground/background OBD sweep counts. Inspect CoreBluetoothOBDClient.swift, AdapterClients.swift, TripMonitor.swift, PhoneTrip.swift and TripDiagnostics.swift. Last run passed 113 unit tests and 4 UI tests. Physical reconnection, overnight behavior and terminated-app relaunch remain unverified. AccessorySetupKit is not implemented. Verify actual BLE advertisements before choosing filters. Review exported trip diagnostics after physical testing. Distinguish phone-only detection from successful OBD monitoring.

## Product and workflow
Quick Scan was retired in 782154a. Keep the 3D garage, historical trip reports and Advanced Tools. Smartcar is on hold. Prefer a minimalist, visual UI, plain language, and separate coverage, confidence and findings. Use deterministic evidence and avoid unsupported diagnoses. Keep historical findings separate from live state.

After background reliability, the proposed roadmap covers vehicle-specific historical baselines and driving habits. Compare similar operating conditions, use per-sensor sampling cadence, exclude simulated data and passenger trips where appropriate. These are proposals, not implemented features.

Use the CarPal and CarPal-UI-QA schemes. Publish focused, tested iterations with README and simulated screenshots when relevant. Verify remote commit IDs. Follow the user's current instructions.
