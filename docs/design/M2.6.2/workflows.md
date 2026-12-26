# M2.6.2 · Understanding one drive

PM acceptance criteria v1 · [Interactive prototype](draft1.html) · [Trip evidence](../M2.6/trip-evidence.md)

A driver reviewing a saved trip can see where time went, how much fuel the engine used while idling and how the engine warmed up. Use the existing Trip report → Efficiency page so these observations stay with their fuel totals. No new permission, live polling, trip edits, driving advice or diagnostic verdicts. Observations apply to this drive alone.

| ID | Start and ordered actions | Observable result | Evidence for the simulator smoke check |
|---|---|---|---|
| E1 | Select Complete. From Habits, tap Efficiency. | 20 min includes 15 moving and 5 stopped. Of those 5, the engine ran for 4 and was off for 1. Only time stopped with the engine running counts as idling. | Capture total and labelled durations together. Check their sum. |
| E2 | On the same page, read the fuel used while idling. | About 0.06 L reflects supported idle intervals within trip fuel. A missing rate never implies zero. | Compare idle and total litres against the fixture. |
| E3 | On the same drive, inspect the engine at departure. | The first coolant reading of 18°C suggests a cold engine at departure. Ignition time is unknown. A late reading cannot establish the starting condition. | Capture the start result with the available temperature evidence. |
| E4 | Follow the same drive through warm-up. | The report shows 6 min from recording to the reference temperature. Warm-up can overlap moving and idle time. It adds nothing to trip duration. | Check elapsed time against the fixture. |
| E5 | Select Gaps and view Efficiency. | 12 min moving, 5 stopped and 3 unknown. Of the 5 stopped, 3 were idle, 1 engine off and 1 uncertain. Partial fuel and late coolant stay visibly qualified. Missing time, fuel and temperature evidence stay distinct from measured zeros. No extrapolation across gaps. | Capture the default view without opening help. |
| E6 | Open About trip time, About idle fuel and About engine temperature in turn. Read the explanation, then dismiss it. | Each control has a feature-specific accessible name and a 44-point target. Method details appear on demand. Dismissal preserves the drive, values and reading position. | Record the control names, open help and restored view. |
| E7 | Select Legacy and view Efficiency. | Earlier drives without supporting evidence show unavailable results. Existing trip data remains intact. | Check that no values carry over from Complete. |
| E8 | Select Warm and view Efficiency. | A warm first observation carries no invented warm-up duration. | Check departure and warm-up together. |
| E9 | Select Short and view Efficiency. Then reset. | A drive ending below the reference shows no completion time. Reset restores the original sample. | Capture the short drive and return state. |

For production validation, repeat with VoiceOver, large type, small screens, both themes, older records, sensor gaps at boundaries and interrupted drives. Confirm switching report tabs and reopening a saved drive leaves its data unchanged.

## PM prototype review · 19 December 2026

Headless Chrome at 390 × 844, simulated data. These verdicts cover the interactive model only. Saved records, sensor calculations and native accessibility require separate verification.

| IDs | Verdict | Observed interaction |
|---|---|---|
| E1–E4 | Pass | Habits → Efficiency showed 15 + 5 = 20 min, 4 min idle within stops, about 0.06 L, 18°C at recording with ignition unknown and 6 min to 80°C. |
| E5 | Pass | Gaps separated 3 min missing speed from 1 stopped minute missing engine readings. About 0.03 L covered 2 of 3 idle minutes. A first reading at 4 min left departure and time to 80°C unknown. |
| E6 | Pass | Opened all three named buttons at 44 × 44 CSS pixels each. Escape after each restored the same report text. Temperature help identified the provisional thresholds. |
| E7 | Pass | Legacy replaced estimates with an explanation of missing saved readings. |
| E8 | Pass | Warm showed 83°C at recording with no elapsed warm-up result. |
| E9 | Pass | Short showed 3 min moving, no recorded idling and 80°C unreached. Reset → Efficiency restored the Complete report. |
