# Independent architecture review · M2.6.1 fuel v3

**Owner-device trial can proceed with provisional estimates.** I found no architecture blocker in the production path for the supplied vehicle. This review traced the working tree against HEAD, TripFuelTests and the [recorded test evidence](unit.md). I did not run a physical drive or independently exercise Files.

## Parked evidence and production path

The Bluetooth integration supplies StandardOBDDiagnosticService to TripMonitor. After vehicle verification and manifest discovery, the fixture’s 0140 responses advertise continuation and no direct 015E. The fuel plan reads 0151 (01, gasoline) and probes 0180 once per verified connection. The reply 0204000D has bit 0x08 set, enabling 019D. The plan depends on 0160 being advertised and probes 0180 directly without reading 0160. The gauge byte 5B corresponds to 35.7% and contributes no volume.

The [parked observation](../fuel-v2/validation.md) has equal words 000D and 000D. The assumed vehicle rate is 13 × 0.02 = 0.26 g/s, about 1.28 L/h at 730 g/L. TripFuelTests deliberately uses 000D and 001A for discovery to distinguish fields. Its expected vehicle rate is 0.52 g/s. The equal-word integration fixture covers the parked bytes. Neither case establishes accuracy while moving.

During active recording or detected motion the monitor requests flow immediately after speed through the shared scheduler. Trip.record integrates paired endpoints before frame thinning. Missing speed, late flow over one second, invalid or ambiguous responses, vehicle word FFFF, interruptions and gaps over ten seconds exclude intervals. Trip storage retains both words and coverage. The report and JSON use the stored total. Weekly fuel excludes provisional litres. The export uses relative time and selected telemetry without identity or route fields. Speed and timing remain sensitive.

## Remaining limits

- The first integrated source persists across reconnects. Advertised 015E suppresses 019D even if direct reads fail. A source change can reduce coverage. A failed discovery probe can leave flow disabled until reconnection.
- Gasoline profile fallback depends on correct user data when 0151 is unavailable. Conflicting valid type replies disable fallback. The production branch applies to other eligible gasoline vehicles too.
- Check an unthinned saved drive with [review.py](review.py), then compare matched dashboard boundaries and repeated fill-ups using the [field protocol](../fuel-v2/validation.md). Inspect delays, coverage and both words. A thinned export cannot reconstruct every interval. The field order, scaling, sentinel interpretation and density remain assumptions pending independent verification.
