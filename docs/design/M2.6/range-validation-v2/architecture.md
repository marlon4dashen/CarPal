# DD2 · Parked NX evidence

The existing Vehicle Capability Scan runs its standard service 01 plan first. Preserve its counters, replies and export. Append one optional evidence section in the same exclusive scheduler lease on successful completion for the active, identity-matched `lexus-nx300-2020-na` profile only. Never infer eligibility from a default draft, adapter name or previous connection. No new switch, background polling or effect on Garage, trips or fuel calculations.

## Fixed request list

The [2020 NX support report](https://github.com/OBDb/Lexus-NX/blob/main/tests/test_cases/2020/command_support.yaml) lists all four reads. These community observations do not establish support on every trim. Responses below include the arbitration ID and ISO-TP single-frame length. Numerical interpretations follow the [NX definitions](https://github.com/OBDb/Lexus-NX/blob/main/signalsets/v3/default.json) for research only.

| Request ID → reply ID | Request | Expected response | Use and limits |
|---|---|---|---|
| 7C0 → 7C8 | 2129 | 03 61 29 xx | Raw fuel signal. One byte is a hypothesis from [RAV4](https://github.com/OBDb/Toyota-RAV4/blob/main/signalsets/v3/default.json) and [IS](https://github.com/OBDb/Lexus-IS/blob/main/signalsets/v3/default.json). No NX scaling assumed. |
| 701 → 709 | 220103 | 07 62 01 03 uu aa bb cc | [Odometer](https://github.com/OBDb/Lexus-NX/blob/main/tests/test_cases/2020/commands/701.709.220103.yaml) gives a baseline between parked samples. Unit 01 km or 02 mi, then unsigned big-endian 24-bit total. Unknown unit stays raw. |
| 700 → 708 | 221017 | 05 62 10 17 aa bb | [Injection volume](https://github.com/OBDb/Lexus-NX/blob/main/tests/test_cases/2020/commands/700.708.221017.yaml). Catalog divides unsigned big-endian by 3200 and labels liters. No verified time basis. Keep raw. |
| 700 → 708 | 221018 | 05 62 10 18 aa bb | [Port injector duration](https://github.com/OBDb/Lexus-NX/blob/main/tests/test_cases/2020/commands/700.708.221018.yaml). Catalog divides unsigned big-endian by 1000 for ms. Keep raw. |

The engine samples document availability and engine state alongside standard RPM, fuel rate, airflow and tank level. A parked snapshot cannot establish trip consumption or remaining distance. Exclude 7C0 221022 because the 2020 report explicitly lists it as unsupported and the [2021 fixture](https://github.com/OBDb/Lexus-NX/blob/main/tests/test_cases/2021/commands/7C0.7C8.221022%7Cfc=1.yaml) measures liters. No range command is verified. No identifier sweep or unrelated settings reads.

## Transaction boundaries

1. Require ATDPN reporting 6 or A6 after standard traffic. Otherwise skip addressed reads. For each request check cancellation and a fresh functional 010D with all valid replies exactly zero. Stop on missing, malformed, conflicting or moving evidence.
2. Require explicit OK for ATH1 and ATSH followed by the fixed request ID. Never send a physical request after failed setup. Send one request once with a bounded timeout. Require matching responder, length, positive service and full identifier. Strip only transport padding beyond the declared length. Reject malformed frames, multiple conflicting replies, negatives and wrong responders. Distinguish no data, rejection and timeout. No retries.
3. From the first attempted adapter mutation ensure cancellation-independent cleanup inside the lease. Restore ATSH7DF and ATH0 with explicit OK before the next speed check or lease release. If synchronization or restoration is uncertain, stop, invalidate the connection and require session initialization before reuse. Never resume normal traffic on a physical header. Stop or disconnect preserves completed evidence.
4. Export separate per-attempt UTC time, request and expected response IDs, command, outcome and validated payload hex only. Keep simulation clearly marked. Exclude adapter transcripts, identifiers of the vehicle or driver, location and free text. Compare with separately noted dashboard time, range and units across parked stops. Numerical agreement alone cannot identify a range field.

Verify command order, cancellation at each setup/read/restore boundary, setup rejection, malformed lengths, wrong ECU, failed restore, motion between probes, unsupported protocol, profile mismatch and unchanged standard results. Simulator fixtures establish behavior only. Physical NX readings and dashboard interpretation remain open.
