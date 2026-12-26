# M12 Garage implementation v1

Approved by Architecture for local implementation against [M12 Garage v1](../DD/M12_Garage.md), blob `a43ed232429e6a23e4032c846eb56db68ceadfd8`. Reconciled with [M12 QA v1](M12_QA.md). No new dependencies or integrations.

## Data and safety

1. In ContentView derive the latest saved ScanResult for the current vehicle ID from historyStore. Drive the home status and system details from the same result. AssessmentPreview alone cannot identify an affected system. A debug preview cannot generate warnings. Keep history, storage and QuickAssessmentEngine policy intact.
2. Derive a pure presentation grouped by NX300VehicleRegion. For assessed Quick Scans, map attention or urgent findings by an explicit allowlist. The v1.0.0 engine writes DTC titles as `code · states`. Match exact leading code tokens such as P0171, P0172, P0300 and P0302 for Engine and P0420 for Emissions. Keep code states and group multiple findings per region. Only add other mappings backed by explicit system evidence. Unknown findings remain in scan details/history. Never localize a global status, missing data or an unassessed scan to a part.
3. Show detail, whyItMatters, saved action, source and time on selection. Use saved signal evidence IDs for any measurements. A voltage reading cannot establish battery health. Keep unsupported tire pressure and fuel economy unavailable. Do not suggest a specific repair from code presence alone.

## Presentation and routing

- Replace Garage's stacked workspace with a single inline Astra scene for the existing supported profile. Reuse SceneKit loading, orbit, pinch, hood, reset and static fallback. Retain system access via a compact accessible alternative even when rendering fails. Preserve vehicle edit, history, settings and connection recovery.
- Pass `warningRegions: Set<NX300VehicleRegion>` to the viewer. Anchor legible, dimensional warning signs under the rotating vehicle root. Hit-test a named region with a generous target. Distinguish warnings by shape and tone. Synchronize markers on scene load and saved-result changes without rebuilding the scene for each drag. Hide external markers in hood mode. Do not draw an NX for unsupported vehicles.
- Keep Quick Scan disabled unless ready and eligible. Wrench beside Settings opens guided Advanced Tools. Explain the purpose of each existing tool and provide a connection path when unavailable. Dismiss the sheet before invoking existing callbacks. ContentView.openDiagnosticTool requires an empty navigation path and handles profile configuration. Opening the menu or inspecting markers never runs a scan.
