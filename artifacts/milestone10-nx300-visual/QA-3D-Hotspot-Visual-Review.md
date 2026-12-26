# Milestone 10 3D hotspot review — 2026-12-08

## Result

**Behavior passes; visual hotspot placement needs a small rework before UX acceptance.**

## Verified

- iPhone 17 Pro simulator, iOS 26.5: `/tmp/CarPalM10HotspotFinal.xcresult` reports 1 passed, 0 failed for `testOnModelHotspotsOpenMatchingSystemDetails`.
- The bundled GLB loaded without the static fallback. Engine, Electrical, Emissions, and Tires overlay buttons each opened their corresponding detail and matched the expected copy.
- The screenshot `ui-test-evidence/marker-pass/5BE1BBB6-B44E-4818-8477-9DD118F049EC.png` shows all four controls inside the 3D view, separated and large enough to tap. The view is a front three-quarter angle.
- The vehicle is clearly labeled as an illustrative compact SUV, separate from the 2020 Lexus NX 300 profile.
- Tires detail states TPMS is unavailable and that CarPal is not measuring pressure or condition. Passive region selection has no OBD call path in the inspected SwiftUI/SceneKit code.

## Rework finding

The blue icon buttons are displaced from the corresponding small cyan 3D anchor markers to avoid target overlap. No connector or leader visually ties them together. The separation is most apparent at the rear Emissions callout and the front Engine/Tire callouts. A user may not know which visible marker the larger icon belongs to, so this does not yet fully meet the requirement that the hotspots read as part-specific vehicle controls.

Connect each displaced button to its cyan anchor with a short leader line, or reposition/resize the model and anchors so the button can sit on the represented part without overlap. Preserve the accessible cards below the model.

## Limits

- The QA screenshot contains no physical NX 300 data; the assessment is a simulator fixture.
- The focused marker test validates taps and detail content, but does not simulate drag rotation or verify marker motion after a drag. Reset is present in the separate model journey; rotation tracking remains code-reviewed, not behavior-tested.
