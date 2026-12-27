# CarPal

CarPal is an iPhone app that turns drives into plain-language vehicle health reports. Review the latest drive in Trip History, follow the recorded route, and explore what the car reported through an interactive 3D model.

New drives retain the device time zone and UTC offset at departure and arrival for future comparisons. These reflect device settings, which can differ from local road time. Older trips keep missing zones unknown. Report formatting is unchanged.

Open **Trip History** and choose a report. **Habits** maps recorded speed changes and long stops when you select Driver. **Health** shows car warnings and 3D inspection. **Efficiency** shows distance and available fuel estimates. Driving insights compares confirmed driver events through the same time last week. Older driver trips without saved event counts are checked automatically from retained speed readings. The report shows how much could be checked. Gaps can hide events. Opening a report leaves the original recording untouched. See [saved trip coverage](docs/screenshots/legacy-habits-coverage.png) and [the weekly comparison](docs/screenshots/legacy-habits-week.png).

<p align="center">
  <img src="docs/screenshots/habits-map.png" width="30%" alt="Simulated driving events">
  <img src="docs/screenshots/habits-focus.png" width="30%" alt="Focus on one event">
  <img src="docs/screenshots/habits-week.png" width="30%" alt="Weekly event counts">
</p>

<p align="center">
  <img src="docs/screenshots/garage.png" width="30%" alt="Garage with the 3D NX 300 and monitoring readiness">
  <img src="docs/screenshots/trip-report.png" width="30%" alt="Simulated trip with an engine temperature warning and route">
  <img src="docs/screenshots/trip-inspection.png" width="30%" alt="Historical engine inspection on the 3D vehicle">
</p>

*Simulator screenshots show synthetic vehicle data. [Compact Garage on iPhone SE](docs/screenshots/garage-compact.png).*

<p align="center">
  <img src="docs/screenshots/garage-actions.png" width="30%" alt="Garage action menu beside Settings">
  <img src="docs/screenshots/trip-history.png" width="30%" alt="Latest report in Trip History">
</p>

## What you can do

- Rotate, tilt and zoom the Lexus NX 300. Enable interactive mode to inspect the engine, electrical system, emissions and tires.
- From Garage, tap **••• → Trip History**. The newest report appears first under **Latest trip**. Use the menu on each card to choose Driver, Passenger, Transit or Unconfirmed. A read-only Apple Maps preview shows the saved path. A ring and checkered flag mark the first and last recorded locations, which may differ from the actual endpoints. Tap the map to open the report. Map labels depend on zoom and tile availability. Combine travel type, minutes and kilometres in **Filters** to narrow the list without changing Driving insights. Review detected events, sensor charts, coverage and next steps. Component evidence belongs to the dated trip.
- Enable automatic trips, optional iPhone motion detection, route recording and report notifications in Settings. Tag trips as driver, passenger or transit. Pan and zoom saved routes.
- Open **••• → Advanced Tools** for trouble codes, emissions readiness, freeze frames, live data and Mode 06 self-tests. These tools share the Bluetooth adapter with trip monitoring.

Trip reports replace Quick Scan and its history screen. Older saved scan records remain local and are excluded from trip assessments.

## Vehicle Capability Scan

With the adapter connected and the car parked, open **••• → Advanced Tools → Vehicle Capability Scan → Start scan**. The scan checks all eight standard live-data support pages, tries each listed reading, and makes additional fuel checks. Open **All readings** for individual results. A reply means the car answered during this check. Some responses still need interpretation before CarPal can use them on trips.

Choose **Export scan** before leaving to save a local JSON file with the scan time, discovery pages, requests and matching response bytes. The file excludes vehicle identity and GPS. The scan uses read-only commands.

<p align="center">
  <img src="docs/screenshots/capability-complete.png" width="30%" alt="Simulated fuel and capability results">
  <img src="docs/screenshots/capability-expanded.png" width="30%" alt="Listed readings and extra fuel checks">
</p>

For the registered 2020 Lexus NX 300 gasoline profile, the same parked Capability Scan automatically tries four additional Toyota/Lexus requests. The existing scan export includes the matched fuel signal (7C0 / 2129), odometer (701 / 220103), injection volume (700 / 221017) and port injection time (700 / 221018) evidence, including each reading time and outcome. These are experimental raw readings. A dashboard range command and the fuel signal's NX-specific interpretation remain unverified. Note the dashboard range and average fuel economy at the time of the scan to compare offline. Other vehicles use the standard scan. See [the field investigation](docs/design/M2.6/range-validation-v2/README.md). [Simulator preview](docs/screenshots/capability-lexus-readings.png) · [Sample scan export](docs/design/M2.6/range-validation-v2/native-evidence/standard/R14-reply-export.json).

## Garage readings and weather

Garage shows the last reported fuel level estimate and odometer for the selected car. Values include their reading times, and manually entered mileage is identified when car mileage is unavailable. The existing Drive monitoring widget continues to show connection and setup status.

Enable **Local weather** in Garage to see conditions near the phone. Weather is optional, uses separate consent, and sends approximate coordinates to [Open-Meteo](https://open-meteo.com/) while the Garage is active. Open-Meteo's free service is for non-commercial use. CarPal does not send VINs, trip history or routes with the weather request. Tap the conditions to turn weather off. See the [reviewed design](docs/design/M2.6/garage-status-v1/README.md).

## Distance and fuel costs

Open **Trip History → Driving insights → This week** for the local calendar week so far. Fuel used and estimated cost accumulate over eligible drives with coverage and provisional warnings when applicable. Finished trips count by start date, including unconfirmed trips with vehicle readings. Passenger, transit and phone-only trips stay out. Open an individual trip to see its own recorded distance and any available fuel estimates.

Choose **Fuel price → Regional average** on a trip or **Set fuel price → Regional average** in weekly insights once when fuel readings are available. Select the Ontario market and fuel grade you use. CarPal downloads the same [Ontario weekly survey](https://data.ontario.ca/en/dataset/fuels-price-survey-information) for all regions and matches prices to trip dates locally. No route, VIN or trip date is sent. Estimates use a survey no more than eight days old at the time of the drive, with two years of history. Cached prices can work offline. Changing market or grade updates the estimates across history. Contains information licensed under the Open Government Licence – Ontario.

Alternatively choose **My price**. Enter Canadian dollars per litre, such as 1.659, and the first date it applies. Prices stay on-device per vehicle. A new entry applies until the next dated price. The estimate values the fuel used, regardless of when it was purchased. A missing applicable price hides the cost. Incomplete estimates cover only sampled sections.

Open **Trip History → a completed drive → Efficiency**. CarPal prefers direct engine fuel rate (015E). For gasoline vehicles without advertised 015E it checks for vehicle fuel rate (019D). The second word is provisionally interpreted as 0.02 grams per second per count. Conversion assumes 730 grams per litre. These estimates and costs are unverified on the Lexus NX 300. Weekly totals include valid saved provisional estimates and display an accuracy warning when any contributing drive uses 019D. Direct and provisional amounts from separate drives are included once each. The tank gauge (012F) and fuel type (0151) provide context only. Gasoline does not identify the grade.

In **Efficiency**, the summary shows distance, fuel used, estimated cost and L/100 km when available. Tap the **Fuel price** row to set or change the price. Expand **Trip details** for the trip breakdown, engine temperature and readings before driving. Switch between Time, Fuel and Cost. Select a slice or row to inspect its share. Tap the centre to reset the selection. Fuel and Cost show the idling share in the centre. Observed idling between movements is included in recorded fuel. Other use includes transitions and driving. Unclassified time includes gaps and changes of state. Partial fuel coverage can hide the share chart. Select a point on Engine temperature or use its arrows. The 80°C reference measures elapsed time from trip recording and carries no diagnostic meaning.

**Before driving** shows the observed portion of stationary engine operation immediately before departure. Enable automatic trips and connect the adapter before starting the engine. Collection requires a verified vehicle connection, compatible engine runtime, speed and RPM readings. Fuel requires supported rate readings. The first reported runtime indicates how much of startup may have been missed. Stops before departure stay separate from driving totals, weekly totals and the existing trip fuel export. No historical values are invented. Real-world sampling and Lexus fuel accuracy remain under evaluation. [M2.6.2 design](docs/design/M2.6.2/README.md)

Use **Export fuel data** and choose a destination in Files. The JSON contains elapsed times, retained vehicle readings, sampling gaps and fuel totals. It excludes VINs, trip identifiers, absolute dates and route coordinates. Speed and engine activity can still reveal driving patterns. On long drives the app retains fewer individual readings. The totals use the original eligible intervals. Older trips cannot gain readings retroactively. See the [recording and export notes](docs/design/M2.6/fuel-v3/README.md).

Light mode [estimate](docs/screenshots/fuel-provisional-light.png) and [readings](docs/screenshots/fuel-readings-light.png) · Compact dark mode [estimate](docs/screenshots/fuel-provisional.png) and [readings](docs/screenshots/fuel-readings.png) · [Sample export](docs/design/M2.6/fuel-v3/native-example.json)

For a debug preview, use `-useMockAdapter -temporaryHistory -simulateTrip -simulate019D -fuelPriced`. Add `-fuelGap` for partial coverage or `-fuelUnavailable` for context only. Use `-simulateFuel` instead of `-simulate019D` for the original direct-rate demo. Simulated prices and history are separate from real vehicles.

<p align="center">
  <img src="docs/screenshots/fuel-week.png" width="30%" alt="This week with a saved manual price">
  <img src="docs/screenshots/regional.png" width="30%" alt="Automatic Ontario fuel price selection">
  <img src="docs/screenshots/automatic-price.png" width="30%" alt="Trip estimate from a dated regional price">
</p>

## Weekly driving insights

Open **••• → Trip History → Driving insights**. Choose **Driver** on each trip card where you drove. The 30-day trends section covers the 30 days ending at the start of this local week. The share of drives under ten minutes appears alongside the previous 30 days once each period has five driver trips. Changing a travel label updates the next view.

CarPal groups repeat warnings across checked drives even when the driver is unknown. One stored warning may appear more than once. Phone-only, passenger and transit trips are excluded. Closely spaced readings can show time stopped with the engine running. Recording usually starts after movement, so pre-drive waiting may be unavailable. With saved routes, the app can show typical duration for a repeated journey on at least three days. All comparisons stay on the phone.

For a temporary Debug preview use `-useMockAdapter -simulateTrip -simulateInsights -temporaryHistory`. The temporary store starts empty on each launch. Register the simulated car once per preview. Omit `-simulateInsights` to see sparse history.

<p align="center">
  <img src="docs/screenshots/driving-insights.png" width="30%" alt="30-day profile with a repeated warning">
  <img src="docs/screenshots/insights-warning.png" width="30%" alt="Warning dates and estimated stops on a compact screen">
  <img src="docs/screenshots/insights-empty.png" width="30%" alt="Light theme before the first eligible drive">
</p>

## Comparing drives

In **Trip History**, open a vehicle report and select **Health → Sensor details → Compare drives**. Choose the preceding 7, 30, 90 or 365 days. An old report uses the date of that drive. The feature reads saved data locally and leaves live warnings unchanged.

CarPal compares moving, warm-engine readings in the same speed range. Coolant temperature, running voltage, engine load and short- and long-term fuel adjustments qualify separately. Each metric needs at least three earlier comparable drives. Each drive contributes one median, so a long drive cannot dominate the comparison. Passenger, transit and phone-only trips are excluded. A change from usual is descriptive and cannot establish a fault. [Comparison rules](documents/Impl/M2.md)

<p align="center">
  <img src="docs/screenshots/baseline-closed.png" width="30%" alt="Comparison with a separate high temperature warning">
  <img src="docs/screenshots/baseline-open.png" width="30%" alt="Simulated 30-day comparison in Sensor details">
  <img src="docs/screenshots/baseline-week.png" width="30%" alt="Insufficient earlier drives in the 7-day window">
</p>

## Run locally

Open CarPal.xcodeproj in Xcode, resolve Swift package dependencies and run the CarPal scheme on an iPhone or simulator. The app uses SwiftUI, SwiftData, Core Bluetooth, Core Motion and MapKit. The Python prototype is optional.

### Simulator demo

Use a dedicated simulator. Under **Product → Scheme → Edit Scheme → Run → Arguments**, enable these separate launch arguments in Debug.

- `-useMockAdapter` enables the simulated adapter and vehicle registration.
- `-simulateTrip` adds a simulated trip with a temperature warning.
- Add `-simulateBaseline` alongside `-useMockAdapter -simulateTrip` for four simulated earlier drives in the 30-day window. These never contribute to real reports.
- Optionally add `-mockScanScenario` followed by `lowTirePressure` to exercise the tire demo.

Complete registration with the simulated Lexus, then open Trip History. Disable the demo arguments before testing with a real vehicle.

### Physical vehicle

The initial target is a 2020 Lexus NX 300 and a Veepeak OBDCheck BLE adapter. While parked, plug in the adapter, turn on the ignition and complete vehicle registration. Keep your existing registration when updating CarPal. Vehicle identification uses bundled data with optional NHTSA lookup.

### Set up automatic monitoring once

**Drive setup** opens once when you save a new registration. You can choose **Enter Garage** without granting optional permissions. Returning users go straight to the garage. Tap the monitoring card header for **Monitoring status**. The red and yellow stages include a shortcut to **Settings**. To connect manually, open **Settings → Drive monitoring → Connect OBD-II adapter** while parked. Tap any checkpoint to see what it means.

<p align="center">
  <img src="docs/screenshots/drive-onboarding.png" width="30%" alt="One-time drive setup after vehicle registration">
  <img src="docs/screenshots/adapter-settings.png" width="30%" alt="Adapter connection in Settings">
  <img src="docs/screenshots/monitor-status.png" width="30%" alt="Monitoring status and optional permissions in demo mode">
</p>

**Red · Setup** means neither source is ready. **Yellow · Partial** identifies phone-only tracking, adapter-only readings or limited phone access. **Green · Full** means both sources are ready. A saved adapter still needs to reconnect and match the VIN before vehicle readings can be recorded. Off and demo states are neutral.

Simulator previews with mock readiness

<p>
  <img src="docs/screenshots/stage-setup.png" width="30%" alt="Setup required">
  <img src="docs/screenshots/tip-phone.png" width="30%" alt="Phone-only monitoring explanation">
  <img src="docs/screenshots/stage-full.png" width="30%" alt="Full monitoring ready">
</p>

1. In Settings turn on **Automatic trips**. With the car on, let CarPal verify the VIN and check for **Adapter saved**. Existing users can do this without registering again.
2. For phone-only fallback turn on **Detect trips with iPhone**. Allow Motion & Fitness and precise location. Use **Request Always location access** for background trip detection. Saving the route is optional and separate.
3. Leave CarPal installed and avoid swiping it away. With Bluetooth off, the phone can still detect travel if authorized. OBD samples resume only after a connection and matching VIN. Phone-only trips cannot identify the vehicle or driver with certainty.
4. To replace a saved adapter, unplug the old one first and select **Change adapter**. Connect the new one while parked. Unregistering the vehicle clears the binding.

Core Bluetooth can keep a pending connection to a known peripheral. This build does not enroll the adapter through AccessorySetupKit. [Apple’s iOS 26 relaunch rules](https://developer.apple.com/documentation/technotes/tn3115-bluetooth-state-restoration-app-relaunch-rules) limit Bluetooth-triggered relaunch after termination. Reopen CarPal if the adapter identity changes, the app was force-quit or monitoring does not resume. See the [physical test checklist](documents/Impl/Background_OBD.md).

### Reviewing a field drive

After parking, open the report in **Trip History** and select **Export trip diagnostics**. The [M1.2 field checklist](documents/Impl/Background_OBD.md#m12-first-field-trial) explains how to distinguish background vehicle readings from phone tracking and review sampling gaps locally with `python3 tools/trip_review.py EXPORT.json`. Physical background reliability remains under test.

## Verification

Run the unit and UI schemes with an installed simulator destination.

```sh
xcodebuild -project CarPal.xcodeproj -scheme CarPal -destination 'platform=iOS Simulator,name=iPhone 17 Pro' test
xcodebuild -project CarPal.xcodeproj -scheme CarPal-UI-QA -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -parallel-testing-enabled NO test
```

## Limits and privacy

CarPal supports one registered vehicle. Trips and optional GPS routes are stored locally. Unregistering removes the vehicle's trips and saved diagnostics. Phone-only travel records are separate. Background execution, poor GPS reception and interrupted adapter connections can leave gaps. Phone motion cannot establish vehicle health. Available sensors vary by vehicle, and the tire pressure demo uses simulated values.

See [automatic trip reports](documents/Impl/Automatic_Trip_Reports.md) and [trip assessment](documents/Impl/Trip_Assessment_V2.md) for implementation notes.

### Testing driving events in Debug builds

Tap a yellow [route dot](docs/screenshots/stop-overview.png) or a time chip to zoom to an event. Tap the enlarged icon for [details](docs/screenshots/stop-tooltip.png). **Fit route** restores the overview. Events at the same location may share a dot. Select their individual times to inspect them. **No GPS** opens details without moving the map.

Long stops use the first fix during the stop or a fix up to three seconds before it. If neither exists, CarPal can estimate the location from two fixes within 12 seconds on either side of the stop and within 30 metres of each other. Older trips need enough saved readings to recover the stop interval. Posted speed limits are unavailable.

In a saved vehicle trip marked **Driver**, open **Habits → Preview more events** to try more sensitive checks on saved readings. [Preview counts](docs/screenshots/preview-counts.png) show events first. Tap ⓘ for [counting rules and coverage](docs/screenshots/counts-help.png). Switch it off or leave Habits to return to normal. The preview never changes recorded events or weekly comparisons.
