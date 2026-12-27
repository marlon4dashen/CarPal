# M2.6.3 · Driving patterns

[Open the interactive prototype](index.html) · PM acceptance v1

Review one saved Driver trip in Trip report → Habits. Keep the summary compact so the existing habits and warnings stay accessible. These observations describe the recording only. They cannot explain why the car stopped or identify traffic, road type or activity before recording. All interactions are read-only.

| ID | Start and ordered actions | Expected result and verification |
|---|---|---|
| P1 | Reset. Open the 20 min Driver trip from Trip History. Find Driving patterns on Habits, expand it, collapse and reopen it. | A compact disclosure opens in place with >60–90 km/h selected and one provisional fuel qualifier. Existing trip data, alerts and role stay unchanged. |
| P2 | Select Stopped, then each moving band in ascending order. | Each selection identifies its own time and distance. Stopped rounds to 4 min. Moving bands show 4, 6, 5 and 1 min over 1, 3.9, 5.5 and 1.6 km respectively. Moving time rounds to 16 min over 12 km. Verify exact accounting before rounding. 238 s stopped + 956 s moving + 6 s unclassified = 1,200 s. Positive speeds through 30, over 30 through 60, over 60 through 90 and over 90 km/h never overlap. |
| P3 | Compare a moving band with Stopped. | Show fuel efficiency only with at least 1 km of paired moving fuel and distance. No L/100 km for stops. The full moving fixture yields 10 L/100 km from 1.20 L over 12 km. Check the aggregate by totals, without averaging band rates. |
| P4 | Inspect waiting within the expanded section. | Three recorded stops include a longest wait of 2 min. The engine ran for 3 min and recorded zero RPM for 1 min. Engine running, zero RPM and unknown engine state sum to stopped time. No attribution to traffic or predeparture waiting. |
| P5 | Choose Gaps. Reopen the disclosure if needed and inspect incomplete bands and waiting. | The default is >30–60 km/h. 2 min are unclassified. The 3 stopped minutes split evenly between running, zero RPM and unknown. Missing RPM cannot imply engine off. Missing paired fuel cannot imply zero consumption. Keep supported readings visible. |
| P6 | Choose the older trip. Inspect Driving patterns. | Missing saved evidence has an explicit explanation. No stale totals, invented stops or zero-filled bands. |
| P7 | Return to the complete trip. Open each feature’s information button, read and dismiss. | Help explains calculation and coverage on demand. Each control has a specific accessible name and at least a 44-point target. Dismissal preserves selection and position. |
| P8 | Switch to light appearance. Change selection, then reset. | Selection remains distinguishable in light appearance. Reset restores the original Trip History and appearance. Reopening the trip starts collapsed. |

Production checks include exact boundary samples, interrupted recordings, thinned history, unsupported fuel, non-driver roles, VoiceOver, large text and compact devices. Confirm no changes to stored reports, existing event counts or whole-trip fuel.

## PM walkthrough · Chrome at 390 × 844

Reviewed index.html SHA-256 `c4d9304789846b93ef4d82304ef7de329122bf11a6451bf6b296f8d33755c432`.

| IDs | Prototype verdict | Observed interaction |
|---|---|---|
| P1–P2 | Pass | Opened the Driver trip, expanded, collapsed and reopened Driving patterns. Verified the initial >60–90 km/h selection and a single provisional qualifier, then selected all five bars. Times and distances matched the fixture, with 6 s unclassified shown separately. |
| P3 | Pass | Stopped showed 0 km and no rate. Moving estimates were 15.0, 10.0, 9.0 and 10.3 L/100 km. The moving summary showed ≈ 10.0 L/100 km with a provisional label. |
| P4 | Pass | Three stops, longest 2 min. Running, zero RPM and unknown rounded to 3, 1 and 0 min. |
| P5 | Pass | Gaps opened at >30–60 km/h and showed 2 min unclassified, two stops and 1 min per engine state. The first moving band suppressed the rate because only 0.50 of 1.00 km had paired readings. The second and fourth showed unavailable fuel. |
| P6 | Pass | Older replaced the breakdown with a missing evidence explanation. |
| P7 | Pass | Opened About driving patterns from the highest band. The target measured 44 × 44 CSS pixels. Done restored the same selected result and report text. Verify precise scroll retention natively. |
| P8 | Pass | Switched to light mode and selected the first moving band. Reset restored the original Trip History text and light-mode option. |

These checks exercise simulated interactions. Exact elapsed seconds and paired litres are fixture inputs to verify against native calculations.
