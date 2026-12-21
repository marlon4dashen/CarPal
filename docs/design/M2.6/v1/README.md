# M2.6 · Driving Intelligence · Design and AC v1

[Open the offline prototype](index.html) in a browser. Choose Driving insights, switch metrics, then View drive. Use Scenario for edge cases and Reset to restart. [Engineering checks](QA.md).

An everyday driver looking at a bigger weekly count needs to know whether they drove differently or simply drove farther. Add a personal comparison to Trip History → Driving insights. Keep weekly counts and urgent warnings intact. Leave Garage alone.

## Product decision

[Geotab’s benchmarking study](https://www.geotab.com/white-paper/performance-benchmarking/) uses events per 100 km to compare different driving distances. [Aviva Journey](https://www.aviva.ca/en/journey/) lets users distinguish driver and passenger trips. CarPal can combine these ideas locally with its existing trip roles. Neither source validates CarPal’s thresholds.

| Priority | Opportunity and value | Caveat and cheapest check |
|---|---|---|
| 1 | Compare personal rates and open a real example. Broad reach among drivers with sufficient speed data, modest work. | Traffic mix can explain change. Replay identical rates at double distance and require the same verdict. |
| 2 | Surface time spent stopped in traffic to help compare departure times. Reuse engine readings without GPS. | Engine shutdown or missing readings can hide stops. Replay a start-stop trace. |
| 3 | Automatically group repeat commutes so drivers need no manual filters. | Route matching needs sensitive location data and sufficient repeats. Test synthetic parallel streets before pursuing. |
| 4 | Suppress repetitive coaching when nothing changed. Low effort. | Users may miss reassurance. Compare a quiet result with repeated tips in five walkthroughs. |

Pilot with five drivers. Ask each to explain the direction of change and open a supporting trip unaided. Revise if fewer than four succeed or anyone treats an observation as a safety verdict. Defer scoring, speeding, phone distraction and cornering. Current data cannot reliably establish those judgments.

## Proposed measurement contract

Refresh weekly. Compare the last 30 complete local days against the previous 30 at the same cutoff. Include distinct finished Driver trips for one vehicle with measured speed. Exclude previews, duplicate trips, unconfirmed roles, passengers and transit. Separate simulated records. Require at least five eligible drives and 100 monitored km per period for each metric. Apply the architecture coverage gate independently. Without sufficient matching data show progress and suppress the comparison.

Use total eligible events or stopped minutes × 100 / total matching monitored km. Use standard event rules. For stopped time require zero speed and engine running between first and last movement, including traffic lights. Exclude warm-up and parking. This differs from counting long stops. GPS is optional. Never bridge interruptions. Suppress percentage change from a zero baseline. Show observed rates only when one trip dominates a change or the direction reverses after removing the largest contributor. Treat coaching as a hypothesis and avoid assigning fault.

## Prototype verification

All figures are simulated. Current period Dec 1–30 has 10 drives over 200 km. Prior period Nov 1–30 has 8 drives over 200 km. Both are illustrative periods. Reset before each independent case. The scenario controls are test fixtures. Production QA seeds the same conditions through test data. No action here changes saved trips.

| ID | Start and ordered actions | Observable outcome | Mock state and verification |
|---|---|---|---|
| AC-01 | Standard → Trip history → Driving insights | Slowdowns fall from 6 to 4 per 100 km. | Overview · verify 12 prior and 8 current events against distances. |
| AC-02 | Overview → Acceleration | 3 current vs 2 prior per 100 km. | Acceleration · verify 6 vs 4 events, same periods. |
| AC-03 | Overview → Stops | Both periods show 10 stopped minutes per 100 km. No improvement claim. | Stops · verify 20 minutes each and correct units. |
| AC-04 | Overview → ⓘ → dismiss | Help explains comparison. Dismissal keeps the selected result. | Help · capture before, open and after. |
| AC-05 | Overview → View drive → Back | Dec 30 example opens. Return restores the comparison. | Drive · check date and selected metric on return. |
| AC-06 | Select Learning | 3 drives over 60 km. Progress replaces the comparison. | Learning · verify no unsupported verdict. |
| AC-07 | Select No GPS → View drive | Rates remain available. The example has no fabricated pin. | Missing location · compare with AC-01 and inspect trip. |
| AC-08 | Select Passenger | Extra passenger ride contributes nothing to driver totals. | Passenger · compare displayed rates with Standard and verify excluded ride ID in QA fixture. |
| AC-09 | Select Error → retry | Failed load offers recovery. Retry returns one valid result. | Error · capture failure and recovery, verify totals. |
| AC-10 | Overview → change theme | Same data remains legible in the other theme. | Theme · compare full screens at compact and regular widths. |
| AC-11 | Change scenario → Reset | Return to Trip history. Reopening restores Standard. | Reset · replay AC-01. |
| AC-12 | Use keyboard to reach Driving insights and activate a metric | Focus is visible, controls have names and selection is apparent. | Accessibility · record focus and activation. Repeat with VoiceOver on device. |

Capture each row against the same prototype revision. Production QA must attach separate build evidence and UX comparison per ID. Also replay zero baseline, insufficient engine data, isolated spikes, repeated identical refreshes and mixed vehicles before release.


## Design verification v1

PM and UX reviewed the simulated workflow in Chrome 159. Architecture reviewed feasibility. Product owner review and production QA remain open. To replay with Node 22 and playwright-core 1.66.1 available, create an actual directory beside check.cjs and run node check.cjs. Set CHROME_PATH outside macOS.

| ID | Prototype evidence | PM | UX | Native QA / build |
|---|---|---|---|---|
| AC-01 | [01](evidence/01.png) | Pass | Pass | Untested |
| AC-02 | [02](evidence/02.png) | Pass | Pass | Untested |
| AC-03 | [03](evidence/03.png) | Pass | Pass | Untested |
| AC-04 | [04](evidence/04.png) [04back](evidence/04back.png) | Pass | Pass | Untested |
| AC-05 | [05](evidence/05.png) [05back](evidence/05back.png) | Pass | Pass | Untested |
| AC-06 | [06](evidence/06.png) | Pass | Pass | Untested |
| AC-07 | [07](evidence/07.png) [07a](evidence/07a.png) | Pass | Pass | Untested |
| AC-08 | [08](evidence/08.png) | Pass | Pass | Untested |
| AC-09 | [09](evidence/09.png) [09a](evidence/09a.png) | Pass | Pass | Untested |
| AC-10 | [10](evidence/10.png) [10dark](evidence/10dark.png) [10small](evidence/10small.png) | Pass | Pass | Untested |
| AC-11 | [11](evidence/11.png) | Pass | Pass | Untested |
| AC-12 | [12](evidence/12.png) | Pass | Pass | Untested |
