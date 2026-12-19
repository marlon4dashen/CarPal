# CarPal

CarPal is an iPhone app that turns drives into plain-language vehicle health reports. Review the latest drive from the garage, follow the recorded route, and explore what the car reported through an interactive 3D model.

<p align="center">
  <img src="docs/screenshots/garage.png" width="30%" alt="Garage with the 3D NX 300 and trip history">
  <img src="docs/screenshots/trip-report.png" width="30%" alt="Simulated trip with an engine temperature warning and route">
  <img src="docs/screenshots/trip-inspection.png" width="30%" alt="Historical engine inspection on the 3D vehicle">
</p>

*Simulator screenshots show synthetic vehicle data.*

## What you can do

- Rotate, tilt and zoom the Lexus NX 300. Enable interactive mode to inspect the engine, electrical system, emissions and tires.
- Open **Trip History** or tap the latest drive in the garage. Review detected events, sensor charts, coverage and next steps. Component evidence belongs to the dated trip.
- Enable automatic trips, optional iPhone motion detection, route recording and report notifications in Settings. Tag trips as driver, passenger or transit. Pan and zoom saved routes.
- Open **Advanced Tools** with the wrench for trouble codes, emissions readiness, freeze frames, live data and Mode 06 self-tests. These tools share the Bluetooth adapter with trip monitoring.

Trip reports replace Quick Scan and its history screen. Older saved scan records remain local and are excluded from trip assessments.

## Run locally

Open CarPal.xcodeproj in Xcode, resolve Swift package dependencies and run the CarPal scheme on an iPhone or simulator. The app uses SwiftUI, SwiftData, Core Bluetooth, Core Motion and MapKit. The Python prototype is optional.

### Simulator demo

Use a dedicated simulator. Under **Product → Scheme → Edit Scheme → Run → Arguments**, enable these separate launch arguments in Debug.

- `-useMockAdapter` enables the simulated adapter and vehicle registration.
- `-simulateTrip` adds a simulated trip with a temperature warning.
- Optionally add `-mockScanScenario` followed by `lowTirePressure` to exercise the tire demo.

Complete registration with the simulated Lexus, then open Trip History. Disable the demo arguments before testing with a real vehicle.

### Physical vehicle

The initial target is a 2020 Lexus NX 300 and a Veepeak OBDCheck BLE adapter. While parked, plug in the adapter, turn on the ignition and complete vehicle registration. Enable automatic trips and grant the permissions for the features you choose. Vehicle identification uses bundled data with optional NHTSA lookup.

## Verification

Run the unit and UI schemes with an installed simulator destination.

```sh
xcodebuild -project CarPal.xcodeproj -scheme CarPal -destination 'platform=iOS Simulator,name=iPhone 17 Pro' test
xcodebuild -project CarPal.xcodeproj -scheme CarPal-UI-QA -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -parallel-testing-enabled NO test
```

## Limits and privacy

CarPal supports one registered vehicle. Trips and optional GPS routes are stored locally. Unregistering removes the vehicle's trips and saved diagnostics. Phone-only travel records are separate. Background execution, poor GPS reception and interrupted adapter connections can leave gaps. Phone motion cannot establish vehicle health. Available sensors vary by vehicle, and the tire pressure demo uses simulated values.

See [automatic trip reports](documents/Impl/Automatic_Trip_Reports.md) and [trip assessment](documents/Impl/Trip_Assessment_V2.md) for implementation notes.
