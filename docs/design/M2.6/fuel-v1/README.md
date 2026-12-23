# M2.6.1 · Fuel used and estimated trip cost

**Design review v1** · [Try the offline prototype](index.html) · [PM workflows](workflows.md) · [Trip evidence plan](../trip-evidence.md)

A driver reviewing a saved drive wants to know how much fuel the car used, what that fuel was worth, and whether the estimate covers the drive. Prioritize this work before weekly comparisons. All amounts in the prototype are fictional. No app code, network calls, real trip data or settings changes are required.

Use **Simulated trip** beside the report or below it on a phone. Try Partial coverage, then NX · No fuel rate. Use First use to set up regional pricing. Edit the full example to $2.00/L and restore the original price. Reset returns to the starting examples. Changes last only in the open page.

[Browser tests](QA.md) · [UX review](UX.md) · [Full-screen references](evidence/README.md)

## What changes for the driver

Open Trip History → a saved drive → Efficiency. Show fuel used and its estimated CAD cost together. Keep consumption per 100 km visible when meaningful. Keep the selected market, grade, quote and effective date close to the dollars so the driver can check the assumption. Use one trip-specific price correction if they know what they paid. Keep measurement rules in the info control.

| Simulated drive | Recorded fuel | Price | What the driver can conclude |
|---|---:|---:|---|
| 24 km with continuous readings | 2.04 L | $1.700/L | About $3.47 for the drive, 8.5 L/100 km |
| 12 km covered on a 24 km drive | 1.02 L | $1.700/L | About $1.73 for those 12 km only. The total is unknown. |
| Same complete drive, corrected price | 2.04 L | $2.000/L | About $4.08. Fuel use and other drives are unchanged. |
| Price missing | 2.04 L | Unknown | Show fuel use and consumption immediately. Cost can be added later. |
| Fuel source unverified | Unknown | Any | Keep distance visible. A price alone cannot produce a cost. |

A survey estimates the value of fuel used. A driver may have filled up on a different day or in another area. Avoid implying a purchase or savings. Defer weekly rollups, route comparisons, gas station searches and driving advice. Avoid a second dashboard or live prompts while driving.

## What the car can support

The parked capability check returned speed, RPM and airflow. Standard volumetric rate (015E) returned no data. The alternative 019D answered, but the current scanner accepts any nonempty payload for that request. The reply alone establishes neither units nor accuracy. Keep this vehicle in the unavailable state until a source qualifies. Do not ship a hard-coded vehicle assumption based on a single scan.

| Candidate | Decision before displaying litres |
|---|---|
| Standard rate in L/h | Reuse the existing 015E path for cars with valid, timely readings. Verify cadence and source consistency on each recording. |
| 019D | First validation priority for this car. Confirm the applicable standard, fields, units, scaling, invalid values and module identity. Never add two fields just because both returned. If mass-based, validate the conversion to volume and its uncertainty before enabling it. |
| Airflow | Separate experiment only. Check mixture, fuel composition, warm-up and fuel cut against an independent reference. A fixed air-to-fuel ratio can misrepresent real drives. |
| Tank level | Exclude gauge changes from trip consumption. Phone distance and price cannot replace missing fuel evidence. |

### Proposed field validation before enabling a new source

1. Use a consented, local engineering recording. Preserve elapsed sample times, module provenance, validity and units. Exclude identifiers and routes from shared fixtures. Compare the normal poll schedule against the candidate on the same trace. Reject any loss of core detection or coverage.
2. Check idle, a cold start, warm cruising, acceleration, coasting, and confirmed engine-off conditions. Repeat on short and long drives, including background interruption and reconnection. Reject stale repeats and conflicting module replies. A stopped car can burn fuel.
3. Compare fully covered trips to a synchronized independent fuel measurement. A dashboard figure is a useful cross-check and may share the same source. Multiple fill-ups can check aggregate bias but cannot establish per-trip error.
4. Proposed product target for review, not an achieved accuracy claim. Collect at least 20 matched drives across those conditions. At least 18 must fall within the larger of 0.05 L or 10% of the reference and summed bias must be within 5%. Inspect systematic failures by condition. Block release without an adequate reference, agreed error budget and repeatable results. Keep experimental data out of costs and comparisons.

## Recording and recovery contract

Build on [TripMonitor](../../../../CarPal/Trips/TripMonitor.swift), [Trip](../../../../CarPal/Trips/Trip.swift) and [FuelSummary](../../../../CarPal/Trips/FuelSummary.swift). The current monitor assigns one frame timestamp across a sweep that can take seconds. Capture actual read times and qualify pairing before accepting a new source.

- Use one polling path. Pick one verified source for the drive. Require fresh valid speed and rate at both ends of each interval, in the same segment. Retain the existing maximum gap of 10 seconds. Proposed maximum within-pair skew is 1 second, subject to adapter timing tests. Exclude duplicate, out-of-order, missing, stale and interrupted intervals. Log why a sample was unavailable.
- Accumulate average endpoint L/h × elapsed seconds ÷ 3,600. Accumulate km over the same intervals using speed. Include fuel at zero speed inside trip boundaries. A validated zero is evidence. A timeout is unknown. End at the existing confirmed or estimated trip boundary and exclude later confirmation time.
- Checkpoint before chart thinning with algorithm version, source, sample identity, last pair, covered seconds, covered km, litres, missing reasons and stationary subset. Replaying a checkpoint twice must give identical totals. Retain only bounded aggregates and recovery state.
- Whole-drive status requires continuous coverage between recorded boundaries and a complete trip. Flag estimated boundaries separately. When time is missing, keep partial status even if all distance appears covered. Show covered time when distance would hide the gap. Never extrapolate a subtotal. Use 100 × litres ÷ paired km only with at least 1 paired km. Keep stationary fuel in the numerator. Round only for display, using decimal CAD arithmetic for price and cost. Avoid displaying a positive amount as zero.
- Preserve historical totals when already recorded. Never reconstruct missing fuel across sparse frames. Keep simulated trips separate and phone-only trips distance-only. Leave the original completed payload unchanged.

## Price policy

Reuse [OntarioFuel](../../../../CarPal/Trips/OntarioFuel.swift) and existing vehicle preferences. The [Ontario weekly fuel survey](https://data.ontario.ca/dataset/fuels-price-survey-information) publishes regional retail averages in cents per litre. Convert once to CAD/L. Contains information licensed under the Open Government Licence – Ontario.

- Ask once for the area where the driver typically buys fuel and the grade they buy. Reuse an existing selection. No GPS permission or guessed grade. Fetch the same public file for everyone and match locally. Keep manual entry available outside the covered markets.
- For regional pricing choose the newest survey effective on or before departure, within the existing eight-day window. Use Ontario dates. Prefer a valid cached quote offline. Never use today's price for an old drive. Respect existing dated manual prices when that mode is selected.
- Freeze the first applicable quote with market, grade, currency, source, effective date, retrieval date and exact unit price. If offline without a match, retain the selected basis and retry against the original departure. Preserve the initial price separately from any trip-only correction. Restore returns to the original or unpriced state. Changing future defaults never silently changes frozen trips.
- Keep the price record separate from immutable telemetry and key it by vehicle, trip and simulation namespace. Ignore stale responses after a manual edit, deletion or vehicle switch. Cascade deletion. Preserve edits across relaunch. Do not apply a correction to other drives. If weekly totals remain visible they must use these same trip prices and disclose incomplete coverage.
- Existing reports currently recalculate with settings. For historical records with no snapshot, label the first valid lookup as retrospective and keep its basis. Do not backdate a new preference as evidence of the grade actually purchased.

## Architecture review of the PM workflows

| Workflows | Feasibility and remaining work |
|---|---|
| F01, F02, F05 | Existing fuel totals support the examples. Enforce sample timing and surface partial coverage before any figures. Test missing stationary time separately. |
| F03 | The scan supports a missing-data state today. A verified new sensor path is the main dependency for this vehicle. |
| F04, F12 | Reuse regional lookup and grade preferences. Add a frozen quote and retry handling. Keep the report usable while offline. |
| F06–F09 | The current editor changes vehicle settings. Build the trip correction separately so edits, cancellations and restore operations have the promised scope. |
| F10 | Reuse CarPalInfo and verify VoiceOver focus, dismissal and text size on device. |
| F11 | Reset is limited to the prototype. No deletion control is proposed for the app. |

## Native verification still required

| Check | Input and expected evidence |
|---|---|
| N01 · Integration | A 30-minute synthetic trace at 48 km/h and 4.08 L/h yields 24 km and 2.04 L. At 1 Hz, repeat with chart thinning and two checkpoint replays. Require identical totals. |
| N02 · Stationary and gaps | Add 120 s at 0 km/h and 0.9 L/h within the drive. Expect 0.03 L extra and unchanged km. Repeat with an explicit disconnect over that interval. Expect no extra fuel and partial time coverage even at identical km. |
| N03 · Source | Replay no data, malformed bytes, conflicting responders, stale pairs, unavailable 019D decoding and airflow alone. None produces a priceable litre value. Verify a genuine zero separately. |
| N04 · Pricing | Test the eight-day boundary, expired and future quotes, unavailable network, delayed retry after editing, cancellation, restore and deletion. Check another vehicle and simulation remain unchanged. |
| N05 · Persistence | Change the default region and grade after saving. Reopen after a time-zone change. The saved quote and cost must remain stable. Compare any weekly amount with the priced trip records. |

The browser mock demonstrates presentation and interactions. It cannot validate native persistence, VoiceOver, actual fuel accuracy or live pricing. Native QA and UX review remain open until implementation is requested.
