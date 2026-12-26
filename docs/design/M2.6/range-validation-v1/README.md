# Lexus NX driving-range investigation · DD1 draft

Goal: collect instrument-cluster responses while parked, export evidence for comparison with the Lexus dashboard's remaining kilometres, and identify a validated driving-range signal. The owner reported that standard fuel percentage can rise after a drive. Do not derive kilometres from a single tank reading or present an arbitrary diagnostic value as range.

Current evidence: [public 2020 NX command support](https://github.com/OBDb/Lexus-NX/blob/main/tests/test_cases/2020/command_support.yaml) lists cluster request 7C0 / 2129, with response 7C8. Related Toyota/Lexus definitions interpret its first byte as fuel volume in litres (0.5 L/count). Actual NX payload and scaling remain unverified. [2021+ NX definitions](https://github.com/OBDb/Lexus-NX/blob/main/signalsets/v3/default.json) document 7C0 / 221022, fuel volume in hundredths of a litre, with both flow-control variants explicitly unsupported in the published 2020 fixture. No verified dashboard range PID has been located.

Proposed Lexus-specific comparison within Vehicle Capability Scan: collect the bounded read-only instrument-cluster candidate once while parked, identify it as fuel-volume evidence, show honest response and uncertainty, export request, response, observation time and outcome alongside the standard scan. Do not persist it as driving range or change trip calculations. Preserve the existing adapter session and standard scan behavior. Exact range PID remains open pending stronger evidence.

## Research and field validation

- [NX 300 owner’s manual](https://assets.sia.toyota.com/publications/en/om-s/OM78389U/pdf/OM78389U.pdf#page=93) describes the dashboard cruising range as an estimate using average fuel consumption.
- [2020 NX support fixture](https://github.com/OBDb/Lexus-NX/blob/main/tests/test_cases/2020/command_support.yaml) records support for cluster local IDs 12, 13, 21, 23, 29, A1 and A7. [Related Lexus IS definitions](https://github.com/OBDb/Lexus-IS/blob/main/signalsets/v3/default.json) identify them as switches, voltage, speed, coolant, fuel input and reminder settings, respectively. They establish no supported DTE request.
- [A separate Toyota cluster Techstream investigation](https://github.com/kezarjg/etnga-obd/blob/main/ecus/meter.md) found no distance-to-empty Data List item on its different Toyota platform. This does not establish the same limitation on the NX.
- Do not confuse 01 29, 01 31 or 01 A6 with a model-specific remaining driving distance. The service and ECU address are part of the command.
- If an enhanced probe is approved, use the existing exclusive lease, verify parked speed and 11-bit CAN, address only 7C0, require matching 7C8 / 61 29 replies, capture only relevant payload bytes and restore functional OBD addressing and header settings before other operations. A failed restoration invalidates the adapter session. No diagnostic writing or request sweeps.
- Collect a scan while parked at three or more materially different fuel levels. For each, record the dashboard range and dashboard average L/100 km, as shown, with the same time as the scan. Repeat after a normal drive at the same parking location and after a normal refuel. A single coincidence between a raw number and dashboard range cannot validate a decoding.
- OBDb reference data is published under the project's CC BY-SA 4.0 notice, with a request to get in touch before launching a product using its data. No OBDb datasets are copied into this draft.

## Design review and owner decision

Owner approved adding the experimental cluster fuel-volume check as a first step. DD1 / AC1 prototype SHA-256 0dfdb94a65e0e277c0f0731a9023c173904cfb54434d4f2afba1ea88063196c7. PM verified all 15 prototype workflows and UX captured 38 full-screen states.

[Prototype](index.html) · [PM acceptance checks](workflows.md) · [UX review](UX.md)

Implement only the 2129 probe, default off, on eligible NX300 profiles. The response is raw evidence with no validated range or volume decoder. The actual model-specific cruising range remains open.
