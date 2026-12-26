# Lexus NX 300 parked comparison · DD2 · AC2

[Design basis](README.md) · [Interactive simulation](index.html)

A driver investigating inconsistent tank readings can collect evidence alongside a standard scan. While parked, note the dashboard range, average fuel use, units and time separately. Compare that note with the exported observation time. Repeat at a later parked stop if useful. Even a match cannot establish that the response encodes distance. A separate note avoids collecting free text, dashboard photos or personal information. An automatic estimate from a single tank reading would hide the very uncertainty being investigated.

Each row starts from Reset on Vehicle Capability Scan with the stated fixture. Default to a connected, identity-matched 2020 Lexus NX 300, ignition on, speed confirmed zero. **Run** means tap Start scan once. There is no additional toggle, setup or confirmation. Scan again starts directly. **Report** means wait for Run to finish. Use only synthetic evidence. Each row needs a full-screen recording or ordered captures, the named checks, and a matching UX review on the same build.

| ID | Fixture and goal | Actions in order | Expected result and side effects | Evidence beyond screens |
|---|---|---|---|---|
| R01 | Other car · standard only | Start scan → All readings → Hide readings → Export scan → Save file → Scan again | Standard results and counts remain intact. No Lexus request, control or result. | Compare standard JSON and command trace with baseline. |
| R02 | Unsupported · eligible car, incompatible protocol | Run → wait | Standard scan completes without enhanced readings. No false fuel or distance value. | Trace contains no addressed requests. |
| R03 | Reply · parked comparison | Note dashboard range separately → Run → wait | Progress offers Stop. Report separates the four Lexus outcomes from standard fuel use and tank level. Fuel volume remains unverified. No calculated litres or kilometres. | Verify each addressed read once, including matched 7C8 for 2129. Confirm standard session restored. |
| R04 | Reply · accessible explanation | Report → focus Lexus info → activate → Done | Help explains comparison and limitations. Return to the same report without rescanning. | Verify specific accessible name, 44 pt target, focus return, large text, both themes. |
| R05 | No data | Report | No reading this time. No claim of permanent lack of support. Standard results retained. | Export records no data. |
| R06 | Unreadable | Report | Unusable response identified. No numeric interpretation or success claim. | Malformed outcome. Exclude unrelated frames. |
| R07 | Declined | Report | Rejection distinguished from an empty tank. Standard results retained. | Rejected outcome. |
| R08 | Timeout | Report | Bounded wait ends with timeout and retry path. | Timeout outcome. No automatic repeat. |
| R09 | Reply · cancellation | Run → Stop during progress → wait past completion time | Stopped state persists. No late success or partial Garage update. | Verify no further probes and restored session. |
| R10 | Disconnected | Run → wait → inspect Scan again | Connection loss and reconnection guidance. Cannot restart. | No requests while offline. |
| R11 | Moving | Run | Stopped with parking guidance. No Lexus result. | No Lexus requests or Garage write. |
| R12 | Speed unknown | Run | Inability to confirm stopped state remains visible. | No Lexus requests or Garage write. |
| R13 | Reply · abandon export | Report → Export scan → Cancel | Privacy disclosure before saving. Original report remains available. | No file created or shared. |
| R14 | Reply · save evidence | Report → Export scan → Save file | Save only on explicit action. Standard scan plus separate Lexus requests, matched responses, timestamps and outcomes. | Inspect JSON for matched bytes and time, simulation flag, no VIN, location, free text, adapter transcript or inferred range. |
| R15 | Reply · retry | Run → Stop → Scan again → wait → Back → Vehicle Capability Scan | Retry repeats eligible checks immediately. Reopening shows a fresh start with no switch. No stale result or overlapping work. | Compare request counts. Mock time is fixed. |
| R16 | Mixed · partial replies | Report → Export scan → Save file | Keep successful replies and missing outcomes separate. No complete-data claim. Standard results stay available. | Inspect each outcome against the fixture. |

### Native scope

After the normal scan, only a matched 2020 Lexus NX 300 on confirmed 11-bit CAN (6 or A6) gets these four bounded read-only checks. Verify stopped speed afresh before each request. Record raw evidence only.

| Address → reply | Request | Candidate |
|---|---|---|
| 7C0 → 7C8 | 2129 | Fuel volume |
| 701 → 709 | 220103 | Odometer and unit |
| 700 → 708 | 221017 | Injection volume |
| 700 → 708 | 221018 | Port injection duration |

Across all rows, preserve standard Garage save rules and trip calculations. Never send 221022 to this fixture. Restore the adapter for subsequent standard reads. A restoration failure must end the session. Repeat R09–R12 between probes and confirm no later requests are sent. No new permission or automatic upload. Native regression checks must include identity mismatch, leaving the view, backgrounding, vehicle or connection changes during a scan, and file save failure. Invalidate work on interruption and preserve existing error and recovery behavior. These checks require the app and cannot be established by the mock.

## Review record

PM walked [DD2 in Chrome](pm-walkthrough.txt) at 390 × 844 using a simulated clock. Prototype SHA-256 `0a52d32dc6dcd70c80db0db8d52264282687eca3a2287fdb63f4c4183953caa0`. Native execution, field validation, file handling, independent QA and simulator UX review remain open on every row. The simulated JSON uses a reduced schema.

| Row | PM prototype walkthrough |
|---|---|
| R01 | Pass · Civic list expanded and collapsed. Standard export had two checks only. Direct retry worked. |
| R02 | Pass · Unsupported connection retained standard results. Export marked candidates unsupported with no responses. These are skipped checks, not actual transmissions. |
| R03 | Pass · One tap showed progress then four received statuses and unavailable range. |
| R04 | Pass · Comparison instructions opened. Done returned focus to the 44 CSS pixel info button. |
| R05 | Pass · No data remained distinct from a fuel value. |
| R06 | Pass · Unreadable outcomes had no numeric interpretation. |
| R07 | Pass · Declined outcomes remained visible. |
| R08 | Pass · Timed out with retry available. |
| R09 | Pass · Stopped persisted after advancing past completion. |
| R10 | Pass · Lost connection prompted Settings recovery with retry disabled. |
| R11 | Pass · Motion prompted parking. |
| R12 | Pass · Unknown speed stopped without asserting motion. |
| R13 | Pass · Cancel returned to the report. |
| R14 | Pass · Saved sample included four addressed readings at 09:41:02–05 UTC, no identity, location or range. |
| R15 | Pass · Direct retry repeated all four checks. Reopening showed no switch. |
| R16 | Pass · Saved outcomes matched the screen in order, received, no data, declined and unreadable. |
