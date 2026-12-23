# M2.6.1 · Trip fuel recording DD3

[Revised prototype](revision/index.html) · [PM review](revision/pm.md) · [Original example](index.html) · [PM workflows](workflows.md) · [Field validation](../fuel-v2/validation.md)

Owner decision supersedes v2’s wait for field validation. Provide provisional per-trip gasoline estimates now, with retained evidence for later review. The calculation remains unverified. The current vehicle-wide price rules remain in force. The mock uses a regional quote. Native QA may use a dated CAD 1.70 manual price so it works offline.

## Architecture mapping

- A01, A04, A07 · Use the existing adapter lease and capture vehicle flow immediately after speed. Decode the second unsigned big-endian word of 019D in 0.02 g/s steps. Keep both words for inspection. Require gasoline evidence, paired speed within one second and continuous intervals no longer than ten seconds. Integrate before chart thinning. Apply 730 g/L to grams for provisional volume. Keep provisional totals out of weekly comparisons.
- A02, A03, A09 · 012F is a gauge, 0151 identifies category only. Preserve timestamped context. Prefer standard 015E when available. Exclude invalid responses. Never add multiple fuel sources or treat missing as zero.
- A05, A06 · Reuse existing regional survey and dated manual vehicle settings. A reported gasoline category requires an explicit regional grade and excludes diesel pricing.
- A08 · Use the system Files exporter and an explicit JSON field list. Include retained frame data with relative times, raw flow, pairing status, speed, RPM and airflow when available. Include total coverage and thinning metadata. Omit absolute timestamps, routes, VINs, names and vehicle or trip IDs. Validate actual file and cancellation independently.

Use the PM action table as the native black-box plan. Unverified evidence remains open. No claim of vehicle accuracy follows from synthetic tests.

## Using the native export

After parking and saving a drive, open Trip History → the report → Efficiency → Export fuel data. Choose a destination in Files. The report remains unchanged after cancellation. Older trips can supply previously saved direct readings, but have no new 019D samples. The test vehicle should advertise bit 0x08 on support page 0180. The ordinary supported-PID chain must reach page 0140 and advertise continuation. A responding 0151 takes precedence over the saved gasoline profile. A conflicting 0151 blocks this estimate. Tank levels are requested opportunistically about once a minute.

Version 1 JSON omits unknown values. The top level describes fuel source, partial and simulated status, duration, covered seconds and kilometres, integrated litres, density and scaling assumptions when provisional, latest tank reading, reported fuel type, frame count and retention stride. The output contains no fuel price, area, absolute dates, VIN, names or route. Timing, speed and engine activity are sensitive. Share only with a trusted recipient.

Samples use seconds from recorded start. Each includes available speed in km/h, RPM, airflow in g/s, direct L/h, recording segment, raw type and tank bytes, request outcomes and read delays where observed. raw019D is the unsigned vehicle word. engineWord019D is the separate engine word. 019D grams per second use the vehicle word only. A late response can appear in the export even when excluded from totals. Missing speed, missing fuel, interrupted segments and intervals longer than 10 seconds are excluded. Zero speed may still contribute litres. Values outside the supported range are excluded. The output is a retained set, not a complete adapter log.

Run `python3 review.py /path/to/CarPal-Fuel.json` from this directory. The offline check compares the saved total with the selected vehicle words, paired speeds and sample times. It declines to integrate thinned histories. Use short, unthinned examples for auditing individual intervals. Compare full drives against the same trip boundaries on the dashboard and track fill-ups separately following the [field protocol](../fuel-v2/validation.md). Reproducing a calculation does not verify sensor accuracy.

## Native review

[JSON saved through Files from a simulated drive](CarPal-Fuel.json) · [Independent QA](QA.md) · [UX review](UX.md) · [Unit tests and sample data](unit.md) · [PM acceptance](revision/pm.md)

| Simulator | Efficiency | Export disclosure |
|---|---|---|
| iPhone 17 Pro, light | [Trip estimate](../../../screenshots/fuel-provisional-light.png) | [Readings](../../../screenshots/fuel-readings-light.png) |
| Compact, dark | [Trip estimate](../../../screenshots/fuel-provisional.png) | [Readings](../../../screenshots/fuel-readings.png) |
