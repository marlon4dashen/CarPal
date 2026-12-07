# CarPal - MVP Implementation Plan

## 1. Purpose

This document implements the offline-first MVP described in
`documents/PROJECT_BRIEF.md`. One iPhone app communicates with the supported
Veepeak OBDCheck BLE adapter, registers one vehicle, exposes read-only
diagnostic tools, and runs Quick Scan and Health Scan. All diagnostic
processing runs in Swift. The Python prototype under `backend/` is kept as a
development reference.

The MVP bundles one enabled Health Scan diagnostic profile for the 2020 Lexus
NX 300. Versioned profile data governs eligibility and plan selection.

## 2. Architecture Decisions

* Registration requires a ready OBD adapter session. Read the Mode 09 VIN and
  available ECU identity, then ask the user to confirm model year. A failed
  VIN read allows manual recovery after adapter readiness.
* Registration defaults to offline catalog selection and user confirmation.
  An optional direct NHTSA vPIC lookup enriches the candidate after an
  explicit confirmation of the VIN and year sent to NHTSA.
* Store attribute provenance and confirmation state. Missing values remain
  unknown. An ambiguous identity cannot enable the pilot profile.
* Keep the existing Vehicle Home card and the `Scans` and `Diagnostic Tools`
  workspaces. Tools and scans share one set of diagnostic capability services.
* Keep UI, BLE/session management, parsing, versioned data, and assessment
  policy in separate Swift modules or types.
* Save the confirmed profile and final assessments in SwiftData. Keep
  active-session raw observations in bounded memory and clear them on exit.
* Clear Codes, active tests, broad manufacturer diagnostics, user-facing raw
  export, hosted processing, and generative explanations are outside the MVP.

## 3. Existing Baseline

Milestones 1 through 3 produced reusable infrastructure:

* SwiftUI application shell and design system
* SwiftData vehicle and scan-history stores
* Vehicle Home card and curated static Lexus artwork
* Mock adapter scenarios for simulator testing
* CoreBluetooth Veepeak discovery and connection
* ELM327 initialization, command framing, timeouts, and response cleanup
* Standard PID parsing and typed scan errors
* Initial scan process and result screens

The current manual vehicle form, fixed seven-stage scan coordinator, and
on-device `HealthAssessmentEngine` are legacy architecture. They may remain
temporarily while the new vertical slices land, but they must not become the
foundation for new work. Unreachable code, obsolete tests, and unused assets
must be removed when each replacement slice is complete.

The Milestones 1-3 architecture refactor is complete. Connection state now
flows through `AdapterSessionManager`, ELM commands are serialized through
`OBDCommandScheduler`, and standard support/core-data composition lives in
`StandardOBDDiagnosticService` instead of `CoreBluetoothOBDClient`. The legacy
assessment engine remains in use only to preserve the current scan experience
until Milestone 8 replaces it with on-device Quick Assessment.

---

# System Architecture

## 4. End-to-End Architecture

```mermaid
flowchart LR
    CAR[Vehicle ECUs] --> ADAPTER[Veepeak OBDCheck BLE]
    ADAPTER --> TRANSPORT[iOS BLE and ELM Transport]
    TRANSPORT --> SCHED[Serialized OBD Command Scheduler]

    SCHED --> ID[Vehicle Identity Capability]
    SCHED --> DTC[DTC Capability]
    SCHED --> LIVE[Live Data Capability]
    SCHED --> FF[Freeze Frame Capability]
    SCHED --> READY[Readiness Capability]
    SCHED --> M6[Mode 06 Capability]

    ID --> REG[Registration Coordinator]
    REG --> CATALOG[Bundled Vehicle Catalog]
    REG -->|Optional VIN lookup| VPIC[NHTSA vPIC]
    REG --> REGISTRY[Bundled Diagnostic Profile Registry]
    REG --> PROFILE[Local Vehicle Profile]

    DTC --> TOOLS[Diagnostic Tools UI]
    LIVE --> TOOLS
    FF --> TOOLS
    READY --> TOOLS
    M6 --> TOOLS

    DTC --> QUICK[Quick Scan Orchestrator]
    LIVE --> QUICK
    FF --> QUICK
    READY --> QUICK
    M6 --> QUICK

    LIVE --> HEALTH[Health Scan Collector]
    DTC --> HEALTH
    READY --> HEALTH
    M6 --> HEALTH

    QUICK --> RULES[Local Rules and Findings Engine]
    HEALTH -->|bounded observations| RULES
    RULES --> EXPLAIN[Deterministic Explanation]
    EXPLAIN --> RESULT[Versioned Assessment]
    RESULT --> PROFILE
```

## 5. Dependency Rules

* Views depend on feature coordinators and typed domain contracts.
* Tools and scan workflows compose the same diagnostic capabilities.
* Capabilities use a shared serialized command scheduler and feed bounded
  responses into local parsers.
* The profile resolver evaluates versioned bundled data and returns typed
  eligibility. Workflows consume that result.
* Optional VIN lookup uses a replaceable provider interface and is confined to
  registration. Provider errors never block the offline registration path.
* The explanation layer consumes validated results and preserves their findings
  and urgency.

## 6. Shared Contracts

Version Codable contracts for bundled data and persisted assessment summaries.
Include policy, rule-set, catalog, and diagnostic-profile versions where
applicable. The local services exchange typed values in process.

```swift
struct VehicleAttribute<Value: Codable & Sendable>: Codable, Sendable {
    let value: Value?
    let source: AttributeSource
    let requiresConfirmation: Bool
}

struct CanonicalVehicleIdentity: Codable, Sendable {
    let vin: VehicleAttribute<String>
    let modelYear: VehicleAttribute<Int>
    let make: VehicleAttribute<String>
    let model: VehicleAttribute<String>
    let engine: VehicleAttribute<String>
    let fuelType: VehicleAttribute<String>
    let driveType: VehicleAttribute<String>
    let calibrationIDs: [String]
}

struct DiagnosticEligibility: Codable, Sendable {
    let profileID: String?
    let profileVersion: String?
    let quickScan: SupportLevel
    let healthScan: SupportLevel
    let limitations: [String]
}
```

`SupportLevel` must distinguish `supported`, `limited`, and `unsupported`.
Unknown identity and unsupported capability are not represented as `false`
defaults because they require different recovery and user messaging.

---

# iOS Design

## 7. App Responsibilities

* Manage Bluetooth discovery, adapter connection quality, ELM initialization,
  standard OBD commands, and serialized adapter access.
* Read VIN, ECU identity, capabilities, and observations. Confirm and persist
  the vehicle profile locally.
* Parse and enrich diagnostic results from bundled versioned catalogs.
* Run Quick Scan collection and Health Scan sampling over shared capabilities.
* Validate bounded observations, derive findings, assign status and confidence,
  and render evidence, limitations, and next actions.
* Store final summaries locally. Keep raw graphs and active scan state in
  bounded memory.

## 8. App Navigation

When no vehicle is saved, app launch enters the registration flow. The main app
shell is unavailable until registration completes.

After registration, Vehicle Home is the landing page:

```text
+--------------------------------------------------+
| CarPal                              Profile / Gear |
|                                                  |
| [ Existing vehicle image and information card ] |
| [ Adapter status and Check Connection action   ] |
|                                                  |
|       [ Scans ]       [ Diagnostic Tools ]       |
| ------------------------------------------------ |
| Selected workspace content                       |
+--------------------------------------------------+
```

The two workspaces are a segmented control or equivalent content switch below
the persistent vehicle card, not two copies of Vehicle Home. Vehicle Profile,
history, and settings are secondary routes from the toolbar or relevant result.

## 9. App Modules

```mermaid
flowchart TD
    APP[App Root] --> GATE[Registration Gate]
    APP --> HOME[Vehicle Home Shell]
    GATE --> REGVM[Registration Coordinator]
    HOME --> SCANS[Scans Workspace]
    HOME --> TOOLS[Diagnostic Tools Workspace]

    REGVM --> SESSION[Adapter Session Manager]
    REGVM --> IDENTITY[Vehicle Identity Service]
    REGVM --> IDENTITYDATA[Local Identity and Profile Services]
    IDENTITYDATA -->|Optional| VPIC[VIN Lookup Provider]
    REGVM --> VSTORE[Vehicle Profile Store]

    SCANS --> QUICK[Quick Scan Coordinator]
    SCANS --> HEALTH[Health Scan Coordinator]
    TOOLS --> TOOLVM[Tool Feature Models]

    QUICK --> CAPS[Diagnostic Capability Services]
    HEALTH --> CAPS
    TOOLVM --> CAPS
    CAPS --> QUEUE[OBD Command Scheduler Actor]
    QUEUE --> ELM[ELM Command Client]
    ELM --> BLE[CoreBluetooth Adapter Client]

    CAPS --> KNOWLEDGE[Local Parsers and Bundled Catalogs]
    QUICK --> ASSESS[Local Assessment Engine]
    HEALTH --> ASSESS

    QUICK --> HSTORE[Assessment History Store]
    HEALTH --> HSTORE
    VSTORE --> SWIFT[SwiftData]
    HSTORE --> SWIFT

    MOCK[Scripted Adapter and Fixtures] -. implements .-> ELM
```

### Module responsibilities

| Module | Responsibility |
| --- | --- |
| `RegistrationGate` | Chooses registration or Vehicle Home from local profile state |
| `RegistrationCoordinator` | Drives adapter connection, VIN read, decode, confirmation, and save |
| `AdapterSessionManager` | Owns Bluetooth/ELM lifecycle and publishes connection quality |
| `OBDCommandScheduler` | Serializes commands and gives one feature an exclusive operation lease |
| `VehicleIdentityService` | Reads Mode 09 VIN, calibration IDs, and ECU names when supported |
| `OBDCapabilityDiscovery` | Determines supported modes and PIDs without assuming availability |
| `DTCService` | Reads and normalizes confirmed, pending, and permanent DTCs |
| `LiveDataService` | Polls selected Mode 01 PIDs and emits timestamped observations |
| `FreezeFrameService` | Reads supported Mode 02 snapshots and associates evidence cautiously |
| `ReadinessService` | Reads MIL state, DTC count, and monitor support/completion |
| `Mode06Service` | Reads self-test results while preserving raw identity and limits |
| `QuickScanCoordinator` | Collects one canonical diagnostic bundle from capability services |
| `HealthScanCoordinator` | Runs the profile-provided collection plan and processes local observations |
| Local identity and profile services | Preserve field provenance, normalize optional VIN lookup, and resolve eligibility from bundled data |
| Local diagnostic parsers | Normalize and enrich standard OBD responses with bundled versioned catalogs |
| Local assessment engine | Validate evidence and produce deterministic findings, status, and explanations |
| `VehicleProfileStore` | Persists one confirmed local profile and attribute provenance |
| `AssessmentHistoryStore` | Persists immutable final summaries, not raw telemetry |

## 10. Adapter Session and Concurrency

An ELM adapter is effectively a serial command channel. Multiple screens must
not poll it concurrently.

`OBDCommandScheduler` should be a Swift actor that:

* Allows only one command in flight
* Supports operation priority and cancellation
* Gives a tool or scan an exclusive lease for multi-command transactions
* Applies pacing and command-specific timeouts
* Records command latency and timeout counts without logging VIN or full payloads
* Stops background tool polling when its view disappears
* Rejects a second scan while another exclusive operation is active

The connection widget reflects `AdapterSessionManager` state only. It never
infers connection from a previous scan result. `Scan` actions remain disabled
until the user checks the connection and the session reaches `vehicleReady`.

## 11. OBD-first Registration Flow

```mermaid
stateDiagram-v2
    [*] --> NeedsAdapter
    NeedsAdapter --> Connecting
    Connecting --> ReadingIdentity: Vehicle session ready
    Connecting --> NeedsAdapter: Connection failed
    ReadingIdentity --> NeedsModelYear: OBD VIN available
    ReadingIdentity --> VINRecovery: OBD VIN unavailable
    VINRecovery --> NeedsModelYear: Manual VIN accepted
    NeedsModelYear --> ConfirmingProfile: Continue offline
    NeedsModelYear --> OptionalLookup: Confirm VIN and model year sharing
    OptionalLookup --> ConfirmingProfile: Partial or complete candidate
    OptionalLookup --> NeedsModelYear: Unavailable, retry or continue offline
    ConfirmingProfile --> NeedsModelYear: Change VIN or year
    ConfirmingProfile --> Saving: Confirm vehicle
    Saving --> Registered: Resolve local eligibility and save
```

### Confirmation behavior

Offline registration starts with the VIN and user-confirmed year. The bundled
Lexus catalog provides year-compatible NX and RX variants. The user confirms
make, model, and applicable trim or colour. Optional equipment fields remain
unknown when evidence is missing.

Optional lookup should distinguish confirmed fields, unknown values, and
inconsistent results. Preserve whether the VIN came from OBD or the user.
Treat changes to provider-sourced fields as user input. Changing identity
invalidates earlier diagnostic eligibility and any dependent catalog choices.

Recheck adapter readiness before saving. Resolve final eligibility from
confirmed identity and OBD capabilities and persist the vehicle in SwiftData.
Colour, mileage, and nickname do not affect eligibility.

## 12. Diagnostic Capability Layer

Each capability exposes typed observations and metadata rather than screen-ready
strings. Example:

```swift
protocol DTCReading {
    var confirmed: [DiagnosticTroubleCode] { get }
    var pending: [DiagnosticTroubleCode] { get }
    var permanent: [DiagnosticTroubleCode] { get }
}

struct Observation<Value: Codable & Sendable>: Codable, Sendable {
    let signal: SignalID
    let value: Value
    let unit: UnitID?
    let monotonicTimestamp: Duration
    let sourceECU: String?
    let quality: ObservationQuality
}
```

Initial capability-to-command mapping:

| Capability | Standard OBD source | MVP behavior |
| --- | --- | --- |
| VIN and ECU identity | Mode 09 | VIN required with recovery path; other identifiers best effort |
| DTCs | Modes 03, 07, and 0A | Group by confirmed, pending, and permanent |
| Live data | Mode 01 supported PIDs | User-selected values and short-lived graphs |
| Freeze frame | Mode 02 | Display available snapshot fields and limitations |
| Readiness | Mode 01 PID 01 | Show MIL, supported monitors, and completion state |
| ECU self-tests | Mode 06 | Interpret only known identity, scaling, units, and limit direction |

Unsupported responses are valid capability outcomes. Timeouts, malformed
responses, and disconnected sessions are typed operational failures.

## 13. Standalone Diagnostic Tools

Tools are delivered before intelligent scans because they validate the shared
transport, local parsing, versioned catalogs, and typed observations independently.

Recommended order:

1. Trouble Codes and Readiness
2. Freeze Frame
3. Live Data list and graphing
4. Known Mode 06 results

Every tool should work with a scripted adapter in Simulator and the real
adapter on-device. Decode freeze frame locally. Build the live-data manifest
from discovered vehicle PIDs and the bundled catalog, then sample with finite
decoder transforms and bounded graph buffers. Use bundled knowledge to enrich
DTCs and interpret applicable Mode 06 records. Preserve valid unrecognized
Mode 06 records as uninterpreted evidence.

## 14. Quick Scan Composition

Quick Scan is a stationary snapshot orchestrator:

```mermaid
flowchart LR
    START[Start Quick Scan] --> LEASE[Acquire adapter lease]
    LEASE --> SUPPORT[Refresh capabilities]
    SUPPORT --> DTC[Read DTC states]
    DTC --> READY[Read MIL and readiness]
    READY --> FF[Read available freeze frame]
    FF --> M6[Read known Mode 06 evidence]
    M6 --> SNAP[Capture live-data snapshot]
    SNAP --> BUNDLE[Canonical diagnostic bundle]
    BUNDLE --> ASSESS[Local findings and Quick Assessment]
    ASSESS --> STORE[Save immutable summary]
```

The coordinator calls the same services used by standalone tools. It adds
ordering, progress, cancellation, bundle validation, and local assessment.
Quick Scan does not display Health Scan category cards or a numerical score.

## 15. Health Scan Composition

Resolve an enabled diagnostic profile and its collection plan locally before
opening the scan. The 2020 Lexus NX 300 is the MVP pilot. The plan defines
required and optional signals, priorities, context coverage, duration limits,
rule-set version, and limitations. Validate the plan against discovered
capabilities and adapter throughput.

```mermaid
flowchart LR
    ELIG[Resolve profile and collection plan] --> LEASE[Acquire adapter lease]
    LEASE --> SAMPLE[Adaptive sampling]
    SAMPLE --> SESSION[Bounded in-memory session]
    SESSION --> CONTEXT[Operating context and rolling windows]
    CONTEXT --> FINDINGS[Rules and findings]
    FINDINGS --> COVERAGE{Coverage or time limit?}
    COVERAGE -->|continue| SAMPLE
    COVERAGE -->|finalize| RESULT[Health Assessment]
    RESULT --> STORE[Save immutable summary]
```

Validate observation order, sample quality, and context. Fold samples into
windows as they arrive. Clear raw data when the scan ends. On adapter loss,
record the interrupted interval and attempt bounded recovery. Produce
`Unable to assess` if the available evidence cannot support the assessment.

## 16. Local Persistence

SwiftData stores:

* One confirmed vehicle profile with attribute provenance
* Last-known diagnostic eligibility and profile version for display only
* Final Quick and Health Assessment summaries
* Findings, aggregated evidence, confidence, limitations, and next actions
* Minimal standalone-tool preferences such as selected live PIDs

SwiftData does not store continuous raw Health Scan telemetry. Cached eligibility
must be refreshed before Health Scan and cannot authorize a scan by itself.

---

# On-device Diagnostic Design

## 17. Local Services and Versioning

* The registration coordinator uses local identity normalization and profile
  resolution. An optional injected provider handles NHTSA lookups.
* The standard diagnostic capability service reads bounded ELM responses under
  the shared scheduler. Local parsers decode trouble-code groups, readiness,
  freeze-frame values, and Mode 06 records.
* The live-data service intersects reported PIDs with the bundled catalog,
  profile restrictions, and supported decoder transforms. It samples only
  signals in the resulting versioned manifest.
* Quick Scan validates a typed snapshot bundle. Health Scan classifies and
  accumulates typed observations in a bounded, in-memory session.
* The assessment engine preserves evidence, catalog and policy versions. An
  on-device explanation layer uses deterministic language for its outputs.

## 18. Bundled Catalogs

Package and validate the DTC knowledge, supported live-PID metadata, Mode 06
definitions, and diagnostic profile registry with the Swift app. Separate
stable IDs and schema versions from catalog or policy versions. Preserve known
fallback text for unknown DTCs. Profile-specific Mode 06 interpretations require
matching monitor, test, and unit/scaling identifiers. Unknown records retain
their identifiers and uninterpreted state.

Catalog and rule revisions ship with app updates. Preserve the versions used
by saved assessments so an update does not reinterpret previous findings.

The Python prototype in `backend/` records the earlier contract and parser
behavior. It is available for parity comparisons during development. Xcode
builds and app runs use the Swift implementation and bundled resources.

## 19. Optional vPIC Lookup

Default registration uses the bundled catalog and confirmed OBD identity.
When the user explicitly requests online enrichment, confirm that the VIN and
model year will be sent directly from the phone to NHTSA vPIC over HTTPS.

```text
GET https://vpic.nhtsa.dot.gov/api/vehicles/
    DecodeVinValuesExtended/{vin}?format=json&modelyear={year}
```

Normalize available fields and verify model year and VIN consistency. Treat
placeholders, incomplete coverage, and mismatched identity as uncertainty.
Provider failures and partial data leave offline registration available.
Use bounded request timeouts and keep the provider replaceable for fixtures.
Keep requests and responses containing VIN out of logs.

## 20. Diagnostic Profile Registry

Keep stable profile ID, lifecycle, version, normalized match criteria,
applicable capabilities, limitations, and collection and rule-set identifiers
in the bundled registry. The sole enabled MVP Health Scan profile is
`lexus-nx300-2020-na`. Match against confirmed make, model, year, available
powertrain evidence, adapter, and OBD capabilities. Missing required identity
or several matching profiles prevent Health Scan eligibility. The offline
registration form accepts an optional engine code so known powertrain details
can be confirmed without a VIN lookup. Persisted eligibility is for display
until the app resolves the current session again. Profile-specific standalone
tools require a current bundled profile version and a matching connected VIN.

Adding a pilot vehicle requires updated bundled profile and rule data,
fixtures, expert review, and physical validation.

## 21. Local Assessment Contracts

| Operation | Input | Result |
| --- | --- | --- |
| Resolve eligibility | Confirmed identity, discovered capabilities, and adapter metadata | Versioned profile match, supported workflows, and limitations |
| Parse standalone evidence | Bounded ELM responses and relevant catalog or profile | Typed evidence, metadata, and unsupported or malformed results |
| Assess Quick Scan | One canonical diagnostic bundle | Flat assessment with context, evidence, findings, confidence, and next action |
| Run Health Scan | Ordered observations and versioned collection plan | Progress, coverage, and a final evidence-linked assessment |

Internal schema versions stay with bundled data and persisted summaries.
Sequence numbers and monotonic timestamps distinguish stale, duplicate, and
out-of-order observations during an active Health Scan.

## 22. Failure Policy

| Failure | App behavior |
| --- | --- |
| Optional VIN lookup unavailable | Retain VIN and year and offer offline confirmation or retry |
| VIN lookup incomplete | Preserve sourced values and ask the user to confirm unknown fields |
| Diagnostic profile unavailable or ambiguous | Explain the limitation and withhold the pilot assessment |
| Unsupported OBD capability | Show unavailable evidence, lower assessment coverage where applicable |
| Malformed OBD response | Identify a response error and allow retry |
| Adapter disconnect | Record the observation gap and attempt bounded recovery |
| Insufficient evidence | Return `Unable to assess` with the limiting reason |
| Invalid local data | Surface a typed failure and withhold unsupported interpretations |

## 23. Privacy and Observability

* Keep raw diagnostic payloads, VIN, and session observations out of app logs.
* Restrict external communication to user-confirmed VIN lookup over HTTPS.
  Send VIN and model year only.
* Track catalog and rule versions, diagnostic timing, and classified failures
  locally for validation.
* Keep live buffers in memory. Store the confirmed vehicle and final, bounded
  assessment summaries in SwiftData.

---

# UX Design

## 24. UX Principles

* Registration explains why the adapter is required before asking for details.
* Connection state comes from the transport layer, never from optimistic UI.
* Unknown values remain visibly unknown and editable.
* Source and confirmation state support trust without overwhelming the default view.
* Tools answer specific technical questions. Scans explain the vehicle’s observed condition.
* Missing capability is not presented as a vehicle defect.
* Every lookup, local processing, or transport failure names the failed operation and recovery.
* Health language is limited to OBD-accessible systems.

## 25. Registration Experience

### Screen A: Connect scanner

Shows adapter setup instructions, Bluetooth state, live search status, and one
primary `Check connection` action. `Continue` is disabled until the state is
`vehicleReady`.

Status progression:

```text
[ ] Bluetooth available
[ ] Veepeak adapter found
[ ] Adapter connected
[ ] Vehicle communication established
```

### Screen B: Read vehicle identity

Shows actual VIN retrieval progress and asks the user for model year. If VIN
is unavailable, offer manual recovery while the adapter session is ready.
Let the user continue offline or explicitly confirm an NHTSA lookup.

### Screen C: Confirm vehicle

Display the offline or lookup candidate with missing and uncertain values
highlighted. Let the user confirm model and applicable catalog choices.
Nickname and exterior colour are user-confirmed.

The final action is `Register vehicle`. It saves only after required fields are
valid and profile eligibility has been resolved.

## 26. Vehicle Home and Workspaces

The existing vehicle image card remains the visual anchor. It displays custom
name, year/make/model, selected colour artwork or fallback, and basic confirmed
identity. An `Edit` route exposes provenance and uncertain fields.

Below it:

### Scans workspace

* Quick Scan card with stationary requirement and expected duration
* Health Scan card with eligibility, expected duration, and pilot limitations
* Latest assessment summary and history route
* Disabled state explaining missing adapter connectivity or profile eligibility

### Diagnostic Tools workspace

* Trouble Codes
* Live Data
* Freeze Frame
* Emissions Readiness
* ECU Self-Tests / Mode 06

Each tool shows availability after capability discovery. Unsupported tools stay
visible with an explanation rather than disappearing.

## 27. Diagnostic Tool Screens

### Trouble Codes

Groups confirmed, pending, and permanent codes. Each row shows code, validated
description when available, MIL relationship, and evidence limitations. No
`Clear Codes` action is included in this MVP.

### Live Data

Starts with a searchable supported-PID list. The user selects a small number of
signals for current values and short-lived graphs. Leaving the screen stops
polling and clears raw graph buffers unless the user is in an active Health Scan.

### Freeze Frame

Shows the snapshot captured by the ECU, the associated code only when the ECU
relationship is known, units, and unavailable fields. It does not imply that the
snapshot describes current conditions.

### Emissions Readiness

Separates supported-ready, supported-not-ready, and unsupported monitors. It
explains that readiness is not a complete mechanical-health result.

### ECU Self-Tests / Mode 06

Shows only tests whose identity, scaling, units, and limit direction are known.
Unknown tests can be counted as uninterpreted evidence but should not receive a
consumer diagnosis.

## 28. Scan Process and Results

Quick Scan progress should reflect composed tool operations, for example:

```text
[check] Adapter connected
[check] Trouble codes retrieved
[check] Emissions readiness retrieved
[warn ] Freeze frame unavailable
[work ] Capturing live-data snapshot
[     ] Preparing assessment
```

Health Scan progress focuses on detected operating condition and useful
coverage rather than a fixed to-do list:

```text
Detected condition: Warm idle
Connection quality: Stable
Session coverage: 3 of 5 categories assessable
Current limitation: Cruise context not yet observed
```

Quick results use a flat assessment. Health results use the five category
statuses defined in the brief, an overall status, separate confidence, findings,
limitations, and next action. Numerical health scores remain deferred.

---

# Delivery Plan

## 29. Milestones

### Milestones 1-3: Existing frontend and transport baseline

Status: implemented and refactored behind the shared session, scheduler, and
diagnostic capability boundaries. Continued physical-hardware validation is
required.

Keep the working BLE/ELM transport, parsers, mock path, persistence, design
system, and vehicle card. Refactor them behind the new contracts as later slices
land.

### Milestone 4: Identity and diagnostic contracts

The Python prototype established vehicle identity, provenance, eligibility,
knowledge catalogs, a vPIC adapter, and seeded fixtures. These contracts and
behavior were starting points for the Swift migration in Milestone 7.

### Milestone 5: OBD-gated registration

The initial slice established the registration gate, Mode 09 VIN and ECU
identity retrieval, user-confirmed model year, and a locally saved profile.
The Milestone 7 migration keeps this flow and adds offline confirmation and
optional direct vPIC lookup. Physical validation remains open for additional
ECU response formats.

Exit criterion where registration is concerned: a fresh install requires a
real or explicitly scripted adapter to reach `vehicleReady`. The user can
confirm the vehicle and reach Vehicle Home without internet access.

### Milestone 6: Shared diagnostics and two-workspace home

The initial slice introduced the `Scans` and `Diagnostic Tools` workspaces,
the serialized scheduler and operation leases, and standalone DTC and readiness
screens. Milestone 7 moved their interpretation and knowledge into Swift.

Exit criterion: DTC and readiness tools retrieve and display data independently
through the shared capability services.

### Milestone 7: Remaining read-only tools and on-device migration

* Retrieve and present freeze-frame data and the associated DTC locally.
* Build a live-data manifest from discovered supported PIDs and bundled
  versioned catalog entries. Keep graph samples bounded and local.
* Interpret known Mode 06 records with the bundled profile-scoped catalog.
  Preserve unknown records as uninterpreted.
* Resolve diagnostic eligibility locally. Verify offline registration and
  all five tools from Simulator with no CarPal service running.
* Verify scheduler serialization, rapid tool switching, and cancellation.
  Repeat on physical Veepeak/NX hardware as part of hardware validation.

Exit criterion: standalone tools and registration run without a CarPal service.
Each tool uses the shared capability service that later scan workflows compose.
Simulator evidence is separate from physical adapter validation.

### Milestone 8: Quick Scan orchestration

See the [Milestone 8 implementation and acceptance plan](Milestone8_Quick_Assessment.md)
for the evidence policy, persistence contract, and simulator scenarios.

* Replace the legacy fixed-data scan with composition over capability services.
* Build and validate the canonical Quick Scan bundle.
* Implement local evidence correlation and flat Quick Assessment policy.
* Store immutable final summaries locally.
* Remove superseded on-device scoring and unreachable scan code.

Exit criterion: Quick Scan retrieves the same evidence visible in standalone
tools and returns an evidence-linked assessment without numerical scoring.

### Milestone 9: Health Scan pilot

* Finalize the NX 300 collection plan and rule-set fixtures.
* Implement a bounded in-memory Health session with local finalization.
* Implement adaptive polling, observation ordering, and bounded adapter recovery.
* Implement operating-condition classification and rolling windows.
* Produce category statuses, overall status, confidence, and limitations.
* Validate completion by coverage or maximum duration.

Exit criterion: repeated pilot sessions on the 2020 Lexus NX 300 complete or
truthfully return `Unable to assess`, with every finding linked to evidence and
policy versions.

### Milestone 10: Explanation and MVP validation

* Add and validate deterministic explanation over evidence-linked findings.
* Run simulator fixtures for healthy, DTC, incomplete, cancelled, and
  interrupted adapter sessions.
* Run repeated real adapter/vehicle sessions.
* Complete accessibility, privacy, and non-technical decision-clarity reviews.
* Remove obsolete code, tests, catalog assumptions, and assets.

## 30. Testing Strategy

### Unit and integration checks

* Cover adapter readiness gates, Mode 09 multi-frame VIN parsing, manual VIN
  provenance, and vehicle confirmation. Verify that a declined lookup creates
  no provider request.
* Stub optional lookup for success, missing fields, mismatched VIN or year,
  and timeout. Verify continued offline registration after failure.
* Verify local profile matching for exact, ambiguous, limited, and unsupported
  identities. Verify that the correct JSON resources ship inside the app.
* Check DTC groups and knowledge lookups, readiness states, freeze-frame
  readings, PID transform and graph limits, and known and unknown Mode 06
  cases. Exercise the shared capability service with raw scripted responses.
* Verify scheduler serialization, live sampling cancellation, unsupported
  capabilities, malformed evidence, and transport failures.
* Cover Quick Scan canonical evidence and Health Scan sequencing, rolling
  windows, bounded memory, cancellation, finalization, and local persistence
  when the corresponding milestone lands.

### Simulator acceptance

1. Launch a fresh simulator app with the scripted adapter and no CarPal process
   listening. Perform the default offline registration from Mode 09 VIN
   through year, catalog confirmation, and local save. Relaunch and verify
   the persisted vehicle.
2. Launch the scripted fixtures for Trouble Codes, Readiness, Freeze Frame,
   Live Data, and ECU Self-Tests. Verify that each tool displays its independent
   result. Inspect local parser and capability tests if a UI fixture supplies
   prebuilt evidence.
3. Switch between tools and cancel live data. Confirm one command at a time
   and that live polling stops.
4. Exercise optional lookup separately with a deterministic session fixture.
   Verify that its network failure does not block the catalog path.
5. Capture suite results and representative simulator screenshots. Record live
   adapter outcomes separately.

### Hardware validation

Run repeated tests with the Veepeak OBDCheck BLE and 2020 Lexus NX 300:

* Cold discovery and first registration
* Mode 09 VIN consistency across sessions
* Reconnect after app relaunch and adapter loss
* Ignition-on/engine-off and warm-engine contexts
* DTC, readiness, freeze frame, live data, and Mode 06 support behavior
* Tool cancellation and switching without command overlap
* Quick Scan repeatability
* Health Scan throughput, context coverage, and adapter interruptions

Record command latency, timeout rate, unsupported responses, session completion,
coverage, and whether user recovery guidance resolves each failure.

## 31. MVP Completion Criteria

* A user can register after a ready adapter session and an OBD VIN read or a
  manual VIN recovery. Offline catalog confirmation is sufficient to finish.
* Optional VIN lookup requires explicit confirmation. Partial data remains
  source-attributed and usable through offline confirmation.
* The confirmed vehicle is saved locally and shown on Vehicle Home.
* The five read-only tools are independently usable through shared capabilities
  with no CarPal server.
* Quick Scan composes those capabilities and shows a flat, evidence-linked
  assessment without numerical health scoring.
* The bundled profile registry enables Health Scan only for the 2020 Lexus
  NX 300 pilot. Health Scan processes bounded observations locally and returns
  category and overall statuses, confidence, limitations, and next action.
* Operational failures and insufficient evidence are distinguishable from
  vehicle findings. VIN and raw telemetry stay out of logs.
* Scripted and physical hardware paths are repeatable. Physical observations
  and usability evidence support the MVP completion decision.

## 32. External Reference

The optional direct VIN lookup uses the official NHTSA vPIC Vehicle API:

* <https://vpic.nhtsa.dot.gov/api/Home/Index>

The integration must remain behind a provider interface because vPIC applies
traffic controls, can be unavailable for maintenance, and may return limited
data for vehicles not intended for U.S. sale or import.
