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

## M1.2 first field trial

Use an updated live build with the saved Lexus and adapter. Leave the iPhone locked and CarPal in the background. Avoid opening the app to check progress. Set up before departure and export only after parking.

1. On the first drive leave Bluetooth enabled. Confirm that a single report exists and inspect background sweeps, first and last offsets, gaps, and the trip end reason. A positive background count shows that readings were accepted in the background. It cannot identify which event woke the app or prove continuous coverage.
2. For a return trip start with Bluetooth off and phone detection enabled. If a passenger is available, have them restore Bluetooth mid-trip. Otherwise keep it off through parking and restore it for a separate drive. Look for phone coverage before the first OBD sweep. On a mid-trip recovery check for one report, with vehicle readings resuming only after verification.
3. Repeat the first case after leaving the car overnight. Keep force-quit testing separate. If no report appears, note whether reopening CarPal restored the adapter and whether a report appeared later. The export cannot describe a drive the app never recorded.

After parking, open **Garage → ••• → Trip History → report → Export trip diagnostics**. Save one JSON file per drive. For an optional offline readout on your Mac, from the checkout run

```sh
python3 tools/trip_review.py ~/Downloads/CarPal-trip-diagnostics.json
```

Times are offsets from the recorded start. The widest interval is between accepted sweeps, even if there was no explicit interruption. Intervals over 25 seconds exceed the app's current sampling window. A pause can also occur during manual diagnostics. The final silence is shown separately, since a missing recovery cannot supply a gap endpoint. A delay before the first reading may involve phone-only travel. Missing counters in old exports mean unknown. Avoid using the counts as a health score.

Check route recording and permission state before interpreting location counts. Received fixes can be filtered and stored points can be reduced on long trips. Phone and OBD speed coverage may overlap. Do not add them together. The helper reads a local file and emits selected measurements without coordinates, identifiers or raw messages. Keep any exported files out of source control.
