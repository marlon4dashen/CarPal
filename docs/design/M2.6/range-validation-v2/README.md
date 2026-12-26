# Lexus NX fuel and range evidence · DD2 draft

Owner approved the experimental cluster check and then clarified that additional useful raw evidence should be collected automatically as part of the original Vehicle Capability Scan. No separate switch, button or additional consent step. Keep existing Start scan, Stop, Scan again, and Export scan actions.

Collect documented model-specific, read-only fuel and distance candidates for the registered, verified 2020 Lexus NX 300 in the same parked scan. Keep standard sensor discovery and results. Display a compact additional evidence section with the candidate response status and direct dashboard range still unavailable. Retain request, exact matched response bytes, observation timestamp, outcome and addressing in the existing private JSON export. No VIN or location. No unverified numeric conversion, telemetry persistence or trip calculation change.

See [DD1 investigation](../range-validation-v1/README.md), [2020 support evidence](https://github.com/OBDb/Lexus-NX/blob/main/tests/test_cases/2020/command_support.yaml) and [NX candidate definitions](https://github.com/OBDb/Lexus-NX/blob/main/signalsets/v3/default.json). New probe set is pending Architect's evidence review. Baseline app ed68601 in isolated checkout /tmp/CarPalRangeTrial, preserving the open Garage status implementation in the main worktree.

## Design review

Owner approved automated collection in the existing scan and additional raw evidence. DD2 / AC2 supersedes DD1's switch. Prototype SHA-256 0a52d32dc6dcd70c80db0db8d52264282687eca3a2287fdb63f4c4183953caa0. PM verified 16 prototype workflows. [Interactive prototype](index.html) · [PM workflows](workflows.md) · [UX review](UX.md) · [Architecture](architecture.md). Native review remains open.
