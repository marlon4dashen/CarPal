# M2.6 · Engineering and QA handoff

Design only. This document describes how to test the future build. Prototype results cannot close production QA.

## Measurement contract

Reuse the local weekly anchor and two consecutive 30-day windows from DrivingInsights.swift. Use calendar arithmetic and half-open intervals. For a given vehicle include completed Driver trips in the selected window. Exclude Passenger, transit, unconfirmed, preview and simulated records from real totals. Rerun after a role correction. Never mix vehicle identities. GPS affects map placement only.

For each metric require at least 5 qualifying drives and 100 monitored km in **each** window. Require positive distance and at least 90% eligible time per drive for that metric. These are initial product safeguards to validate in field trials, not safety standards. Provide a learning state separately per metric.

- Integrate mean endpoint speed times elapsed hours **inside** the accepted standard intervals of DrivingHabits.observe. Skip gaps, interruptions, invalid values and preview thresholds. Count continuous events once. Existing whole-trip distance includes other intervals.
- For stopped time use valid speed and engine readings between first and last movement. Sum time at zero speed with the engine running, including traffic stops. Exclude initial warm-up and terminal parking. Use distance from the same eligible intervals. Keep this separate from the duration threshold for a long-stop event.
- Pool numerators and monitored kilometres across eligible drives before dividing. Round only for display. Use relative change only with a positive baseline. For zero baseline show absolute values. Avoid attributing changes to driver skill, safety, or cause.
- Store compact per-trip aggregates locally for future trips. Only replay old trips from intact full-resolution samples with reliable continuity. Omit unsupported history. Do not request new permissions, speed-limit services or cloud access.

## Required build checks beyond the interaction table

| Fixture | Expected |
|---|---|
| Five drives of 10, 10, 10, 10 and 60 monitored km with one slowdown each | 5 per 100 km. Never average the individual rates. |
| 100 eligible km and 10 km outside accepted intervals | Excluded distance never dilutes the rate. |
| Either window has 4 drives, 99 km or a drive falls below 90% coverage leaving only four | Learning for that metric. No invented zeros. |
| Five qualifying drives in each window, prior count zero | No percentage or division error. |
| Missing engine readings but complete speed readings | Stopped time unavailable, speed comparisons still eligible. |
| Remove route, change driver to passenger, switch vehicles, toggle preview | Removing GPS preserves rates. Role correction excludes the drive. Vehicles stay separate. Preview never affects totals. |
| Midnight at week boundary, daylight saving change, repeated refresh | No double counting, stable results for the same snapshot. |

Repeat the PM table on simulator and phone with the same seed. Attach screenshots, action sequences, measured values and revision per row. UX compares layout, state transitions, text wrapping and dismissal. Include light and dark themes, larger text and VoiceOver. Report blocked rows explicitly.
