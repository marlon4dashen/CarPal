# Lexus NX 300 parked comparison · DD1 · AC1

[Design basis](README.md) · [Interactive simulation](index.html)

A driver investigating inconsistent tank readings can collect evidence alongside a standard scan. While parked, note the dashboard range, units and time separately. Compare that note with the exported observation time. Repeat at a later parked stop if useful. Even a match cannot establish that the response encodes distance. A separate note avoids collecting free text, dashboard photos or personal information. An automatic estimate from a single tank reading would hide the very uncertainty being investigated.

Each row starts from Reset on Vehicle Capability Scan with the stated fixture. Default to a connected, identity-matched 2020 Lexus NX 300, ignition on, speed confirmed zero. **Run** means enable Check instrument cluster and tap Start scan. **Report** means wait for Run to finish. Use only synthetic evidence. Each row needs a full-screen recording or ordered captures, the named checks, and a matching UX review on the same build.

| ID | Fixture and goal | Actions in order | Expected result and side effects | Evidence beyond screens |
|---|---|---|---|---|
| R01 | Reply · standard only | Leave switch off → Start scan → All readings → Hide readings → Export scan → Save file → Scan again | Standard results and counts remain intact. No cluster request or result. | Compare standard JSON and command trace with baseline. |
| R02 | Other car · eligibility | Start scan → wait | No Lexus control or cluster result. Standard scan remains usable. | Trace contains no Lexus request. |
| R03 | Reply · parked comparison | Note dashboard range separately → Run → wait | Progress offers Stop. Report separates the cluster reply from standard fuel use and tank level. Fuel volume remains unverified. No calculated litres or kilometres. | One read to 7C0 using 2129, matched 7C8 reply. Confirm standard session restored. |
| R04 | Reply · accessible explanation | Activate cluster info → Done → Report → focus cluster info → activate → Done | Help explains comparison and limitations. Return to the same report without rescanning. | Verify specific accessible name, 44 pt target, focus return, large text, both themes. |
| R05 | No data | Report | No reading this time. No claim of permanent lack of support. Standard results retained. | Export records no data. |
| R06 | Unreadable | Report | Unusable response identified. No numeric interpretation or success claim. | Malformed outcome. Exclude unrelated frames. |
| R07 | Declined | Report | Rejection distinguished from an empty tank. Standard results retained. | Rejected outcome. |
| R08 | Timeout | Report | Bounded wait ends with timeout and retry path. | Timeout outcome. No automatic repeat. |
| R09 | Reply · cancellation | Run → Stop during progress → wait past completion time | Stopped state persists. No late success or partial Garage update. | Verify no further probes and restored session. |
| R10 | Disconnected | Run → wait → inspect Scan again | Connection loss and reconnection guidance. Cannot restart. | No requests while offline. |
| R11 | Moving | Run | Stopped with parking guidance. No cluster value. | No cluster request or Garage write. |
| R12 | Speed unknown | Run | Inability to confirm stopped state remains visible. | No cluster request or Garage write. |
| R13 | Reply · abandon export | Report → Export scan → Cancel | Privacy disclosure before saving. Original report remains available. | No file created or shared. |
| R14 | Reply · save evidence | Report → Export scan → Save file | Save only on explicit action. Standard scan plus separate cluster request, response, timestamp and outcome. | Inspect JSON for matched bytes and time, simulation flag, no VIN, location, free text, adapter transcript or inferred range. |
| R15 | Reply · retry | Run → Stop → Scan again → wait → Back → Vehicle Capability Scan | Retry starts immediately with the current switch setting. Reopening resets it to off. No stale result or overlapping work. | Compare request counts. Mock time is fixed. |

Across all rows, preserve standard Garage save rules and trip calculations. Never send 221022 to this fixture. The extra check must leave subsequent standard reads usable. No new permission or automatic upload. Native regression checks must include identity mismatch, leaving the view, backgrounding, vehicle or connection changes during a scan, and file save failure. Invalidate work on interruption and preserve existing error and recovery behavior. These checks require the app and cannot be established by the mock.

## Review record

PM reviewed [interactive evidence](pm-walkthrough.txt) in Chrome at 390 × 844 with a simulated clock, SHA-256 `0dfdb94a65e0e277c0f0731a9023c173904cfb54434d4f2afba1ea88063196c7`. The initial version added a retry step. The revised version passed the following walkthrough. The file export uses a reduced example schema. Native transport, persistence, VoiceOver, adaptive layout and file handling remain open for independent QA and simulator UX review on every row.

| Row | PM prototype verdict and observation |
|---|---|
| R01 | Pass · Standard JSON had two checks only. List expanded and collapsed. Retry started directly. |
| R02 | Pass · Civic completed with no cluster option or result. |
| R03 | Pass · Reply showed uncertainty and unavailable range separately from tank level. |
| R04 | Pass · Both help buttons returned focus after Done and measured 44 CSS pixels tall. |
| R05 | Pass · No data and null response. |
| R06 | Pass · Unreadable outcome retained the short sample response. |
| R07 | Pass · Declined outcome retained the negative reply. |
| R08 | Pass · Timeout and null response. |
| R09 | Pass · Stopped persisted past simulated completion. |
| R10 | Pass · Lost connection showed Settings recovery and disabled retry. |
| R11 | Pass · Moving prompted parking. |
| R12 | Pass · Unknown speed stopped without claiming movement. |
| R13 | Pass · Cancel returned to the report. |
| R14 | Pass · Download included 7C0 21 29 and 7C8 03 61 29 38 at 09:41:02 UTC, with no identity or location. |
| R15 | Pass · Retry retained the selected check and reopening cleared it. |
