# NX 300 visual vehicle prototype — UX specification

Status: UX proposal for the new NX 300 visual prototype milestone. Requires PM acceptance and Architect feasibility review before implementation. This is an iPhone experience, not a CarPlay screen.

## Product boundary

The first prototype supports only the registered 2020 Lexus NX 300 gasoline profile. It demonstrates a vehicle-centered way to explore CarPal's existing assessment and diagnostics. The vehicle image is an interaction map, not a claim that all vehicle systems are monitored. Every displayed measurement is paired with source, observation time, and support state.

The provided visual concept is the mood and hierarchy reference: a prominent car model, a categorical scan status, and a selected system detail. The prototype must not reproduce its invented “13.9 V” as if measured, call control-module voltage battery health, or use an 85% health score. Quick Assessment currently produces categorical results, not an overall percentage.

## Primary flow

1. **Vehicle home:** Show “2020 Lexus NX 300,” the latest saved Quick Assessment category and age, and a large vehicle visual. A restrained segmented indicator may summarize evidence categories only when the segments have explicit labels; otherwise use a simple categorical ring or status halo with no numeric percentage. One visible “Run Quick Scan” action remains separate from passive viewing.
2. **Explore the car:** Tap a labeled, accessible region (Engine, Emissions, Electrical, Tires). Selection highlights the region and opens a bottom detail sheet. The selected sheet has one title, its value/evidence, source and time, a one-sentence explanation, and an explicit fallback state.
3. **Return:** Dismiss the sheet to return to the same vehicle orientation and selection context. Provide a standard “View as list” alternative with identical content and order.
4. **Scan:** Quick Scan keeps the existing parked preflight and result policy. The visualization updates only after the assessment is saved; an in-progress or cancelled scan never appears as a completed result.

The local prototype renders `nx300-astra.glb` with GLTFKit2 and SceneKit. Show “NX 300 · Interactive 3D model” under the profile title. The existing flattened NX image remains a labeled fallback if model loading fails.

With the hood closed, a one-finger drag inside the scene rotates the NX 300 through 360° horizontally and vertically. Diagonal drags combine both axes. Drag outside the scene to scroll the page. Markers rotate with the vehicle. Reset view restores the initial angle and zoom. Opening the hood restores a fixed engine bay angle. Pinch to zoom in either mode. Prefer projected model-space anchors/proxy targets; if they drift or prove difficult to tap, keep large labeled controls below the model for Engine, Emissions, Electrical, and Tires. Keep the accessible system list as an equivalent route. Do not treat arbitrary screen coordinates as robust 3D part selection.

### Hotspot treatment and placement

The model supports navigation. Component locations are approximate.
Keep the four labeled system cards below the model as the dependable primary
controls. On-model markers are secondary shortcuts. In the default view, show
all four cyan 3D markers clearly, without overlap or occlusion. SceneKit
hit-testing on the rendered markers opens the matching detail; do not add
separate screen-space buttons that can drift away from the model. The labeled
cards provide the region key and alternate input. Markers indicate where to
explore and never indicate component health or scan status.

Use approximate visible regions on the near-facing side of the model: Engine
on the front hood/engine bay; Electrical near the front engine bay as a general
electrical-system callout (never label the model part as a measured battery);
Emissions at the rear lower body/exhaust area; Tires at a visible near-side
wheel. These anchors must be children of the vehicle pivot so they rotate with
the model. Since the model does not establish the exact location of
NX-specific parts, use the region name rather than a label such as “battery” or
“exhaust sensor.” Preserve the control cards as the accessible, reliably sized
alternative for VoiceOver, Dynamic Type, and taps that miss a 3D marker.

## Region-to-content contract

| Region | Default prototype content | Source and qualification |
| --- | --- | --- |
| Overall / scan halo | Saved result category, scanned age, next action, evidence coverage | Existing saved Quick Assessment. No score. Historical observation; never a safety verdict. |
| Engine | Existing DTCs and evidence; supported coolant/RPM/load/fuel-trim values only when discovered and read | Current CarPal tools/catalog. Each PID conditional on ECU support; if not collected or unsupported, say so. A reading alone is not a diagnosis. |
| Emissions | Readiness state and supported Mode 06 result | Existing CarPal tools. Show Ready / Not ready / Not reported with test time; not a promise of passing an inspection. |
| Electrical | “Control-module voltage” when actually returned; otherwise “No reading available” | Standard PID 0x42, conditional on ECU support. Never label as 12 V battery health or traction battery health. |
| Tires | “TPMS readings are not available in this CarPal profile” | No per-wheel TPMS reader in the current app. No sample PSI, target pressure presented as measured, healthy color, or alarm state. |

Brakes/ABS, transmission/AWD, hybrid battery, cabin/body, and ADAS regions are not interactive in this first prototype. Do not imply inspection coverage through unlabeled active hotspots. They may be considered in later milestones after a source and interpretation are verified.

## States and copy

- **No saved scan:** “No saved assessment yet” and a clear Quick Scan action.
- **Saved result:** Exact stored category and “Saved … ago”; preserve its recommendation and limitations.
- **Unavailable signal:** “Not available for this vehicle profile” or “No reading collected.” Never substitute zero, a guessed value, or green status.
- **Stale result:** Retain the original category, mark it as older, and show observation time. Reconnection does not refresh an old result.
- **Partial assessment:** Explain which evidence was missing; do not present omitted regions as checked/healthy.
- **Adapter disconnected:** Retain saved evidence and identify it as historical.
- **Loading/error:** Keep vehicle identity; show that data could not be loaded and offer retry where safe. Do not leave stale values without their age.

Use labels and icons in addition to color. Red/amber/green must not be the sole meaning channel. Do not animate a continuous diagnostic gauge; transitions are brief and respect Reduce Motion.

## Accessibility and interaction

- Every region has a minimum comfortable touch target and an accessibility label such as “Engine, 2 findings” or “Tires, TPMS readings unavailable.”
- Provide an equivalent ordered list for VoiceOver and users who prefer a non-spatial interface. Focus order: saved assessment, scan action, then clockwise vehicle regions, followed by the selected detail.
- Keep Dynamic Type-compatible labels outside the 3D scene. Detail text must scroll independently if required; the car itself may scale down.
- Selection must be possible without precise tapping on a small part; expose region chips/list controls as an alternate input.
- From the reset/default angle, Engine, Emissions, Electrical and Tires markers are all visible, non-overlapping and visually attached to their approximate regions; retain all four labeled controls below the model.
- Drag rotation keeps visible markers attached to their model anchors; tapping a marker opens the matching region detail, and the labeled control opens the same detail. Marker graphics never use diagnostic health colors or imply an NX-exact part location.
- Car selection never issues OBD commands. Only explicit Quick Scan starts diagnostic work under the existing stationary policy.

## UX acceptance criteria

1. On the supported 2020 NX 300 profile, the model is the visual focus and the current saved assessment is understandable without opening a detail.
2. Selecting each enabled region opens the matching detail and preserves vehicle orientation when dismissed.
3. Engine/emissions/electrical values retain their source, units, scan time, and support limitations. Unsupported or absent data never appears as a measured value.
4. Tire selection clearly reports unavailable TPMS. It never displays sample pressure as live or measured.
5. There is no 85% score or battery-health gauge. Status uses exact saved assessment categories and recommendations.
6. Home, region selection, and details work with VoiceOver and the list alternative. Text remains legible with Dynamic Type and Reduce Motion.
7. Passive exploration sends no adapter commands. Quick Scan uses the existing confirmation, stationary checks, cancellation, and save-once behavior.
8. Prototype evidence identifies simulator, mock, or actual-vehicle data. The mocked vehicle illustration never masquerades as an actual NX scan.

## Open dependencies

- Architect must recommend whether this iOS 17/Swift 6 prototype uses an optimized native 3D asset or a layered 2.5D fallback, and confirm asset provenance, hit-testing method, memory/performance budget, and simulator test approach.
- Existing standard PIDs still need physical Veepeak/NX 300 verification.
- Per-wheel TPMS remains a separate research/integration milestone.
- PM must confirm this scope and its sequencing after the already planned Health Scan milestone.
