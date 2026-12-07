# Milestone 8 implementation and acceptance plan

Product baseline is the [Project Brief](../PROJECT_BRIEF.md), Git blob
`8f0d556840c2`. The [Implementation Plan](Implementation.md), Git blob
`03e2c9135f09`, defines the on-device capability architecture. This plan
specifies the Quick Assessment slice and its verification gates.

## User flow

On Vehicle Home, show Quick Scan alongside the standalone diagnostic tools.
An explicitly unsupported vehicle remains ineligible. A scan requires a
ready adapter session and a stationary vehicle. The start screen tells the
driver to park safely before starting and to keep the vehicle stationary until
the scan ends. Display progress for vehicle checks, evidence collection,
assessment, and local save. Progress reflects actual work.

Show a single Quick Assessment with the overall status, confidence band,
observed engine context, evidence-linked findings, coverage limitations, and a
next action. Use `No issue detected` for a clean snapshot, `Attention` or
`Service soon` for supported findings, and `Unable to assess` when the minimum
evidence is missing or unreliable. Keep Health Scan category cards and numeric
health scores outside the Quick Assessment. Include a scope statement about
OBD-accessible powertrain and emissions systems.

## Collection and capability boundaries

1. Use the existing adapter session manager and respect its ready state. Reuse
   an already prepared connection. An adapter failure offers a retry.
2. Hold one exclusive scheduler operation while collecting Quick Scan vehicle
   evidence. Factor readers so the standalone tool obtains its own lease and
   the scan can call the same operation with its already-held
   `OBDCommandSession`. Calling a second lease-taking wrapper from inside the
   scan lease would deadlock. Keep command execution serial and capture any
   applicable profile context for the duration of the operation.
3. Refresh the existing supported-PID manifest. Read the vehicle-speed signal
   first through its existing live decoder. A valid zero-speed reading permits
   collection. An observed positive speed stops the scan and prompts a parked
   retry. If there is no trustworthy speed reading, explain that stationary
   operation could not be verified. Recheck speed before completing the
   snapshot. Samples represent discrete observations and do not guarantee that
   the vehicle stayed still between them.
4. Read confirmed, pending, and permanent trouble codes, MIL and readiness,
   applicable freeze-frame data, and interpretable Mode 06 evidence through
   their shared capabilities. Read a finite snapshot of supported live
   signals through the same manifest and decoders used by Live Data. Retain
   typed group evidence and distinguish unsupported, unreadable, and
   successfully read groups. A missing response cannot by itself establish
   that a code group was clear. Attach freeze-frame context only when its
   reported DTC matches the finding.
5. A profile-scoped read uses a currently enabled bundled profile version
   matched to the connected vehicle. Withhold profile-specific interpretation
   when that match is unavailable. An observed connected VIN mismatch prevents
   associating the result with the saved vehicle. Keep VIN and raw responses
   out of summary history and logs.
6. Check cancellation before and between commands and before publishing or
   saving a result. On cancellation while a live transport command is
   outstanding, clear it through the adapter session manager so the scheduler
   can release the operation. A cancelled scan saves nothing. An unexpected
   connection interruption can display a retryable failure or an explicit
   unable-to-assess result. It must never publish a clean assessment.

The capability collector produces a typed, transient evidence bundle. It
contains the decoded DTC groups and their coverage, readiness and MIL,
freeze-frame and Mode 06 results, sampled values with identity and units,
stationary evidence, and collection limitations. The assessment policy
accepts only that bundle and produces the immutable presentation result.
The coordinator orders collection, reports progress, and handles cancellation.
The workflow requires no service or network.

## Deterministic assessment policy

- Classify the current context from observed speed, RPM, and available
  temperature. Report `Engine off`, `Warm-up`, `Warm idle`, or `Unknown`.
  A temperature or idle-range boundary is a context convention only. Isolated
  sensor values do not establish a fault or a safe operating condition.
- Require a stable stationary snapshot, sufficient running-engine context,
  a trustworthy confirmed DTC read or equivalent explicit ECU confirmation,
  and valid readiness/MIL evidence before saying `No issue detected`.
  Missing optional evidence lowers confidence and appears as a limitation.
  Insufficient critical evidence yields `Unable to assess` absent a definite
  ECU finding. Engine-off results can surface codes with appropriate limits.
- Treat a confirmed DTC or MIL command as ECU evidence and advise diagnostic
  inspection when current evidence warrants it. Group matching code strings
  across confirmed, pending, permanent, and freeze-frame observations so one
  code produces one finding. Interpret pending and permanent-only codes
  conservatively. A permanent-only record describes history or a retained ECU
  record and does not establish a current failure by itself.
- Treat an applicable, fully interpreted Mode 06 failure as evidence with its
  observed value and known limits. Leave unknown Mode 06 results uninterpreted.
  Treat incomplete readiness as a coverage limitation. Readiness and MIL
  represent separate ECU observations. Reference
  [EPA onboard diagnostic check guidance](https://nepis.epa.gov/Exe/ZyPURL.cgi?Dockey=P1002KRN.TXT).
- A status and next action must follow from the displayed evidence. Keep tone
  proportional and preserve positive evidence when optional evidence is
  missing. Avoid urgent action or guessed parts from a code or isolated value
  without a validated model-specific safety rule. This slice introduces no
  such rule. Give the user an actionable recovery step if evidence is weak.

The assessment stores the version of the applied policy, the date, vehicle
identity reference, result status, confidence, context, findings, supporting
evidence, limitations, and action. Inputs are rejected or treated as
unavailable if they do not match the expected signal identity, units, or
finite decoded values.

## SwiftData compatibility

Keep the existing history entity and persisted status/action values readable.
Add optional fields or an optional versioned summary payload using an additive
SwiftData schema change. New Quick Assessments leave the legacy score unset.
Old rows remain viewable with their original date, summary and findings.
Never infer Quick Assessment confidence or context from a legacy score.
Remove score-based logic from new scan execution.

Save a finished summary under one stable result ID before navigating to its
detail screen. Saving after a retry must never create a duplicate or overwrite
an existing summary. If persistence fails, present retry and retain the
finished summary in memory until the user saves it or leaves the result.

## Black-box verification

| Scenario | Expected observable result |
| --- | --- |
| Fresh offline registration and Quick Scan with a clean scripted vehicle | Register through the existing adapter and confirmation flow. A stationary running-engine snapshot shows `No issue detected`, confidence, context, scope, and an actionable result without a numeric score. |
| Confirmed and pending fault scenario | Matching states for a repeated code render one finding with traceable ECU evidence. Confirmed codes and MIL are distinguished from pending or permanent-only records. Only the matching freeze frame can support the finding. |
| Missing critical evidence, incomplete readiness, unknown Mode 06 | Missing critical data yields `Unable to assess` in an otherwise clean snapshot. Incomplete monitors and uninterpreted tests appear as limitations. A known attributable ECU finding survives missing optional inputs. |
| Engine off, warm-up, warm idle, or missing context | Context reflects observed readings. Insufficient context never produces a clean result. |
| Moving vehicle or unavailable speed | The scan cannot proceed as a stationary scan. Show a clear reason and suitable parked retry guidance. A positive speed at the final check prevents normal completion. |
| Cancellation, connection interruption, and retry | Cancellation produces no history row. A disconnect during reading never produces clean. Reconnecting and retrying starts a fresh operation. Subsequent independent diagnostic tool reads still work. |
| Save and relaunch | The completed Quick Assessment appears once in history with stable findings, evidence, and limitations after relaunch. Open a seeded legacy row and confirm it is still readable. |
| Legacy route and unsupported vehicle | Vehicle Home opens Quick Scan, no longer runs the numeric scoring engine, and still blocks an explicitly unsupported registered setup. |
| Standalone parity | With identical raw fixtures, the same DTC and MIL data, freeze-frame association, live values, and Mode 06 classifications appear in the Quick Scan evidence and independent capability results. |

Run policy tests and a production-capability integration test using raw ELM
fixtures. Exercise operation exclusivity with a competing diagnostic read.
Run the CarPal test scheme on iPhone 17 Pro Simulator. Verify representative
screens in the running app by driving the normal UI where tooling permits.
If debug launch arguments enter a workflow, record the exact argument,
whether it used canned reports or raw ELM fixtures, and which app steps were
performed. Capture progress, assessment and history screenshots, plus an
`Unable to assess` or fault result. Distinguish simulator UI verification,
raw-ELM integration coverage, and physical Veepeak/NX validation in the
milestone evidence. A hardware run remains a separate gate.
