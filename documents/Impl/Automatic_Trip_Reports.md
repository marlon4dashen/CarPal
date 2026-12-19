# Automatic trip reports

## Try it

For phone tracking, remove `-useMockAdapter`. From registration or Garage open Settings. Enable **Automatic trips** and **Detect trips with iPhone**. Grant Precise Location and Motion & Fitness. Request Always location for background detection. Separately enable **Record trip routes** to keep coordinates. Use the road icon to open history before registration. Phone trips can include other cars and buses. Tag trips as Driver, Passenger or Transit in the report.

For a real adapter, remove `-useMockAdapter` from the Run scheme. Register a vehicle with a VIN. In Garage → Settings, enable **Automatic trips**. Report alerts are a separate opt-in. Open **Trips** next to Scan history to see monitoring status and saved reports.

For the isolated debug demonstration, add two arguments under Run → Arguments Passed On Launch.

- `-useMockAdapter`
- `-simulateTrip`

Each launch with both arguments adds one simulated drive with a sustained coolant observation. Remove only the second argument to reopen simulated reports without adding another one. The demo never sends alerts. The existing 2020 Lexus NX 300 gasoline profile supports the historical 3D view. Other profiles retain the evidence view.

## Phone tracking and diagnostic evidence

- Core Motion activity and Core Location drive detection. Idle accuracy is reduced until automotive motion or a candidate drive. Significant location changes supplement regular updates with Always access. Background delivery is best effort. Test on device with a locked screen. Activation can miss the beginning of a journey.
- Two valid fixes at least five seconds and 25 metres apart within 35 seconds confirm travel. The speed threshold is 10 km/h with automotive activity or 30 km/h with a stationary or unknown classifier. Walking and cycling cannot start a trip when recognized. These initial heuristics need field calibration.
- Estimate the end from a stationary transition with 20 seconds of walking, five minutes stopped, or 75 seconds stopped after OBD shutdown evidence and lost readings. Recent running or moving vehicle data vetoes phone closure. Continued phone travel survives adapter loss. Losing both sources for five minutes closes an incomplete trip when execution resumes.
- GPS and OBD speed are integrated separately. The estimate with more covered seconds supplies distance and average. GPS gaps over 45 seconds are excluded. GPS coordinates are only saved with route consent. Phone-only trips have no 3D health attribution. Before registration they use a separate local history namespace. Trips recorded under a registered profile are removed with that profile.
- Missing speed does not suppress available diagnostic samples during a phone trip. The speed coverage percentage describes only OBD speed. A reassuring coolant assessment requires four or more readings, a trip of at least 15 seconds and at least half the trip covered by adjacent coolant readings. This is a screening heuristic. Sustained heat and DTC evidence remain actionable even with sparse overall coverage. A lone high sample is described without a sustained warning.
- Driver status is self-reported. Travel labels can be edited without changing sensor evidence. No automatic transit identification, cloud service or risk score is used.

## Adapter recording and fallback

- The app owns one monitor per Garage flow. It uses the existing adapter manager, live manifest and command scheduler. Opening manual diagnostics pauses automatic reads. First discovery needs the foreground. After VIN verification the running app can request reconnection to that same peripheral on disconnect. A new connection must pass VIN verification again. A connected Bluetooth session can receive background events while iOS allows execution. The app has no continuous execution or terminated app relaunch guarantee.
- Adapter-only detection requires a matching Mode 09 VIN and a supported speed signal. Two positive speed samples within 25 seconds confirm movement. On gasoline and diesel profiles, three minutes of observed zero speed and zero RPM confirm a stop. Duration ends at the first sample of that confirmed stop. Long automatic engine stops can still split trips. Vehicles without reliable engine-off evidence require an interruption to close the report.
- In adapter-only mode an interruption resets continuous stop and temperature timers. A gasoline or diesel trip can end automatically at the last stationary reading after 30 seconds of silence following zero speed and zero RPM, or 75 seconds of silence after at least five seconds stationary. These ends are estimates. The app has no Park or ignition signal and can misclassify prolonged signal loss at a traffic light. Earlier monitoring gaps remain incomplete. Saving requires no new VIN check. Otherwise, after five minutes without a valid speed sample, the next execution opportunity closes the trip as incomplete. Distance integrates adjacent speed samples only. The displayed average uses covered seconds. Route recording is off by default. Enable Record trip routes in Settings and grant location access before a drive. GPS acquisition starts at the first movement candidate, stores points only after movement confirmation and pauses when telemetry is interrupted. Points stay in the local trip payload. Earlier drives cannot be reconstructed. The debug demonstration includes a fictional route.
- The SwiftData row is keyed by trip UUID and scoped by vehicle UUID and simulation flag. Start, background transitions, interruptions, code snapshots and completion trigger saves. Periodic checkpoints run approximately every 30 seconds. Abrupt termination may lose the last interval. Completed evidence is immutable. Unregistering clears this vehicle's local trip history, consistent with scan history. The Garage currently retains one registered profile.
- Charts retain at most 600 points plus the final reading per trip. Statistics use all accepted samples. Secondary signals rotate through the supported manifest. Codes are checked at trip start and roughly every two minutes. Existing codes can predate a trip. A warning records the first observation of each code/state and later recurrences following clearance.
- Running coolant readings at or above 110 °C for at least 10 seconds and three samples trigger a provisional review prompt. This generic threshold requires vehicle calibration. Module voltage is descriptive. The catalog provides no ignition, direct fuel rate or tire pressure. A clear code check alone never implies normal component health.

## Physical validation

- Before registration test phone-only trips, walking, passenger rides and a long red light. Reopen a tagged report after registration. Repeat with route storage off and inspect the payload for absence of coordinates.
- Start by phone, connect a matching adapter mid-drive, lose it for more than five minutes while moving, then walk away. Verify one trip, separate OBD coverage and no walking route past parking.


1. Verify VIN matching, supported PIDs, adapter latency, and refusal of a mismatched vehicle while parked.
2. Compare a drive with the dashboard odometer. Check stopped traffic, automatic stop/start, prolonged idle and ignition-off adapter power loss. Inspect results after parking.
3. Repeat with a locked phone and Bluetooth interruptions shorter and longer than five minutes. Verify the actual iOS wake behavior, coverage gaps, reconnect, battery use and one saved report. Relaunch after termination.
4. Check manual scan and Live Data handoff while parked. Verify the historical scene leaves Garage warnings unchanged.
5. Verify denied, disabled and granted notification paths. Open a delivered alert after a confirmed stop from both running and cold app states. Interrupted sessions should stay silent.

## Field diagnostics (route-2)

Check Settings for the recorder label, location authorization and precise accuracy. Enable Automatic trips, Detect trips with iPhone and Record trip routes for a combined drive. Test once with the app visible and once with the phone locked. Start the test before moving and review it only after parking. Note whether Quick Scan was used while parked, whether the phone was locked and whether you walked away. Never use the phone while driving.

Open Trip History → report → Export trip diagnostics. Save each JSON with a distinct name. The local file contains relative times, signal counts, location delivery and rejection counters, last OBD speed and RPM, and end reason. It excludes coordinates, absolute timestamps, VIN, identifiers and free-form provider errors. Review before sharing. Old reports lack capture counters. Missing historical GPS points cannot be regenerated.

A GPS speed estimate can be unusable even when its coordinates are valid. For an active trip the map accepts chronological fixes up to 180 seconds late with horizontal accuracy within 50 m, separated by at least 10 m. Live phone detection keeps its stricter filters. A temporary adapter pause does not stop requested route recording. Points beyond the finalized end are discarded. A continuous speed interval ending in signal loss is shown as an estimated end. The original completion flag and end reason remain available.
