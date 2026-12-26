# Milestone 10 — NX 300 visual vehicle prototype

Status: **PM accepted for local prototype; simulator demo ready.** Remaining
acceptance work: verify rotation and direct taps for every on-model marker.
Product source: [Project Brief](../PROJECT_BRIEF.md), current CarPal baseline
`9900626`, and [NX 300 visual-data research](NX300_Visual_Data_Research.md).

## Purpose

Prototype an iPhone experience that helps the owner of one 2020 Lexus NX 300
understand CarPal's saved diagnostic evidence through an interactive generic
compact SUV model. The model is an illustrative navigation aid to real,
well-labeled information; it is not an exact NX replica and must not suggest
that CarPal monitors every system or that an unmeasured part is healthy.

The user asked to start with design and receive a product. This milestone
targets a working, reviewable iPhone prototype in the existing app. “Ship” here
means hand off that prototype locally with simulator evidence; App Store or
production release is outside scope.

## Milestone position and vehicle boundary

This is proposed as **Milestone 10**, after the already-planned Milestone 9
Health Scan. Keep M9's definition and validation gates intact. M10 is limited
to the confirmed **2020 Lexus NX 300, 8AR-FTS gasoline**, with the currently
supported Veepeak OBDCheck BLE. Other Lexus years, trims, powertrains and makes
are future milestones. The registered identity and profile must match before
NX-specific visual/data behavior is enabled.

## Product concept

Present one rotatable generic compact SUV as the visual home. Label it
“Illustrative compact SUV” beside the registered “2020 Lexus NX 300” profile.
The geometry need not match Lexus trim or year. Tapping an enabled region
opens a concise information sheet. A compact status ring may summarize the
categorical saved Quick Assessment, but it must not show an invented
percentage. Every measured value carries its label, unit and observation time.
The interface distinguishes saved assessment evidence from live readings and
shows “Not available for this profile” when a region has no supported source.

Provide an accessible list/grid alternative that exposes the same destinations
without requiring precision tapping on the illustration. Rotation is expected
for the 3D prototype; explicit, accessible part controls must remain usable if
hit mapping cannot follow rotation reliably.

The selected asset is the 4.6 MB Innerscene Generic compact SUV GLB, an original
unbranded model released under CC0. Keep the source URL, retrieval date,
asset-file SHA-256, and a copy of the license metadata with the bundled model.
Render the bundled GLB directly with GLTFKit2 + SceneKit in the iOS prototype,
subject to package-license and asset-compatibility checks; do not fetch the
model at runtime. An exact NX model may replace it in a future milestone after
product review and a separate license check.

## Initial regions and evidence

| Region | Prototype content | Source and display rule |
| --- | --- | --- |
| Overall vehicle | Latest saved Quick Assessment status, age and next action | Existing immutable local assessment. Preserve its category; no score or “safe to drive” wording. Empty state invites a phone Quick Scan. |
| Engine | Existing DTC summary and emissions/readiness state; selected engine observations only when supported | Reuse existing CarPal readers/catalog. PID availability is discovered from the ECU; no value is inferred from model year alone. Each observation has units/time and is not independently diagnosed. |
| Electrical | Control-module voltage only if reported | Call it “Control-module voltage”; never “battery health”. Show unavailable when unsupported. |
| Tires | Informational unavailable state in this prototype | CarPal currently has no validated TPMS reader for the NX 300 + Veepeak setup. Do not display target pressure as measured pressure or fake live values. TPMS access is a separate future milestone. |
| Brakes, transmission/AWD, hybrid battery, cabin/ADAS/body | Omit health claims; optionally show a neutral “Not covered” explainer if UX finds it useful | No corresponding validated reader and interpretation in this pilot. Keep NX 300 gasoline distinct from NX 300h. |

Any presentation fixture must be visibly marked **DEMO DATA** and never saved
as a real assessment or confused with a connected vehicle observation. Prefer
real saved assessments and discovered PIDs when available; allow fixture mode
for design review without adapter hardware.

## User flow

1. Open Vehicle Home for a confirmed 2020 NX 300 profile.
2. See the vehicle illustration, categorical latest assessment and its saved
   age. If there is no compatible result, show a neutral empty state.
3. Select Engine, Electrical or Tires by tapping a labeled hotspot or using the
   accessible region list.
4. Review a short sheet with evidence, units/source, observation time and
   clear support status. Dismiss to return to the same vehicle view.
5. A Quick Scan action remains the existing parked phone workflow. Starting it
   is not required to browse saved results; incomplete/canceled scans do not
   appear as new evidence.

## Acceptance criteria

1. On an exact confirmed NX 300 2020 gasoline profile, the screen shows the
   registered profile identity alongside a clearly labeled illustrative
   generic compact SUV. It must not call the generic geometry an NX model.
   A different or incomplete profile cannot inherit its region data.
2. Tapping or keyboard/accessibility-selecting each enabled region opens the
   matching detail; dismissing returns to the prior view and selection.
3. Quick Assessment status/time/recommendation exactly match the saved payload.
   No percentage is shown unless a separately approved, validated score is
   defined. Current M10 scope does not define one.
4. An OBD value is shown only when capability discovery and a successful
   observation produce it. Unit, source label, and observation time are visible.
   Missing, stale, malformed or unsupported data is never rendered as zero,
   green, healthy, or fresh.
5. Control-module voltage is never described as battery health. Tire pressure
   remains unavailable without a validated TPMS source. No brake, transmission,
   AWD, hybrid-battery or ADAS health claim is fabricated.
6. Fixture mode is visibly marked demo and cannot be persisted into production
   assessment history. Real and fixture states are distinguishable at a glance.
7. The list/grid alternative provides equivalent navigation and information.
   Labels do not rely on color; VoiceOver names each selectable region and its
   state. Dynamic Type and narrow iPhone layouts keep core status readable.
8. The prototype has no new network dependency and reuses existing local data
   services. Scanning remains stationary, read-only and governed by existing
   Quick Scan policy.
9. Handoff includes a working simulator build, fresh UI journey evidence,
   screenshots of home and representative supported/unavailable detail states,
   and a short install/run guide. These are prototype claims, not physical TPMS
   or full vehicle validation.
10. The bundled GLB loads offline and rotates in the simulator through the
    selected iOS renderer. Asset source, CC0 license metadata, retrieval date,
    and SHA-256 are recorded; the GLTFKit2 MIT notice is included. If GLB
    parsing or visual validation fails, use the existing static illustration as
    a labeled fallback; do not call it rotatable 3D.

## Out of scope

- TPMS decoding or tire pressure values; first validate access as a separate
  research/integration milestone.
- Other vehicle identities, years, trims, engine variants or adapters.
- New health scoring, fault thresholds, diagnoses, or whole-car condition
  claims.
- Brake-wear, transmission, AWD, hybrid battery, body, airbag, ADAS or service
  reset functionality.
- 3D visualization in CarPlay, CarPlay entitlement work, background telemetry,
  cloud/backend services, and App Store release.

## Review and remaining verification

- PM accepted the generic CC0 compact-SUV approach for a local prototype.
- UX and Architect reviews informed the region placement, GLTFKit2 + SceneKit
  renderer, and labeled system-card fallback.
- Simulator UI journey passes for model loading, one direct on-model Engine
  tap, region-card navigation, and unavailable TPMS messaging.
- Direct taps on every marker, rotation tracking during interaction, and
  physical Veepeak/NX validation remain unverified. These are required before
  marking this milestone complete or using it as a vehicle-specific claim.

## Milestone gates

1. PM approves product definition and UX handoff.
2. Architect reconciles rendering, data projection and test plan.
3. Builder implements the reviewed prototype.
4. Independent QA verifies interaction/data states and regression behavior.
5. PM accepts the product prototype; Delivery confirms local handoff evidence.

Current state: a reviewable local prototype is ready to demo. The remaining
verification above is required before the milestone can be marked complete.
This does not imply that TPMS access, all NX systems, or production release
have been validated.
