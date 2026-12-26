# CarPlay design notes and proposed verification

Status: **Draft for product review; no CarPlay implementation or runtime validation.**
Prepared 2026-12-06 against committed app baseline `9900626`. Product source:
[CarPlay proposal](../DD/CarPlay_Proposal.md), linked from the
[Project Brief](../PROJECT_BRIEF.md). Existing Milestone 8 acceptance and the
planned Milestone 9 Health Scan retain their scope and status.

Revision: the user also asked about displaying the vehicle image and initiating
Quick Scan. The original read-only companion is **Option A** below; **Option B**
adds a stationary Quick Scan, subject to the additional requirements in the
extension section. Both remain design options, not implemented features.

UX revision: replace the earlier dashboard-like composition with one focused
native screen at a time. The template contract below supersedes earlier
multi-row or side-by-side overview concepts.

Visual-design feasibility review: the product references include a segmented
scan-status ring and an interactive 3D vehicle. Treat these as design
aspirations; standard driving-task templates do not allow an arbitrary custom
canvas or a user-defined tappable vehicle model. The feasible native direction
is a status visualization using supported template content, followed by
selectable, labeled signal categories. Image rows are supported, but a row's
image is not an independent hotspot.

## Feasibility and Apple constraints

CarPlay is an additional scene in the existing iPhone app. Apple renders its
templates; the proposal is not a SwiftUI screen mirrored to the head unit.
The driving-task category supports list and information templates. Keep the
entire hierarchy to two templates including root, compatible with iOS 17;
the higher limit on iOS 26.4+ is unnecessary here. Configure
`CPTemplateApplicationSceneSessionRoleApplication` and a
`CPTemplateApplicationSceneDelegate`, preserving the existing phone scene.
[Apple: building the initial interface](https://developer.apple.com/documentation/carplay/building-your-apps-initial-carplay-interface).

The proposed category is **driving task**, with entitlement
`com.apple.developer.carplay-driving-task`. Eligibility for a saved OBD
assessment companion is unconfirmed: a useful phone app does not automatically
qualify. Apple requires tasks that help with driving, template UI, and periodic
data refresh no faster than once per ten seconds; real-time engine gauges do
not fit this category. No setup, detailed settings, custom canvas, map, or
instrument-cluster experience is proposed.
[Apple CarPlay Developer Guide, driving-task guidelines and templates](https://developer.apple.com/download/files/CarPlay-Developer-Guide.pdf).

Production availability depends on Apple granting the appropriate entitlement
and matching the app's signing profile. No entitlement application or portal
change has been made. Request eligibility early if the user elects to proceed;
do not promise App Store acceptance. A design preview does not prove entitlement
or device compatibility.
[Apple: preparing for CarPlay](https://developer.apple.com/documentation/carplay/preparing-your-ios-app-for-carplay-development).

## Template contract for the preview

| Surface | Proposed implementation | Navigation |
| --- | --- | --- |
| Vehicle overview | Standalone `CPListTemplate`, vehicle/model title, one primary saved-assessment row with static vehicle thumbnail, exact status, saved age and short next step; section header “Limited OBD assessment” | Root |
| Saved assessment | `CPInformationTemplate`, compact status/time, guidance, and limitation items | One push from root |
| No-result or setup guidance | The same primary row opens concise recovery content in `CPInformationTemplate` | One push from root |
| Optional Quick Scan | One trailing `CPBarButton` labeled “Quick Scan”; opens confirmation then in-place progress/result on `CPInformationTemplate` | One push from root, then update in place |

Each row routes directly from root to its detail; details never push another
detail. Back uses the system control. Do not render fake Apple chrome as app
content. Production type, spacing, truncation, focus, sidebar, and appearance
come from iOS and the head unit; browser mockups illustrate content and hierarchy.

The primary result fills the content's attention rather than sharing it with
a persistent left menu or right report. Do not render three panels, a custom
dashboard, or a simultaneous master/detail interface. Adapter state is secondary
detail content or actionable scan-preflight guidance, not a permanent peer
panel or root row. The system's own CarPlay sidebar remains system UI.

`CPListTemplate` conforms to `CPBarButtonProviding`; use
`trailingNavigationBarButtons` for the optional scan entry and
`CPBarButton(title:handler:)` for its label. Use a standalone root, not a tab
bar child, because the latter does not show these bar buttons. If the actual
target display cannot fit a readable Quick Scan bar label, use one secondary
Quick Scan row as a tested fallback rather than a custom floating button.
[Apple: list template](https://developer.apple.com/documentation/carplay/cplisttemplate),
[navigation-bar controls](https://developer.apple.com/documentation/carplay/cpbarbuttonproviding),
and [text bar button](https://developer.apple.com/documentation/carplay/cpbarbutton/init(title:handler:)).

The scope label uses a native section **header**, not an invented footer API.
The single row retains its title and secondary text; use bounded concise copy
and verify truncation on the smallest supported screen. Saved age is mandatory;
if a next action cannot fit legibly, move its complete text to detail rather
than shrinking text. Essential scope must remain visible in the header.
[Apple: list section](https://developer.apple.com/documentation/carplay/cplistsection).

An information-template root is technically an alternative, but its text/items
surface has no proposed thumbnail slot. Retain the list root to satisfy the
vehicle-image requirement without inventing a hero image or custom canvas.

### Focus and rotary interaction

The native row is one selectable target, not separate hotspots for image,
status and text. The optional navigation-bar scan button is a second action
with a distinct label. Rely on system focus and Back behavior, and verify the
rotary controller can reach both without a touch-only shortcut. Activation of
the row opens detail; activation of Quick Scan opens confirmation and does
not start collection. Detail has Back and only the actions for its current
state (Start before collection, Cancel during collection). Retain stable
templates during progress so updates do not repeatedly reset focus. Do not
encode status only by color or indicate progress using custom animation.

Keep information detail to roughly three concise items even though the API
allows ten; the API supports at most three actions. The design needs no custom
action buttons on Option A detail screens. Option B uses Start and Cancel
actions as specified below.
[Apple: information-template initializer](https://developer.apple.com/documentation/carplay/cpinformationtemplate/init(title:layout:items:actions:)).

## Proposed app integration

1. Move composition lifetime above the phone view. Today `CarPalApp` attaches
   a SwiftData container to `WindowGroup`, while `ContentView` constructs
   `VehicleProfileStore`, `ScanHistoryStore`, and vehicle integration objects.
   A future app-level composition root should create one shared model container
   and one adapter/session graph that either scene can access independently.
2. Add a main-actor CarPlay presenter that projects immutable domain results
   into template data. Reuse `ScanHistoryStore` and existing assessment status,
   confidence, limitations, and next-action policy. Do not reclassify faults or
   derive new advice in the CarPlay layer. No backend, new cloud service, or
   App Group is required for these two scenes in the same application.
3. Query only the registered vehicle's latest saved Quick Assessment. Publish
   after successful persistence; never treat pending, cancelled, or failed-save
   scans as saved. Preserve the original scan time and vehicle association.
   Legacy-only history without the needed summary shows an unavailable-state
   explanation rather than invented confidence or a converted legacy score.
4. Keep all mutable stores and template calls on their existing main actor.
   Share value snapshots across boundaries, not live SwiftData model instances
   crossing actors. Cold CarPlay launch must initialize persistence without
   opening `ContentView`. Storage/protected-data failures show unavailable
   rather than presenting cached data as current.
5. For Option A, observe completed saves, vehicle edits/deletion, and existing adapter state.
   Rebuild only relevant template data and coalesce periodic display refresh
   to at most once per ten seconds. No second adapter client, OBD scheduler,
   polling loop, connection attempt, or scan is created by opening CarPlay.
6. Disconnecting CarPlay releases its observers and interface controller only;
   it must not tear down an active phone operation. Reconnecting rebuilds
   from persisted truth, not an obsolete template cache.

## State truth and lifecycle

A saved result is a historical observation, including when its age is only a
few minutes. Always label it saved and show its observation time or age; never
call it current vehicle health or imply driving safety. Advancing wall-clock
time changes the age label only, not the assessment. An old result retains its
original status and a historical qualifier. The DD proposes an “Older result”
label after 24 hours as a display convention only, not a mechanical expiry or
new diagnosis. Invalid/future timestamps show “Time unavailable”.

Adapter connection and saved assessment are separate facts. A disconnected
adapter does not erase history, and a connected transport does not prove the
vehicle matches the saved profile. Display the registered vehicle explicitly;
if a mismatch is known, withhold association with the connected vehicle and
show a mismatch explanation. Unknown connection state is not connected.

The existing app does not declare `bluetooth-central` background mode.
CarPlay v1 must work from stored results when the phone UI is inactive and
must tolerate stale or unavailable connection knowledge. On scene activation,
reconcile actual observable state before presenting a live connection label;
otherwise use “Connection not checked” or “Last known connection”. Do not
promise continuous monitoring. Future sustained BLE work would require a
separate lifecycle design and physical testing. Core Bluetooth background
modes provide event handling, not unlimited execution; iOS may terminate the
app and interrupt connections.
[Apple: Core Bluetooth background processing](https://developer.apple.com/library/archive/documentation/NetworkingInternetWeb/Conceptual/CoreBluetooth_concepts/CoreBluetoothBackgroundProcessingForIOSApps/PerformingTasksWhileYourAppIsInTheBackground.html).

Option A does not initiate registration, pairing, Quick Scan, code clearing,
Health Scan, notifications, or a phone deep link. Recovery copy says to use
CarPal on iPhone **when safely parked**. These are proposed scope choices,
not claims that Apple universally forbids every such feature.

## Extension options: vehicle image and Quick Scan

### Static vehicle image — recommended in both options

`CPListItem.image` accepts a static `UIImage` at the leading edge of a row.
Use the existing registered vehicle artwork, pre-rendered as a small image,
with a generic car fallback. Keep the model/name in text so a missing image
does not hide identity. Use light/dark asset variants and size to the runtime
`CPListItem.maximumImageSize`; do not promise a fixed pixel footprint across
head units. Apple controls placement and scaling.
[Apple: list-item image](https://developer.apple.com/documentation/carplay/cplistitem/image)
and [maximum image size](https://developer.apple.com/documentation/carplay/cplistitem/maximumimagesize).

This does not support recreating the phone's full-width vehicle hero, arbitrary
background art, or an interactive 3D car. Keep the iOS 17 design on the ordinary
list-item image API; newer image-card layouts are unnecessary. The proposed
information-template detail has text items and actions, not a custom image
panel. Reuse correctly licensed bundled imagery without network fetching.

### Visual interaction boundary and signal availability

CarPlay driving-task apps must use system templates for information and
controls. A full-screen 3D car with independently tappable tire, battery, and
engine hotspots would require custom rendering and hit targets, which the
standard driving-task template contract does not provide. `CPGridTemplate`
allows a grid of image buttons, but that is a set of discrete labeled
categories, not hotspots mapped over a vehicle illustration. A possible
native alternative is a concise status summary plus a small labeled grid of
available signal categories, each opening a template detail. Verify the
specific template/category combination and Apple entitlement before adopting
that layout. The ring can be represented only as an approved static image or
template accessory if permitted by the chosen template; do not animate it or
refresh it like a live gauge. Prefer exact saved status text and timestamp over
a percentage, because Quick Assessment does not define an 85% score.
[Apple: driving-task guidelines](https://developer.apple.com/download/files/CarPlay-Developer-Guide.pdf)
and [Apple: grid template](https://developer.apple.com/documentation/carplay/cpgridtemplate).

Current standard live-data catalog and limits:

| Signal concept | Current CarPal coverage | UX implication |
| --- | --- | --- |
| Overall Quick Assessment | Saved, evidence-linked assessment status, confidence, limitations, recommendation | Show the exact status and age; no numeric percentage unless product later defines and validates a score. |
| Control-module voltage | Standard Mode 01 PID `0x42`, catalogued as control-module voltage; availability depends on ECU support | May show a voltage observation only when the vehicle reports it and the value has an explicit observation time. Do not call it traction-battery or 12V battery health. |
| Engine RPM | Standard Mode 01 PID `0x0C`, catalogued | Available only when ECU reports it; it is operating data, not a stored vehicle-health score. Avoid live updates on CarPlay. |
| Coolant temperature | Standard Mode 01 PID `0x05`, catalogued | Same support and freshness limits; not a diagnosis alone. |
| Fuel trims / engine load / throttle / speed | Standard Mode 01 PIDs `0x06`, `0x07`, `0x04`, `0x11`, `0x0D`, catalogued | Available per ECU support; interpret only with context, never as generic status tiles detached from scan evidence. |
| Tire pressure at each wheel | Not in current standard PID catalog or decoded service | Do not show invented pressure values. Requires verified manufacturer-specific data or a separate supported TPMS source, with per-vehicle validation. |
| 3D body parts / battery pack status | No standard CarPal model geometry or traction-battery telemetry in the current implementation | Artwork can identify the registered vehicle, but tapping a region cannot imply data coverage. Only show a category when its signal source and support are verified. |

The standard PIDs above are conditional capabilities, not guarantees that a
given vehicle reports them. Mode 01 voltage is ECU/control-module voltage;
vehicle-specific battery state-of-health or TPMS readings must not be inferred
from it. CarPal's current pilot targets an OBD-II Veepeak adapter and vehicle;
any manufacturer-specific expansion needs a separately validated profile.
[CarPal live-data catalog](../../CarPal/Resources/live_data_catalog.json).

### Option B — explicit stationary Quick Scan

CarPlay action handlers can call application logic. A `CPTextButton` on a
`CPInformationTemplate` therefore provides a technical entry point to the
same Swift Quick Scan coordinator used by iPhone.
[Apple: text-button actions](https://developer.apple.com/documentation/carplay/cptextbutton).
This establishes an API mechanism, **not permission for the OBD use case**.
No reviewed Apple source explicitly approves CarPal diagnostic scanning.
Include the parked-only workflow in the entitlement proposal; Apple's
driving-task eligibility decision remains an external dependency. Do not
reclassify the app as navigation or video to obtain different UI capabilities.

Proposed flow stays within the existing root-plus-one-template limit:

1. The root's trailing Quick Scan bar button shows a `CPInformationTemplate`
   explaining “Park safely and keep the vehicle stationary.” Show Start only
   when a registered eligible vehicle, ready adapter, and idle shared operation
   coordinator are available. Missing permissions/pairing require parked
   iPhone setup, not a CarPlay form. Opening the app or selecting Quick Scan alone
   does not emit OBD commands.
2. Explicit Start is the user's parked confirmation. Take the single shared
   diagnostic lease, verify connected identity and read speed before diagnostic
   collection. Positive, missing, malformed, stale, or unsupported speed blocks
   the scan with an explanation. Never substitute GPS, last session's speed,
   absence of a UI restriction, or an unchecked “parked” assumption.
3. Use the same second-level template for a concise “Checking vehicle” or
   “Collecting evidence” state with Cancel. Mutate its items/actions instead
   of pushing progress, confirmation, and result as extra templates. Coalesce
   periodic progress updates to at most once every ten seconds; the OBD service
   may internally collect more often. Do not display live numeric sensors.
4. Require additional speed checks between collection stages and at completion,
   while preserving the existing evidence/identity policy. Missing speed at
   these checks blocks completion without saving; positive observed speed
   interrupts completion. Zero-speed readings establish only
   discrete stationary observations: they do not prove transmission Park or
   continuous immobility. The UI must not claim the app verified gear position.
   These bounded inter-stage speed checks and the strict no-save rule on
   missing speed are proposed stronger requirements for Option B, not behavior
   the current coordinator guarantees.
5. Save once through the shared store. Only after success replace the same
   template content with Saved assessment. On save failure, label the result
   unsaved and offer Save again or Cancel; do not present a fresh saved result
   on root. Keep the existing cancellation-before-save protection so a
   cancelled operation cannot subsequently commit a result.

The CarPlay session's `limitedUserInterfaces` exposes keyboard/list limits,
not a trustworthy parked or gear-Park signal. Respect those restrictions but
do not use their absence as permission to scan.
[Apple: limitable user interfaces](https://developer.apple.com/documentation/carplay/cplimitableuserinterface).

### Shared operation and scene lifetime requirements for Option B

Move scan ownership out of either view into an app-scoped operation controller.
Phone and CarPlay observe one operation ID, origin scene, cancellation state,
result, and persistence state. A second Start on either display is rejected
or shows the existing operation; it must not queue a surprise scan. Reuse
`QuickScanCoordinator`, `StandardOBDDiagnosticService`, and the same adapter
session/scheduler; the CarPlay presenter does not create a second reader graph.

Proposed conservative policy: Cancel or Back during a CarPlay-origin scan
cancels that operation before returning to root. Losing the CarPlay scene
while its scan is active cancels it and saves nothing unfinished; reconnecting
does not auto-retry. Scene lifecycle policy must distinguish phone locking
from actual loss of the active CarPlay scene. A phone-origin operation remains
owned by the phone/app controller when CarPlay disconnects. The current
coordinator's cancellation disconnects the adapter, so apply cancellation
only to the operation being owned/cancelled and release the lease correctly.

The scene can be active while the phone UI is inactive, but this is not an
unlimited-background-execution guarantee. Verify collection with a locked
phone and actual adapter notifications. On suspension, transport loss, or
process termination fail conservatively and preserve only already-saved
results. Add `bluetooth-central`/restoration only if implementation research
establishes a session-based need; do not assume that flag makes OBD polling
uninterrupted. The existing app currently has no such declaration.

### Additional future tests for image and Option B

| Scenario | Expected observation |
| --- | --- |
| Correct/missing artwork; light/dark; compact/wide head units | Recognizable static thumbnail, readable name, no clipping; generic fallback; no animated/network image dependency. |
| Root design and full-screen transitions | One primary result row, optional scan bar button, no custom side-by-side panels; detail replaces content and Back restores root. |
| Rotary/focus navigation and touch | Result and scan entry reachable and distinct; no tap-only image action; Back and Cancel reachable; content updates do not repeatedly steal focus. |
| Narrow display and long localized text | Saved age and scope remain readable; complete recommendation on detail; test bar-label fit or native secondary-row fallback. |
| Navigate to Quick Scan without Start | No OBD commands or scan operation. |
| Start with moving, unknown, unavailable, or stale speed | Block collection; clear reason; no clean result; no bypass from unrestricted keyboard/list flags. |
| Start at zero; positive speed at final/intermediate check | Interrupt and save no completed scan; describe observed movement accurately. |
| Start at zero; intermediate/final speed unavailable | Interrupt without saving under Option B's stronger proposed gate; never produce clean. |
| Phone and CarPlay Start together; repeated Start | Exactly one operation and command stream; no queued automatic second scan. |
| Cancel/Back/disconnect during collection or save boundary | Correct operation cancelled; no late save; lease freed; prior saved result preserved. |
| CarPlay disconnect during phone-origin scan | No accidental cancellation of phone-owned operation. |
| Locked phone; screen switch; suspension; process death | No false completion or background guarantee; recover to persisted truth and explicit retry. |
| Persistence failure and retry | Unsaved label until actual save; stable ID and exactly one history row. |
| Confirmation → progress → result/failure | At most two templates throughout; periodic data updates no faster than ten seconds. |

Native CarPlay testing and target Veepeak/head-unit testing are required before
claiming either image rendering or scan operation works in the car. A browser
preview can demonstrate proposed flow only.

## Proposed black-box test plan

These tests cover the read-only baseline (Option A) and shared presentation
behavior. Option B additionally uses the tests above; its explicitly initiated
scan is the exception to the baseline no-command assertions. No tests here
have been executed for a native CarPlay implementation.

| Scenario | Expected observation |
| --- | --- |
| Cold CarPlay launch; phone UI unopened | Root loads saved result for registered vehicle; no phone navigation prerequisite. |
| Clean, Attention, Service soon, Unable to assess | Exact saved status, consistent next action and limits; timestamp visible; no score or safety assurance. |
| No vehicle, no assessment, legacy-only, unreadable storage | Truthful empty/unavailable state and parked-phone recovery; no fabricated clean state. |
| Saved result hours/days old; clock/time-zone change | Correct historical date/age, no “live” wording or unexplained reinterpretation. |
| Adapter disconnected, Bluetooth denied/off, unknown state | Saved result remains historical; connection state is independent and conservative. |
| Connected VIN differs or saved vehicle changes/deletes | No wrong-vehicle association, old summary cleared when registration is removed. |
| Phone scan underway; cancelled; save fails | CarPlay retains last successfully saved result; adds no row and issues no OBD commands. |
| Phone completes and saves assessment | Display reflects new saved snapshot without rebuilding the session or duplicate persistence. |
| Connect/disconnect CarPlay during phone scan | Phone scheduler and scan continue according to existing policy; no duplicate adapter/session. |
| Phone locks, app suspends/relaunches, storage protected | No false connected state or guaranteed background claim; unavailable states recover truthfully. |
| Rapid input and repeated navigation | Two-template maximum; Back stable; no double pushes; periodic refresh at least ten seconds apart. |
| Light/dark, compact/wide screen, touch and rotary controls | Content readable, focus order logical, no clipped essential action/time/limitation. |
| Network unavailable | Saved-result viewing works entirely locally. |

Verification layers: first inspect browser concept and content-state coverage;
then unit-test the result projection and lifecycle boundaries during native
implementation; then run real CarPlay template UI with entitled/signable build,
recording OS, display configuration, interactions, and screenshots. Finally
validate wired/wireless CarPlay as applicable on the actual pilot head unit,
phone locking and Veepeak coexistence. Lexus model/year alone does not prove
the individual head unit supports or has enabled CarPlay. Record mock
screenshots separately from native screenshots and hardware evidence.

## Architecture disposition

The proposed template hierarchy and local data projection are technically
plausible on the existing iOS 17 baseline. The draft does not authorize app
implementation, establish Apple eligibility, or replace Milestone 9. Product
review and entitlement feasibility remain future implementation inputs.
