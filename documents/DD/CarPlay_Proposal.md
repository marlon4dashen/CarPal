# CarPlay companion — design proposal

Status: **Draft for product review; not implemented or approved for release.**
Prepared 2026-12-06 against the on-device Milestone 8 baseline (`9900626`).
The [Project Brief](../PROJECT_BRIEF.md) remains the product source of truth.
This proposal is an optional extension; it does not replace the planned Health
Scan milestone or close outstanding physical-adapter validation.

## Vehicle scope for the interactive phone concept

The first interactive 3D vehicle experience is limited to the user's **2020
Lexus NX 300**. Other years, trims, powertrains, makes and models are future
milestones. Confirm the registered profile is specifically NX 300 before
showing part-level data; a generic NX match is not enough to claim tire,
battery or engine-system coverage. The concept should still work with the
vehicle model visible when optional readings are unavailable.

For this pilot, build a rotatable/selectable model with a small number of
verified regions and a detail sheet for each. Begin with the overall saved
Quick Assessment and control-module voltage only when the 2020 NX 300 reports
that PID. Do not label it battery health. Tire-pressure regions remain
unavailable until a validated TPMS source for this exact model is added.
Every reading must show its observation time and unavailable/unsupported
state. Expand to other vehicles only after a later milestone adds profile and
signal validation for them.

Design artifacts: [interactive browser preview](../../artifacts/carplay-design/preview.html)
and [static concept board](../../artifacts/carplay-design/carplay-concept.png).
These use fictional data and illustrate template content; neither is a
CarPlay simulator screenshot or evidence of implemented functionality.
See the [architecture and proposed verification](../Impl/CarPlay_Design_Notes.md)
for native integration constraints and the future test plan.

## Purpose

Let the driver glance at the last saved Quick Assessment and its recommended
next step on the vehicle display. CarPlay is a presentation surface for the
same iPhone data and interpretation, with no backend and no separate diagnosis.

The proposed first version is deliberately small: one saved-assessment focus
on home and one short result detail screen. Adapter state is secondary
information shown only when it explains a limitation or a blocked action. It does
not start scans, poll sensors, register vehicles, or run tools from CarPlay.
The user parks safely and performs those tasks on the iPhone. This boundary is
a proposed product choice, not a claim that Apple categorically prohibits
stationary diagnostic interactions.

Following the user's image and Quick Scan question, this draft also defines a
native vehicle thumbnail and an optional **parked Quick Scan** extension below.
The recommended first delivery remains the saved-result companion plus the
thumbnail, if supported by the selected native template. The scan option is a
product proposal requiring feasibility and explicit scope selection before
implementation. The latest user direction requests richer visual design: a
segmented scan-result indicator and an interactive vehicle model. Explore
these ideas while keeping CarPlay inside approved templates and glanceability
constraints; richer freeform exploration may belong on the parked iPhone app.

## Availability and feasibility gate

The candidate Apple category is **driving task**. CarPal's eligibility and
entitlement approval are unconfirmed. Apple-provided templates govern the
interface; the preview illustrates content and hierarchy, not a custom
dashboard that the app may freely draw. The architecture review identifies
`CPListTemplate` and `CPInformationTemplate` as the proposed supported
templates, with root plus one detail for the iOS 17 baseline. Periodic content
refresh must be no faster than 10 seconds; this is not a live sensor display.
Verify runtime behavior and eligibility before implementation.

CarPlay support does not imply CarPlay Ultra, instrument-cluster access,
vehicle controls, or access to the car's own sensor network. The existing
Veepeak/iPhone connection remains the source of diagnostic evidence. Verify
the actual head unit supports CarPlay; do not infer compatibility solely from
the registered vehicle model. Bluetooth permission and vehicle registration
are established on the iPhone before scanning. The saved-result companion
requires an existing compatible assessment or shows its empty state; the
optional Quick Scan flow can create the first assessment after setup.

References: [Apple CarPlay overview](https://developer.apple.com/carplay/),
[CarPlay development preparation](https://developer.apple.com/documentation/carplay/preparing-your-ios-app-for-carplay-development),
and [CarPlay Developer Guide](https://developer.apple.com/download/files/CarPlay-Developer-Guide.pdf).

## Proposed screens and interaction

Keep all destinations at most one push from the root for the iOS 17 baseline.
Use native template typography, contrast, focus and back navigation. Do not
depend on color alone. System chrome and screen dimensions vary by head unit.

| Screen | Content | Interaction |
| --- | --- | --- |
| CarPal home | Registered vehicle name in the native title; one assessment row with vehicle thumbnail, exact status, saved age and one concise next action; short section header for limited OBD coverage | Tap the assessment for detail. Read-only baseline has no additional action row. |
| Saved assessment | Original status; short evidence-linked reason; saved date/time; one next action; scope/coverage limitation. Connection context appears only when it explains unavailable data | Back to home. Detailed diagnostic evidence stays on iPhone. |
| Optional scan confirmation | Parked-use instruction and required eligibility/adapter state | Explicit Start or Back; a blocked preflight explains the requirement here rather than adding a permanent adapter panel. |

### Visual design direction and CarPlay boundary

The user prefers a modern, image-led interface over a text table. Explore a
visual Quick Scan result and an interactive vehicle model for the iPhone
experience. On CarPlay, keep assessment status and age immediately clear; use
a static car image as supporting identity. Apple owns template geometry and
interactions, so a Tesla-style custom 3D canvas with tappable body parts is not
assumed to be available in the driving-task category.

The user shared an 85% segmented ring as a visual reference. Do not use a
single overall health percentage: CarPal's evidence policy avoids numerical
scores, and such a percentage would imply unsupported coverage and precision.
A ring may visualize completed-scan composition only when each segment has a
defined, evidence-backed meaning, a visible legend, and cannot be mistaken
for an overall vehicle-health grade. Prefer a categorical result such as
“Service soon” with a restrained segmented status mark; do not show “85%”.

Vehicle hotspots are also data-dependent. Standard OBD-II coverage does not
provide tire pressures for the supported vehicle profile today. Do not show
invented tire values or imply tires are monitored. Control-module voltage is
a supported live-data PID, but it is an ECU-reported electrical reading, not
a complete traction-battery state-of-health measure. Only expose a hotspot
when that vehicle/profile explicitly supports the signal, its source and age
are clear, and the UI has a truthful unavailable state. Part-level exploration
is appropriate for a future parked iPhone screen; it is not part of this
CarPlay proposal yet.

Keep the CarPlay hierarchy: concise vehicle title, quiet “Limited OBD
assessment” label, one dominant saved-assessment item with a small static
vehicle image, categorical status and saved age, plus the optional Quick Scan
navigation action. The next action is one short phrase from the stored
recommendation; show its full wording on detail. Do not add a 3D hero model or
multiple panes to the CarPlay root.

Use this hierarchy for the CarPlay preview:

1. Native top bar: “NX 300” (or the concise registered vehicle name). In the
   optional scan variant, one secondary “Quick Scan” trailing navigation action
   through the supported native bar-button API. No tab strip.
2. One wide native assessment row: small static vehicle thumbnail; “Service
   soon”; secondary text “Saved 9 min ago · Arrange inspection”; disclosure
   indicator. This is one selectable item, not three independent cards.
3. Quiet section header above the item: “Limited OBD assessment”. No standalone scope card,
   no permanent adapter card, and no extra decorative vehicle panel.
4. On tap, replace home with one native information detail: title “Service
   soon”; “Saved Dec 6, 9:32 AM”; one evidence summary; full next action; short
   scope limit. No side-by-side detail panes or duplicate home content.

The preview should display **one head unit at a time**. Scenario selectors and
design notes belong outside that unit. Avoid a three-screen collage being
mistaken for the interface. A static board should feature the home screen;
detail and scan confirmation can be separate images or accessed interactively.
Native template geometry remains controlled by CarPlay, so the preview must
not imply that a large custom hero card, oversized image or freely positioned
typography is available.

If the native list cannot fit saved age and the action legibly, keep status
and age on home and put the action in the one-tap detail. If an approved native
navigation button cannot expose Quick Scan, the conditional scan variant may
use one secondary scan row. Do not restore the three-row status/adapter/scope
layout. Verify both fallbacks in native templates before implementation.

The assessment row is always labeled **saved**. “Adapter connected” means only
that the iPhone reports an adapter session; it is not a health verdict or a
promise of fresh readings. Opening CarPlay must not connect to an adapter,
issue OBD commands or acquire the diagnostic scheduler lease.

Avoid raw PID values, live gauges, scrolling graphs, long lists of codes,
confidence percentages, overall health scores, expanded history browsing, keyboards, pushy alerts and
automatic speech. The driver should not need to read a report to understand
the status and next action. A short “Limited OBD assessment” scope label stays
visible; never use “Safe to drive” or imply a vehicle-wide inspection.

## Content states

Copy below illustrates presentation. Actual status, reason, confidence and
action must come from the stored versioned assessment; the CarPlay presenter
must not invent a diagnosis or substitute a more reassuring status.

| Saved state | Primary label | Detail and next step |
| --- | --- | --- |
| Clean snapshot | No issue detected | “In the saved OBD snapshot.” Preserve any coverage limitation. Do not say the vehicle is currently healthy. |
| Supported fault | Service soon / Attention | Preserve the stored status. Example: “Engine computer recorded a lean condition.” Show the stored recommendation for diagnostic inspection, without guessing the failed part. |
| Insufficient evidence | Unable to assess | State the short stored reason. “Park safely before retrying on iPhone.” Never replace this with a clean result. |
| No compatible saved result | No saved assessment | “Run a Quick Scan on iPhone after parking safely.” No empty green status. |
| Adapter disconnected | Adapter disconnected | Keep the saved result with its date. “Saved results remain available.” Never relabel it as current. |
| Connection state unavailable | Status unavailable | Distinguish unknown from disconnected. Preserve readable saved data if storage is available. |
| Device data unavailable | Assessment unavailable | No cached result from an unverified vehicle. “Open CarPal on iPhone after parking safely.” |

Disconnection is independent of assessment status: a stored service finding
still appears if the adapter is disconnected. An old clean finding must not
gain freshness merely because the adapter reconnects.

## Vehicle image proposal

Use one small, static vehicle thumbnail in a native list item's supported image
slot, subject to the Architect's API verification. Keep the model/nickname as
text beside it. The image helps identify the registered vehicle; it must not
replace the saved-result status, timestamp or connection information. Do not
assume `CPInformationTemplate` offers a hero image or that a custom full-screen
vehicle drawing is available.

Use a bundled illustration for the known vehicle, or a generic vehicle glyph
when the model/image is unavailable. A generic illustration is not evidence of
an exact trim or exterior color. Avoid animation, rotating models, decorative
background photography and a photo-selection flow in CarPlay. Images must be
legible in both appearances and at the native maximum dimensions without
cropping important content. An unavailable image must not block assessment
viewing. Any future user-photo selection occurs on iPhone while parked and
requires a separate privacy/cropping design; it is not part of this proposal.

## Optional extension: parked Quick Scan from CarPlay

This option lets the user request the existing Milestone 8 Quick Scan without
reaching for the iPhone, after parking safely. It does not add live gauges,
continuous monitoring or a different assessment policy. It is conditional on
Apple accepting the driving-task interaction, supported native controls and
verified iPhone/adapter lifecycle behavior. A stationary speed sample is not
proof that the transmission is in Park or that a roadside location is safe.

Proposed flow:

1. The root “Quick Scan” action opens a native confirmation detail. It must say
   “Park safely and remain parked until the scan ends.” The user explicitly
   selects “I'm parked — start” or Back. Opening the row alone starts nothing.
2. Before collection, verify an eligible registered vehicle, ready adapter,
   no conflicting diagnostic operation, matching vehicle identity where
   available, and a trustworthy zero-speed observation. Moving or unavailable
   speed blocks collection with a reason; user confirmation cannot override it.
3. Show concise stage-level progress and an accessible Cancel action. Use
   the existing shared command scheduler and assessment service. No per-sensor
   values, fast animation or progress updates beyond the native category's
   refresh restrictions. Do not show a fake percentage or completion time.
4. The scan must not intentionally continue after detected motion. Check speed
   at start, between collection stages and immediately before completion;
   stop on positive or unavailable speed. This is a stronger proposed gate
   than relying only on the current start/end samples and requires engineering
   and physical verification. Discrete observations cannot guarantee no motion
   between samples. If the native environment offers driving restrictions,
   honor them as additional constraints rather than assume a universal Park
   signal exists.
5. Cancel, detected motion, adapter failure or CarPlay disconnection cancels
   this CarPlay-initiated operation and saves no new assessment. Preserve the
   previous saved result. Do not cancel unrelated phone-initiated work. A
   failed save must not show “Saved”; a later retry must not duplicate a row.
6. On successful completion and persistence, replace progress with the short
   saved assessment, timestamp, limitation and next action. Setup/registration,
   detailed findings and raw tools remain on iPhone after parking safely.

Confirmation, progress and completion replace the same detail position so the
root-plus-one-detail limit is retained. No automatic rescan or retry is
triggered by reconnecting CarPlay. If CarPlay disconnects after the result has
already been committed, retain that completed record; cancellation must be
resolved atomically against completion.

Additional future acceptance cases: declined confirmation sends no commands;
moving/unreadable speed cannot start or complete; motion between stages stops
work; Cancel and disconnect release the lease without saving; simultaneous
phone operations cannot overlap; background/locked-phone behavior is tested;
completion saves once; template controls remain readable and operable with
touch and rotary input. Review minimum button/control availability and
progress-update constraints before adopting this option.

## Age, identity and persistence

Show relative age on home (“Saved 12 min ago”) and an absolute date/time on
detail. A proposed display convention marks results older than 24 hours
“Older result”; that threshold is not a medical or mechanical expiry rule.
All results, including recent ones, describe past evidence and never certify
current condition. A future or invalid timestamp displays “Time unavailable”
rather than a false fresh age. Update relative age as the scene resumes.

Select the latest compatible completed Quick Assessment for the registered
vehicle by its original observation timestamp (`scannedAt`), not database
insertion time. “Saved” identifies the persisted observation; the displayed
age/date describe when it was observed. Canceled, unfinished or unsaved results never
appear. Keep the immutable payload, original status and recommendations.
Legacy records without the compatible payload remain on iPhone; show “No saved
assessment” with guidance to run a new Quick Scan rather than infer a result
from their old numeric score.

When the registered vehicle changes or is deleted, immediately clear its
CarPlay presentation. Never carry one vehicle's result to another. Do not
display VIN, license plate, raw diagnostic responses or personal identifiers.
The vehicle nickname/model is sufficient. Returning from a disconnect or
process restart reloads the saved result and recomputes its age. If storage is
unavailable, show an unavailable state instead of stale memory presented as a
verified current selection.

## Observable acceptance criteria for a future implementation

1. A fresh installation shows setup guidance after parking, with no fabricated
   result. A registered vehicle with no compatible assessment shows the empty
   state.
2. Clean, service, attention and unable-to-assess fixtures retain exactly the
   stored status, appropriate concise reason, recommendation and coverage
   caveat. Every result shows saved age; detail shows the timestamp.
3. Disconnecting the adapter changes only connection information. It never
   clears a saved fault, grants freshness, or starts a reconnection scan.
4. A result older than the proposed threshold is visibly older. Invalid or
   future timestamps are not represented as fresh. Relaunch updates age.
5. Canceling or failing a phone scan cannot publish a new saved CarPlay result.
   Completing and saving a phone scan updates the displayed result once.
6. Changing/deleting the saved vehicle clears the prior presentation. Legacy
   history does not create new evidence, confidence or status.
7. The saved-result companion emits no OBD commands, does not interfere with a
   phone diagnostic operation, and introduces no network dependencies. The
   optional scan extension has the separate explicit-start gates above.
8. All screens work with native touch and rotary/focus navigation where
   available, light/dark appearances, narrow/wide head units and long text.
   Template limits and visible truncation are checked on the target runtime.
   Home presents one dominant assessment item, with no separate vehicle,
   adapter and disclaimer panels; the optional scan entry stays secondary.
9. Capture screenshots from an actual CarPlay simulator implementation before
   claiming functional UI verification. A browser concept image is design
   evidence only. Then verify the target physical head unit, iPhone lock and
   reconnect behavior, Bluetooth coexistence and adapter behavior separately.

## Decisions remaining before implementation

- Confirm whether Apple accepts this use case for the driving-task entitlement.
- Choose the first-release scope: saved results plus a native vehicle thumbnail
  (recommended first delivery), or also the conditional parked Quick Scan
  extension. Live gauges remain outside both options. A “can it?” question
  does not by itself approve native implementation.
- Confirm the proposed 24-hour “Older result” display convention and concise
  copy with real assessment fixtures.
- Confirm head-unit compatibility and whether actual parked/locked-phone
  testing is available. Simulator acceptance cannot establish those behaviors.
- Schedule this extension relative to Health Scan; this draft does not change
  the current milestone order.
- Decide whether to add a separate visual vehicle-exploration experience to the
  parked iPhone app, with a signal-availability matrix by vehicle profile.
- Define and validate the semantics of any segmented Quick Scan graphic before
  it appears in product UI; no overall health percentage is proposed.

No app code, entitlement submission or release is authorized by this design
artifact alone. The user's requested deliverable is a reviewable design and
visual proposal.
