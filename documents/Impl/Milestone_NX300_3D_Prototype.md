# Implementation and verification plan: NX 300 visual vehicle prototype

Status: implemented local prototype; simulator demo ready. Rotation and direct
taps for all four 3D markers remain to be verified before milestone completion.
This is not an App Store release. Product baseline:
[Milestone 10 design brief](../DD/Milestone10_NX300_Visual_Vehicle_Prototype.md).
Research input: [NX 300 data map](../DD/NX300_Visual_Data_Research.md).
The app's deployment target is iOS 17; Swift 6.

## Product and vehicle boundary

The first pilot is exactly one confirmed **2020 Lexus NX 300 gasoline / 8AR-FTS**
profile and the supported Veepeak OBDCheck BLE. NX 300h, other years, trims,
models, and makes are out of scope. Profile mismatch must fall back to the
existing garage experience; never show NX 300-specific hotspots against a
generic vehicle or unconfirmed profile.

Build an iPhone-first visual exploration experience. It can reuse the existing
saved Quick Assessment, DTC/readiness/freeze-frame/Mode 06 evidence, and catalog
of supported standard OBD PIDs. Do not add TPMS, battery-health, brake-wear,
ABS, transmission/AWD, or ADAS readings in this milestone. TPMS stays a later
research/integration milestone.

## Model-rendering decision and asset record

The repository's `LexusNX2020.imageset` is a 1536x1024 flattened PNG with a
paint mask. It is not a mesh. The approved prototype asset is Innerscene's
**Generic compact SUV** GLB (4.6 MB, original unbranded geometry, 4.493 x 2.174
x 1.730 m, released CC0). It is a generic illustrative vehicle, not verified
Lexus NX geometry. Keep the exact registered 2020 Lexus NX 300 identity for
diagnostic/data eligibility, but label the viewer “Illustrative compact SUV”
and do not present the model as an exact NX replica.

Asset provenance/license record: [Innerscene asset page](https://www.innerscene.com/tools/library/3d-parts/generic-compact-suv-9f157ee5),
source filename `generic-compact-suv.glb`, bundled at
`CarPal/Resources/VehicleModels/generic-compact-suv.glb`. The page states this
is an original Innerscene model under CC0 public domain, free to modify and
redistribute commercially without attribution. SHA-256 of the downloaded GLB:
`fd08e2f12559e0c49b65a79e8c9fb3d3811b2109475c219af48a9be466612d3b`. Keep a
local copy of license/source metadata alongside the bundled model. No runtime
network request is permitted.

Use **GLTFKit2 + SceneKit** for this iOS 17 prototype to load the bundled GLB
directly without a converter. GLTFKit2 is an MIT-licensed SPM package whose
manifest declares iOS 12.1 minimum. Run its synchronous `GLTFAsset(url:)` file
parse inside `Task.detached` so parsing does not block the UI. Do not use its
completion-handler loader from the `@MainActor` SceneKit coordinator: GLTFKit2
invokes that callback on a private worker queue, which can conflict with Swift
actor isolation. Transfer the parsed asset in an explicitly sendable wrapper;
create the `SCNScene`, mutate nodes, and attach the scene to `SCNView` on the
main actor. Bundle the source GLB and include the package's MIT
copyright/license notice in third-party notices. See [GLTFKit2 README](https://github.com/warrenm/GLTFKit2)
and [Package.swift](https://github.com/warrenm/GLTFKit2/blob/master/Package.swift).

This is a practical prototype route, with a dependency risk: GLTFKit2 explicitly
describes itself as active development and non-conforming to the glTF 2.0 spec.
Its README documents supported features/extensions and warns that some features
do not survive bridging to SceneKit. Validate this particular asset's geometry,
base-color texture, metallic/roughness materials, orientation and scale on the
actual iOS renderer. The source is local-only; no runtime download or remote
asset references are allowed. If package conformance or visuals fail, use an
offline GLB-to-USDZ conversion and RealityKit only after the converted file has
been verified; Apple lists USDZ as its recommended distributable USD format.
See [Apple USD guidance](https://developer.apple.com/documentation/usd/creating-usd-files-for-apple-devices).

The prototype source may be a single mesh; do not depend on named wheel/engine
nodes. Prefer SCNView/SceneKit hit-testing against the rendered scene and/or
transparent proxy nodes attached under the same transform as the model. Any
overlay hotspot must be anchored in model space and projected through the
current camera/model transform. A selected part opens the same evidence detail
as the accessible region list. If dependable projection and rotation
synchronization is not achieved, keep rotation and place large part controls
below the model; do not ship misaligned visual hotspots. No region color
communicates vehicle health.

Initial part taxonomy: **Overview**, **Engine**, **Emissions**, and **Electrical**.
Use hotspots only as navigation, never as health colors on body parts. Provide
an accessible labeled list alternative. There is no need to model the full
vehicle systems or expose unsupported regions as tappable diagnostics.

## Data contract

All values are observations from the local CarPal reader or persisted assessment.
Every reading carries its unit, source/category, read time, and support state.
The UI represents not reported, unsupported, disconnected, stale, and read
error distinctly. Missing values are never zero and never green.

| Surface | Data source | Prototype behavior |
| --- | --- | --- |
| Overview | Latest immutable saved Quick Assessment for this registered vehicle | Exact categorical status, observation age, next action, OBD coverage caveat. No overall percentage. |
| Engine | Existing DTC/freeze-frame/Mode 06 plus discovered live PIDs: RPM, coolant, fuel trims, load, throttle, speed | Prefer saved evidence; optional read only when PID is discovered and sampled successfully. Show a timestamp and context. No isolated red/green threshold judgement. |
| Emissions | Readiness state and supported Mode 06 results | Use Ready / Not ready / Not reported and scan time; never promise a statutory test pass. |
| Electrical | Mode 01 PID `0x42`, when discovered and returned | Name “Control-module voltage”; do not call it battery health, capacity or traction-battery status. |
| Tires, brakes, ABS, transmission/AWD, ADAS, body | No verified CarPal source in this setup | Do not display readings or condition states. These belong to future integration work. |

The catalog is a list of potential decoders, not proof of ECU support. Maintain
mock fixtures separately from physical values. A clearly marked demo mode may
show fictional numbers; ordinary app mode must never substitute mock values
for unavailable vehicle readings.

## Proposed app structure

1. Add a dedicated NX 300 visual exploration destination reachable from Vehicle
   Home; avoid replacing the existing diagnostic tools or Quick Scan flow.
2. Build a single-screen vehicle viewer with modest user-driven rotation,
   zoom reset, and selectable named regions. Selecting a region opens an
   accessible detail sheet/card with system title, saved/live qualifier, value
   or unavailable state, units, timestamp, source, and limitations.
3. Use existing saved result projection and diagnostic service; do not create
   a parallel OBD client or bypass the shared command scheduler. Prefer saved
   evidence by default. If live reads are added to the prototype, require an
   explicit user action while parked, use discovered PIDs only, serialize
   reads, and stop polling when the view is dismissed/backgrounded.
4. Respect CarPal's existing adapter readiness and vehicle identity. On any
   profile mismatch or unknown identity, hide NX-specific readings and explain
   that the selected vehicle profile is not confirmed.
5. Keep interactions usable without 3D: accessible controls labelled by
   component, VoiceOver names and values, large hit targets, reduced-motion
   behavior, and a non-rotating fallback for low-power/unsupported rendering.

## Visual and interaction states

- First launch/no scan: vehicle visualization plus a clear “No saved assessment”
  and Quick Scan entry; no empty green ring.
- Saved assessment: exact categorical status, time, next step, and assessment
  scope. Any circular mark encodes defined categories, not numeric health.
- Connected/live read: label the value “Live OBD reading” with the sample time;
  read only when the user asks, and do not imply continuous vehicle monitoring.
- Unsupported PID: “Not reported by this vehicle” after support discovery.
- Disconnected/not checked: retain saved assessment as historical; live detail
  explains adapter state.
- Stale saved assessment: retain original status and visibly label its age.
- Partial response/read error: show the available fields and specific missing
  fields; never promote it to a clean result.
- Profile mismatch: withhold NX 300 data and give a path to confirm the profile.

## Verification plan

1. UI/content: verify each of the four allowed regions and their available,
   unavailable, stale, disconnected, and error examples with fixtures. Confirm
   no TPMS/battery-health/brake/AWD/ADAS claims appear.
2. Data provenance: verify each displayed observation is from the selected
   2020 NX 300 profile and has the expected unit, source and timestamp. Ensure
   unsupported and malformed responses produce unavailable/error states, not
   zero or a status color.
3. OBD coordination: verify explicit live reads use the common scheduler,
   never overlap another scan/tool, stop when dismissed, and do not persist a
   Quick Assessment unless the existing scan workflow does so.
4. Model: check the direct GLB import's appearance against the source viewer,
   including base-color texture/material, initial orientation, drag rotation,
   reset, proxy-region mapping during rotation, loading/failure fallback,
   memory/frame stability, and reduced motion on supported iPhones. Confirm the
   asset and both license records are bundled and no runtime network request
   occurs. Screenshot evidence must say “Illustrative compact SUV” and
   distinguish generic geometry from the registered NX 300 profile.
5. Accessibility: VoiceOver can reach all regions without relying on spatial
   taps; text and status are clear with increased text size and color-independent
   cues.
6. Regression: run existing app unit/UI suites and a simulator journey for
   profile mismatch, no assessment, saved result and unavailable signal.
   Physical OBD validation is a distinct gate: simulator fixtures do not prove
   NX 300 ECU support or Veepeak behavior.

## Delivery gates and risks

- **Gate 1 — Design approved:** PM approves intent/data hierarchy; UX Designer
  delivers annotated flow/prototype; Architect verifies supported APIs and
  model format/license.
- **Gate 2 — Build ready:** licensed/usable vehicle asset selected, data-to-UI
  mapping and interaction acceptance criteria resolved.
- **Gate 3 — Local prototype:** iPhone simulator implementation with fixture
  and genuine local-source states, screenshots, and focused QA.
- **Gate 4 — Pilot verification:** test only signals actually supported by the
  target 2020 NX 300 + Veepeak; record raw sanitized evidence and limitations.

Primary limitations: the free CC0 asset is generic and may not contain separate
part meshes; GLTFKit2 has declared conformance/feature limitations and is a
third-party dependency; and SceneKit is a legacy rendering framework. The
viewer must not imply NX-exact styling or measured status of an unreported
component. Replacing the asset or renderer later requires a fresh license and
compatibility review.

Simulator evidence currently covers model loading, a direct Engine marker tap,
the labeled Emissions and Electrical controls, and the TPMS-unavailable state.
Direct taps for every 3D marker and rotation tracking still need focused QA.
This implementation does not add TPMS access, broaden supported vehicles,
change Health Scan policy, or imply a production release.
