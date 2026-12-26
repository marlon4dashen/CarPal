# Milestone 10 3D hotspot QA — 2026-12-08

## Result

**Rejected pending hotspot hit-test rework.** The bundled GLB loads without
falling back, and the four visual markers are present. Tapping the visible
Engine marker does not open its detail.

## Evidence

- Test: `NX300Vehicle3DJourneyTests.testOnModelHotspotsOpenMatchingSystemDetails()`
- Device: iPhone 17 Pro Simulator, iOS 26.5
- Result bundle: `/tmp/CarPalM10FinalSpotQA.xcresult`
- The scene loaded and the Explore Vehicle route appeared. XCTest synthesized
  a tap at app-normalized point `(0.363, 0.570)`, corresponding to about
  `(146, 498)` points in the 402×874 screen, centered on the visible Engine
  marker in the screenshot.
- The page remained on Explore Vehicle; the Engine detail navigation bar did
  not appear within five seconds. The test failed at
  `CarPalUITests/NX300Vehicle3DJourneyTests.swift:31`.
- Current loaded-model screenshot:
  `03-3d-model-loaded.png`. It shows all four markers and labeled system cards.
  The default angle is nearly side-on rather than the front three-quarter
  angle in the concept; document this as a visual limitation.
- The builder's focused UI journey passed the accessible Tires card route and
  confirmed TPMS remains unavailable. This does not prove the on-model
  hotspots work.

## Required rework

Fix model marker hit-testing or coordinate alignment so tapping each visible
marker opens its matching detail. Rerun this focused marker journey and verify
Engine, Electrical, Emissions, and Tires individually. Keep the larger labeled
system cards/list as the accessible route. Do not accept until on-model taps
are verified.
