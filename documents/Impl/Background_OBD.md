# Automatic drive monitoring

Registration persists independently of radio state. A successful registration with matching OBD VIN or a later verified live connection associates the vehicle UUID with a local BLE peripheral UUID. Manual VIN entry alone cannot authorize a binding. A simulated adapter never reads or writes this association. Disabling automatic trips cancels pending reconnects but keeps setup.

The central has a stable restoration ID. When iOS supplies preserved state, CarPal checks the peripheral identifier, rebuilds serial services and reruns ELM initialization and VIN verification before accepting telemetry. The pending BLE request can outlive time spent away from the vehicle. Once connected, serial setup has a 12-second deadline. Bluetooth callbacks and a newly detected phone drive wake the existing monitor's retry wait. Manual diagnostic tools retain priority.

Background execution and report timing depend on iOS. This is a request-response adapter. A connected link cannot ensure uninterrupted polling. No AccessorySetupKit filter is configured because the adapter's actual advertised identifiers have yet to be verified. Test Bluetooth restoration separately from phone location wakes. A successful phone-only report does not demonstrate Bluetooth restoration.

## Physical acceptance checklist

Use the live scheme without mock arguments. Register once, enable automatic trips and iPhone detection, and verify the saved adapter in Settings. Record the app version, iOS version and whether route recording was enabled. Set up each condition while parked. Have a passenger handle any mid-drive changes.

| Scenario | Check after parking |
| --- | --- |
| Lock phone before starting, including after an overnight absence | No registration prompt. Confirm background OBD samples, rather than only a GPS route. |
| Bluetooth off before starting | Phone-only drive when location and motion evidence permit. No synthetic vehicle metrics. |
| Bluetooth off and back on during one trip | Same trip ID, gap in OBD coverage, new readings only after VIN verification. |
| Bluetooth off without phone detection | No new fabricated drive. Recover existing readings if interrupted. |
| Adapter left powered while parked | Compare reconnection and first sample timing against an out-of-range start. |
| Different VIN or missing VIN | No vehicle data accepted until identity matches. |
| Disable automatic trips or unregister | No automatic monitoring. Unregister also clears the saved adapter. |
| Force quit, OS termination, reboot and first unlock | Record actual wake source and whether manual reopening was necessary. Test each separately. |

After parking, use **Export trip diagnostics**. Compare foregroundOBDSweeps, backgroundOBDSweeps, firstOBDSecond, adapterGaps, gpsSpeedSeconds and obdSpeedSeconds. Sweep counters count accepted monitoring cycles while a trip is active. Missing counters can mean no samples or a legacy report. The export excludes VIN, adapter ID and coordinates.
