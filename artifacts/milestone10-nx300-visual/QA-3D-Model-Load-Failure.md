# Milestone 10 3D model QA — 2026-12-08

## Result

**Rejected pending rework.** The focused iPhone 17 Pro simulator UI journey
failed before the 3D vehicle screen became visible. The app crashed while
GLTFKit2 was asynchronously loading the bundled model.

## Evidence

- Focused UI assertion failed at `CarPalUITests/NX300Vehicle3DJourneyTests.swift:14`:
  the `Explore Vehicle` navigation bar did not appear within 10 seconds.
- The `Explore vehicle systems` button was found and tapped by XCTest. The
  captured accessibility tree shows it at `{15.5, 846.8, 371, 47.3}` in the
  402×874-point window. No scroll was needed before the tap.
- The crash report records `EXC_BREAKPOINT` / `SIGTRAP` on
  `com.metalbyexample.gltfkit2.asset-loader` at 12:15:20.808 local time. The
  stack enters `_swift_task_checkIsolatedSwift` from the callback in
  `InteractiveVehicle3DView.Coordinator.attach(to:)`, then GLTFKit2's
  `GLTFAssetReader`.
- The pre-open screenshot is saved as
  `qa-01-garage-before-model-load.png`. It is **not** a successful model
  screenshot; the app did not reach a stable 3D view.
- The full pre-crash accessibility hierarchy is in
  `qa-debug-hierarchy-before-crash.txt`; the simulator crash report is
  `qa-model-load-crash.ips`.
- Existing `QuickAssessmentJourneyTests` passed on the same simulator in 104.9
  seconds. The focused 3D journey failed in 23.8 seconds.

## Required rework

Fix the GLTFKit2 completion-handler actor/thread handoff so all coordinator,
SceneKit and SwiftUI state access runs on the correct executor. Then rerun the
focused journey and capture a screenshot showing the loaded, rotatable model,
plus the unavailable-tire detail state. Do not accept until the model is shown
to load rather than falling back or crashing.
