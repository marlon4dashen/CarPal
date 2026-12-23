# Fuel readings · native unit evidence

The `Test-CarPal-2026.12.23_11-03-53--0500.xcresult` bundle under `/tmp/CarPalGarageTests/Logs/Test` reports **Passed**, 163 test identifiers, 178 executions including parameterized cases, zero failures and zero skips. The device configuration was iPhone 17 Pro Max running iOS 26.5. `TripFuelTests` exercised supported 019D discovery, reported fuel-type conflicts, direct 015E preference on one connection, malformed and missing readings, timing and continuity boundaries, legacy decoding, chart thinning, persistence and exclusion of provisional fuel from weekly totals.

## Native JSON attachment

Exported `TripFuelTests/dashboardFuelExport()` from the result bundle and reviewed the [actual synthetic attachment](native-example.json) using `review.py`. The script reproduced 2.04 L from 181 retained frames over 1,800 seconds and 24.0 km, with all 181 flow outcomes received and retention stride 1. The unit test independently verifies CAD 3.468 at CAD 1.70/L and a byte-identical JSON export after reopening the stored report. Schema version 1 records `simulated: true`, `provisional: true`, `partial: false`, `source: "019D"`, the 730 g/L density, 0.02 g/s factor, raw gasoline and tank readings, and coverage metadata. Its sample fields include relative seconds, recording segment, speed, RPM, airflow, both 019D words, flow delay, outcome, flow in g/s and 012F/0151 bytes. The schema also permits optional direct fuel rate, tank delay and profile-gasoline evidence.

The inspected attachment and encoder allowlist exclude VIN, trip and vehicle UUIDs, vehicle name, route, latitude/longitude, absolute timestamps, raw adapter text, network identifiers, regional market/grade and price. Optional absent values are omitted. The retained-export unit test also verifies the omission of identity and absolute time fields, and preservation of original frame count, stride and coverage for a thinned trip.

These checks establish behavior for synthetic data. The system Files export interaction requires simulator QA, and vehicle sensor/density accuracy remains unverified pending an independent reference drive.

## Source review observations

The normal path uses 019D only when 015E is absent and gasoline evidence permits it. Invalid, late and sentinel readings do not contribute. Both the trip and weekly editors filter diesel when the summary has gasoline evidence. The revised tests also verify the effective price against a future price and check weekly gasoline context. Provisional litres are excluded from weekly totals. If capabilities change after a reconnect the first integrated source remains selected for that trip. Intervals from the other source are omitted.

The final app delta against 1d62b1a has SHA-256 52f7e457b96827fa769f7cb59af500814046bd0604100f8c78f1e9c0b6e46a4a, generated with `git diff 1d62b1a -- CarPal | shasum -a 256` before commit.
