# M2.6.2 · Trip evidence

Architect review · design draft · simulated inputs only

## Feasibility

[TripSession](../../../CarPal/Trips/Trip.swift) starts at the first of two moving readings. [TripMonitor](../../../CarPal/Trips/TripMonitor.swift) requests RPM, coolant and available fuel signals during movement or active monitoring, subject to a six-second sweep budget. A parked speed check cannot establish ignition, a cold soak or time spent warming up before departure. A cool first reading describes observed coolant only. Confirming a cold start would require separate evidence near engine start and a validated vehicle-specific rule.

Add an optional versioned Codable summary to each new OBD trip. Update it in Trip.record alongside habits and fuel before chart thinning at 600 frames. Persist the pending stop with the active trip, reset continuity on reconnect and discard pending arrival time at finalization. Existing long-stop events, fuel totals, diagnostics, weekly insights and trip boundaries stay unchanged. No location, new permission or additional polling required. Keep absent legacy summaries and phone-only evidence unavailable. Chart replay loses intervals and cannot reliably reconstruct interruptions.

## Optional future start evidence

Both reported scans answered engine runtime (011F). Support alone does not establish timing or reliability. A separate collection change could sample runtime, RPM and coolant during an already verified parked monitoring session. Keep only a bounded in-memory summary for that vehicle and attach it when the same uninterrupted session confirms movement. Discard on timeout, disconnect, identity change or runtime reset. Check runtime progression against elapsed time and test stop-start behavior on hardware. A small verified runtime can support a near-start observation. It cannot prove a cold soak. Keep pre-departure readings separate from trip duration and fuel. This prototype adds no parked polling.

## Proposed rules

- Count waiting between movements only. Hold adjacent zero-speed intervals until movement resumes. Assign transitions, invalid speed, interruptions and intervals outside 0 < Δt ≤ 10 seconds to unknown time. Count pairs with both speeds positive as moving. Separate positive RPM at both ends, zero at both ends and unknown or mixed RPM. These durations sum to observed waiting. No inference about traffic or automatic shutoff.
- Reuse the accepted interval contribution from [FuelTotals.integrate](../../../CarPal/Trips/FuelSummary.swift) for running waits. Track matched seconds and litres with the same source and provisional status. Idle fuel is already included in total fuel. Missing rate does not erase time. Show partial coverage if only some idle seconds qualify. Never substitute airflow or prorate the trip total.
- For the example only, use below 30°C at the first moving sample with positive RPM as a cool departure and 80°C as the reference. Neither threshold is validated. Save first valid running coolant and its delay from trip start, then first observed crossing of the agreed reference and its elapsed time. Distinguish already above, below throughout observation, late first reading and broken coverage. Suppress precise crossing times across gaps. A reference is descriptive and cannot establish engine readiness or a fault.

## Reproducible checks

Use a standard iPhone simulator and a simulated saved drive. Capture the primary result, open help, dismiss and reopen the drive. Confirm unchanged totals and warnings. The cases below specify fixture expectations for later regression testing.

Follow [PM steps E1–E9](workflows.md) for each fixture and compare the indicated evidence.

| ID | Input | Expected evidence |
|---|---|---|
| E1–E2 | Complete, 20 min with 15 moving, 4 stopped at 800 RPM and 0.9 L/h, 1 stopped at zero RPM | 5 min waiting, 4 min running, 0.060 L already in total. Round only after summing |
| E3–E4 | Complete, initial coolant 18°C, first 80°C at 360 s with continuous five-second readings | Cool departure and 6 min from recording, no ignition time |
| E5 | Gaps, 12 min moving, 3 stopped running, 1 stopped off, 1 stopped without RPM, 3 missing speed, incomplete rates and late coolant | 5 min waiting, 3 min unclassified trip time, partial idle fuel and uncertain departure |
| E6 | Complete, open and dismiss each help control | Capture names, method and unchanged underlying result |
| E7 | Legacy and phone-only records | No fabricated zero or previous trip values |
| E8 | First coolant above reference | Already warm, no elapsed time |
| E9 | End below reference and reset | No completion time, original sample restored |

Repeat over 600 frames and reload to verify that totals survive thinning. Interrupt a final stop and verify it cannot become a completed wait. Test loss of coolant continuity before crossing.

Production validation remains open for edge cases, small screens, accessibility, real adapter cadence and vehicle-specific temperature interpretation.
