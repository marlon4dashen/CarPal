# M2.6.1 · What each drive can tell us

Collection design for review. Supersedes the analytics-first sequence. The v2.1 letter remains a storytelling reference. No new permission, paid service, production collection or UI is enabled by this proposal.

## What survives today

CarPalApp registers TripRecord in SwiftData. Trips/TripMonitor.swift saves a Codable Trip payload, protects completed records and prioritizes speed, RPM, coolant and fuel rate or airflow when available. The ten live_data_catalog.json entries also include load, throttle, both fuel trims and control-module voltage. One extra rotates per cycle with a time budget. A catalogue entry cannot guarantee a successful read. Trip.swift stores statistics, events, readiness, habits, optional phone evidence, routes and fuel totals. TripRoute.swift persists time and coordinates for route points. DrivingInsights.swift excludes thinned frames from stopped-time calculations. At 600 saved frames Trip.swift halves the chart history and doubles its stride. FuelSummary.swift already integrates matched direct rate and speed before thinning. OntarioFuel.swift supplies regional reference prices.

## Capture priorities and destinations

| Source | Preserve per trip | Driver benefit and release condition |
|---|---|---|
| P0 clock and role | Local departure and arrival offsets, zone if available, boundary source, role, estimated end | Comparable evenings after travel or daylight changes. Keep unknown role out of personal habits. |
| P0 speed | Moving and stopped seconds, waits by duration, longest continuous wait, speed-band seconds and distance, coverage per event kind | Habits shows time waiting, separately from long-stop pins. Compare events per eligible km later. Speed alone cannot identify a road type. |
| P0 RPM with speed | Split stopped seconds into engine running, zero RPM and RPM unknown | Efficiency can distinguish waiting with engine running from automatic stops. No assumption about parking or why someone waited. |
| P0 operating context | First coolant value and delay, change during observed operation, running voltage ranges, load and trim coverage, dated code and readiness changes | Health can compare similar conditions later. A late first sample cannot establish cold start. Preserve warnings independently. |
| P0 GPS when enabled | Fix accuracy, valid speed and speed accuracy, course quality if used, gaps and covered time, associated with existing route | Support route matching and event placement. Do not retain duplicate paths, infer home or label destinations. |
| P0 fuel | Paired fuel-rate litres and distance, stationary subset, airflow availability and sample quality. Freeze applicable regional price, market, grade, effective date and currency for estimates. | Efficiency shows supported quantities, with partial coverage visible. Price is a regional estimate, never a receipt. |
| P1 optional vehicle signals | Discover advertised fuel level, ambient and intake temperature, fuel system state and mixture data. Test each on the NX before adding to rotation. | Last tank level may be useful. Never convert gauge differences into trip consumption. Ambient and intake temperatures are distinct. |
| P1 airflow experiment | Align airflow with operating state and mixture evidence. Compare against a reference over cold, warm, acceleration and coast-down segments. | Hold litre and cost claims until error bounds are approved and independently tested. [SAE validation study](https://saemobilus.sae.org/articles/use-fuel-economy-co-2-emissions-measurement-using-obd-data-us-light-duty-vehicles-2014-01-1623). |
| P2 weather | Test [WeatherKit](https://developer.apple.com/weatherkit/) [hourly intervals](https://developer.apple.com/documentation/weatherkit/weatherquery) at a coarse area and recorded hour. Verify availability, attribution and retention rights before saving. | Optional route context. Area precipitation cannot prove road surface conditions. Never use current weather for an old trip. |
| P2 traffic | Pilot [segment flow](https://developer.tomtom.com/traffic-api/documentation/traffic-flow/flow-segment-data) against direction, road, time and confidence. Live flow requires a timely request or a separate historical source. | Route context only. Reject parallel-road ambiguity. Free-flow speed is not a posted limit. Budget, Canada coverage, location disclosure and licensing must be resolved first. |
| Deferred | Posted limits require reliable time-aware road matching. Phone handling cannot be attributed from trip traces or [Screen Time reports](https://developer.apple.com/documentation/deviceactivity/deviceactivityreport). | No speeding, distraction, intention or blame claims. |

## Storage contract

1. Add optional versioned evidence to Trip. Update in the existing single polling path before frame thinning. Store compact counters and summaries with the existing checkpoint, including the last processed segment and sample identity. No second poller or per-sample database writes.
2. Keep source, units, observed interval, valid seconds or distance, scheduled opportunities, attempts, valid returns, missing reason and algorithm version per metric. Separate unsupported, skipped for time, timeout, invalid, permission denied and unknown. Record individual read timing where available. Compare cadence independently. Never treat missing as zero.
3. Count contiguous validated intervals once. Reject segment changes, nonpositive time, stale pairs and gaps beyond the metric budget. Hold candidate stops until movement resumes so departure and arrival waits stay separate. A missing RPM value can still permit a speed-based stop. Split uncertain time explicitly. Preserve existing long-stop rules separately from all waiting. Make recovery replay idempotent.
4. Use a separate local SwiftData record for late enrichment keyed by vehicle, trip ID, simulation namespace, kind and version. Upsert once, preserve provenance, sampled time, fetch time and expiry. Never reopen a completed trip. Reject late results after deletion. Cascade vehicle and trip deletion and remove location-derived context on route erasure. No default third-party location transfer. Require opt-in, bounded requests and permitted retention before enabling a provider.
5. Read legacy trips unchanged. Reconstruct only metrics supported by surviving samples and timestamps. Mark reconstructed evidence and gaps. Never interpolate through thinning or substitute the current time zone. Recompute eligibility on role changes. Exclude previews and simulated sessions from real comparisons.

## Verification matrix

| ID | Workflow | Expected evidence |
|---|---|---|
| E01 | Replay the same drive across multiple thinning boundaries, save and reopen. Include six 20-second waits and one 180-second wait between movements. | 300 seconds waiting and one qualifying two-minute stop with valid running RPM. Same totals with thinning disabled. |
| E02 | Lose adapter for 120 seconds while GPS continues, then reconnect. | Route continues where valid. No inferred engine-running seconds or fuel across the gap. |
| E03 | Suspend at a checkpoint, resume twice and finish. | Same totals as uninterrupted replay for identical samples, one report. |
| E04 | Reclassify Driver to Passenger and back. Repeat with a second vehicle and demo. | Personal totals remove and restore once. No vehicle or demo leakage. |
| E05 | Replay supported direct rate, airflow only, no support and timed-out reads. | Distinct reasons. Only valid direct intervals contribute litres. No fabricated price or zero spend. |
| E06 | Reopen a legacy thinned trip and a trip with sparse but regularly scheduled voltage. | Unknown historical intervals stay unknown. Voltage assessed against its own schedule. |
| E07 | Disable routes and network separately. Delete a trip during enrichment. | Local metrics survive offline. No unauthorized requests or orphan records. |
| E08 | Repeat a provider response, then supply wrong-hour weather and ambiguous road matches. | One enrichment per key. Mismatches omitted. |
| E09 | Replay same trace with proposed probes enabled and disabled. | Compare core read gaps, missed cycles, checkpoint size and energy. Block expansion if core detection or event totals regress. |
| E10 | Cross a time-zone boundary and change device zone after arrival. | Original local times retained. Unknown historical offsets never silently filled. |

First field evidence should be a redacted capability and coverage export with no VIN, coordinates or route labels. Compare one short drive, one long drive crossing 600 frames and one background interruption. Validate on the actual adapter before claiming support. PM, architecture and UX reviewed the collection direction. No screen or native implementation approval implied.
