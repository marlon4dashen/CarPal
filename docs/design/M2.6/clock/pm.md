# M2.6.1 · Trip clock · PM acceptance v1

[Collection plan E10](../trip-evidence.md) · [Executable example](example.py)

Preserve the device’s local time at each recorded trip boundary so later comparisons can use the original context. Device settings cannot establish physical location. Keep the signed UTC offset in seconds and the zone identifier when available. A single trip-wide offset loses information during travel or daylight saving changes.

| ID | Starting data | Ordered actions | Expected result and QA evidence |
|---|---|---|---|
| E10a | New trip crossing zones | 1. Record departure. 2. Change zone and record arrival. 3. Save. 4. Switch to a third zone and reload. | Compare both saved boundaries before and after reload. Each retains its own original zone and offset. Absolute timestamps and elapsed time stay unchanged. |
| E10b | One zone during the autumn clock change | 1. Record departure before the clock moves back. 2. End after the change. 3. Reload. | Inspect the saved pair. The zone stays the same and the arrival offset is 3,600 seconds lower. Duration follows the absolute timestamps. |
| E10c | Completed legacy payload without clock evidence | 1. Load in a known zone. 2. Change zone. 3. Reopen. | Inspect both decoded values and original payload. Both offsets and identifiers remain unknown. Opening the trip leaves the stored record unchanged. |

Use the recorded start and end instants. Never infer missing historical zones from the settings at review time. Verify through synthetic payloads and test output. Visual checks are inapplicable because this change adds no screen, copy, permissions or controls.

## PM prototype review

Run `python3 example.py Asia/Tokyo` then `python3 example.py Pacific/Honolulu` here. Each launch resets the fixture. Both instants fall on 2025-11-02 UTC, at 05:30 and 06:30. PM inspected the decoded identifiers and offsets under both settings.

| ID | PM verdict | Observed in both runs |
|---|---|---|
| E10a | Pass | America/Toronto −14400 → America/Chicago −18000 |
| E10b | Pass | America/Toronto −14400 → America/Toronto −18000 |
| E10c | Pass | Absent clock decoded as None |

The example isolates clock evidence. Native QA must additionally check the original trip timestamps, elapsed time (3,600 seconds for these observations) and unchanged legacy storage.

## Native review · DD1 / AC1

The existing Trip payload supports optional versioned evidence. Capture device settings on candidate receipt and keep separate readings for adapter, phone and the first stationary fix. Select the reading that matches the existing end time. No extra polling, route collection or clock inference. A delayed device zone update can differ from physical location.

The Swift and test diff against e9b3f09 has SHA-256 e840f093363bf12ab3d416a0f71d7efebb0b56db2971a78b632507e60c3e65cb. Run the CarPal scheme on iPhone 17 Pro Simulator. Full run Test-CarPal-2026.12.22_23-33-03--0500 passed with no failures or skips. Independent QA replayed the same binaries with TZ set to Asia/Tokyo and Pacific/Honolulu in separate test launches. This exercises separate processes without changing system settings.

| ID | Native test and observed result | QA | UX vs prototype |
|---|---|---|---|
| E10a | TripTests.savedClock Chicago retained both identifiers and offsets, both instants and 3,600 s. PhoneTripTests.delayedStopClock kept Chicago at 10 s through recovery and GMT confirmation at 31 s. | Pass | Pass |
| E10b | TripTests.savedClock Toronto retained one identifier, offsets differing by 3,600 s and 3,600 s elapsed. | Pass | Pass |
| E10c | TripTests.legacyClockRemainsUnknown reopened twice without clock data or payload changes. | Pass | Pass |

No pages or presentations changed. Visual comparison is inapplicable. This review covers E10 only.

PM accepted all three rows. ClockQATokyo and ClockQAHonolulu each passed 32 tests on iOS 26.5 using the same binaries. Legacy fixtures were recreated per process. No physical time-zone crossing was tested.
