# Can the Lexus supply fuel used per trip?

**Decision today — run a validation study.** The parked scan justifies trying 019D. No trip litres or cost can be recovered from that single observation. The current capability scan requires a stationary car. Keep that restriction. A passive engineering recorder in the existing trip polling path would be a separate implementation.

## What to test

The [SAE J1979 digital annex](https://saemobilus.sae.org/standards/j1979da_202510-j1979-da-digital-annex-e-e-diagnostic-test-modes) is the registry to check. Its public summary does not establish the detailed encoding. A [Volkswagen generic scan-tool manual, printed page 21](https://vwtaos.ru/forum/attachments/engine-dnka-taos-diagnostic-eng-pdf.9287/#page=25) describes an engine field followed by a vehicle field, both in steps of 0.02 g/s. That is a testable interpretation for another vehicle. Obtain the applicable SAE entry or Lexus service data and verify field order, byte order, scale, support flags and reserved values before using it.

For the supplied four bytes, splitting into two big-endian words gives 13 and 13. Under this hypothesis each is **0.26 g/s**. They overlap. Never sum them. Prefer the vehicle field for total vehicle consumption only after its meaning is confirmed. Keep the engine field for comparison. Investigate differences before switching sources.

At 0.26 g/s the example gives 936 g/h. Dividing by 730 g/L gives **about 1.28 L/h**. This illustrative density comes from [Measurement Canada’s gasoline volume correction table](https://ised-isde.canada.ca/site/measurement-canada/en/laws-and-requirements/volume-correction-factors-gasoline-and-gasoline-ethanol-blends). Actual density varies. The table does not measure fuel in this vehicle. Retain grams, density basis and version. Neither gasoline category nor grade specifies density. Validate the mass estimate and conversion separately where possible.

The scan also reported 0 km/h, roughly 828 rpm and 3.96 g/s of air. The implied air-to-fuel ratio would be 15.2 by mass. Those reads were sequential with no individual timestamps. They provide a plausibility check only. Do not use them to calibrate the decoder.

## Field protocol

| Stage | Test | Keep or stop |
|---|---|---|
| 1 · Parked screening with the current app | During ordinary use, while fully parked outdoors, repeat Advanced Tools → Vehicle Capability Scan on separate cold and warmed-up occasions. Save exports locally. Compare 019D byte lengths, repeated words, RPM and airflow. | A response that changes with operating state is encouraging. Unchanged values alone are inconclusive. This scan cannot measure cadence or trip totals. |
| 2 · Decoder confirmation | Use the applicable specification and compare synchronized raw frames to a trusted diagnostic tool that explicitly names the two fields and units. Use bench playback or separate sessions to avoid two readers competing for the adapter. | Require exactly four matched payload bytes from an identified responder. Reject ambiguous, invalid and unavailable values. Verify zero separately. Matching another decoder validates interpretation only. |
| 3 · Shadow recording | After implementation approval, configure while parked. Let a single read-only logger run automatically during normal drives. Include short cold trips, warm urban trips with stops, steady cruising, ordinary deceleration, a long drive crossing chart thinning, and background recovery. Replay outages and reordering offline. | Check how the signal changes with load and how frequently it arrives. Compare baseline polling with logging enabled. Reject changes that impair trip detection, speed, RPM or diagnostic coverage. Never ask the driver to interact while moving. |
| 4 · Owner cross-check | For the same trip boundaries record the displayed trip average and distance after parking. Compare dashboard L/100 km × km ÷ 100 with the integrated estimate. Across three or more complete fill intervals, log each receipt and odometer. Use a consistent first automatic shutoff. Count every purchase after the initial full tank through the next full tank, including intermediate fills. | Compare summed consumption to dispensed litres only when all driving and any out-of-trip fuel use are accounted for. Keep missing periods visible. Dashboard values may share a source and receipts cannot validate the allocation across individual drives. |
| 5 · Independent reference | Use a qualified test facility with synchronized calibrated fuel mass or volume measurements over the same boundaries. Record reference uncertainty and density where relevant. Separate calibration runs from holdout runs. | Only this step establishes independent trip-level error under the conditions tested. If unavailable, retain experimental status and report the weaker evidence explicitly. |

## Proposed decision rule for review

- Freeze field selection, conversion and timing rules before evaluating holdout data. Collect at least 20 independent matched drives with continuous coverage across the above conditions. Report all attempts, including excluded trips, reasons, usable-trip fraction, maximum gaps and error by driving condition. Require at least 90% of ordinary test drives to yield complete results. Deliberate fault tests are scored separately.
- Require at least 90% of matched drives within the larger of 0.05 L or 10% of their reference. Require absolute aggregate bias at most 5%, calculated as the absolute difference of the sums divided by summed reference litres. Inspect short trips separately because a fixed tolerance can hide large relative errors. Hold if any operating condition fails systematically or reference uncertainty prevents a decision.
- These are proposed product gates for this vehicle and adapter. They are not measured accuracy or a guarantee for other cars. Until confirmed, exclude shadow totals from Efficiency, prices and weekly summaries.

## Engineering evidence and replay

Use elapsed monotonic time, independent request and reply times, relative sample IDs, responder alias, segment, raw payload, outcome, speed, RPM and optional airflow. Store gaps, read skew, background state, confirmation boundaries and conversion version. No routes, VINs, addresses or receipts in shared logs. Log failure reasons separately. Never attach real owner data to fixtures.

Use the existing single poller, prioritizing speed and fuel as a pair. For each eligible continuous interval integrate the average of the selected g/s endpoints times elapsed seconds. Divide summed grams by the documented density in g/L. Pair speed over those same intervals for distance. Include valid stationary fuel. Use the v1 proposed 1 s maximum pairing skew and 10 s gap ceiling as initial bounds, then test accuracy versus higher-rate reference captures. A long permitted gap during a transient may still be inaccurate. Do not bridge missing samples, segment changes, invalid frames, time resets or a lost adapter. Keep partial amounts explicitly scoped. Checkpoint before thinning and exclude post-trip confirmation waits.

Run `python3 replay.py` for synthetic unit and gap examples. This offline arithmetic exercise has no vehicle interface and no production decoder. It is not evidence of field accuracy.

### Compare parked exports locally

From this directory run `python3 replay.py first.json second.json` with your actual file paths. The script reads each export in order, checks a single response and prints candidate values only. It has no network access or output files. An unchanged pair, an unavailable field or an apparently reasonable rate cannot validate trip consumption on its own.
