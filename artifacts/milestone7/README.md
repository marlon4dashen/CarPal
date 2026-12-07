# Milestone 7 Emulator Evidence

Captured on an iPhone 17 Pro simulator using the debug scripted-adapter path.

| File | Scenario |
| --- | --- |
| `01-freeze-frame.png` | Locally decoded Mode 02 snapshot and associated DTC |
| `02-live-data.png` | Backend-manifested PID browser with bounded on-device graph |
| `03-mode-06.png` | Catalogued pass result plus cautiously uninterpreted Mode 06 record |

The screens were launched deterministically with:

```text
-useMockAdapter -openMockFreezeFrame
-useMockAdapter -openMockLiveData
-useMockAdapter -openMockMode06
```

These flags are Debug-only and still prepare the scripted adapter session before
navigation. This evidence verifies simulator layout and capability behavior; it
does not replace Veepeak/NX hardware or device-to-backend network validation.
