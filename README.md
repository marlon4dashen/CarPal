# CarPal

CarPal is an iPhone app that turns standard OBD-II data into a cautious,
plain-language vehicle health summary for non-technical drivers.

<p align="center">
  <img src="CarPal/Assets.xcassets/LexusNX2020.imageset/lexus-nx-2020.png" width="720" alt="Lexus NX vehicle artwork used by CarPal">
</p>

## MVP

- Require an initialized Veepeak OBD session before registering one vehicle.
- Read VIN and available ECU identity through OBD Mode 09.
- Confirm model year and select the vehicle from a bundled catalog offline.
  Optional direct NHTSA VIN lookup requires confirmation before sharing VIN
  and model year.
- Unregister the saved vehicle and clear its scan history to restart registration.
- Check and connect to a Veepeak OBDCheck BLE adapter using CoreBluetooth.
- Initialize an ELM327 session and retrieve standard Mode 01 and Mode 03 data.
- Switch between guided scans and standalone diagnostic tools from Vehicle Home.
- Independently read confirmed, pending, and permanent trouble codes plus
  emissions-readiness monitor state.
- Retrieve freeze-frame snapshots, browse supported PIDs, graph bounded live
  samples, and interpret known Mode 06 records locally.
- Run a stationary Quick Scan that reports evidence, confidence, and a next
  action. Review completed Quick Assessments in local scan history.
- Store vehicle and scan data locally with SwiftData.

The initial hardware target is a 2020 Lexus NX 300, an iPhone, and a Veepeak
OBDCheck BLE adapter. A real-device scan has completed successfully; broader
hardware validation is ongoing.

## Tech Stack

- Swift 6 and SwiftUI
- CoreBluetooth
- SwiftData
- Swift Testing
- Versioned bundled diagnostic catalogs
- iOS 17+

## Run Locally

1. Open `CarPal.xcodeproj` in Xcode.
2. Select the CarPal target and configure your signing team.
3. Choose an iPhone or iOS Simulator and run the `CarPal` scheme.
4. On a real iPhone, plug in the Veepeak adapter, turn on the ignition,
   and complete OBD registration before starting a scan.

Xcode runs the app on iPhone or Simulator with its bundled diagnostic data.
The Python prototype in `backend/` serves as a reference.

Run the automated tests with:

```sh
xcodebuild -project CarPal.xcodeproj \
  -scheme CarPal \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  test
```

The `CarPal-UI-QA` scheme runs the Quick Assessment journey through the app
screens. Use a dedicated simulator to exercise first-time registration and
keep the test vehicle and history separate from your own.

### Simulator Mock Registration

In **Product > Scheme > Edit Scheme > Run > Arguments**, enable:

```text
-useMockAdapter
```

Delete the app from the simulator first if a vehicle is already saved. This
argument runs the same registration gate with deterministic adapter and VIN
fixtures. Complete registration through the `vehicleReady` gate.

For Quick Scan, add `-mockScanScenario` and its value as separate launch
arguments. Supported values are `healthy`, `serviceSoon`, `incompleteData`,
and `moving`. With the adapter ready, open **Quick Scan** and confirm that the
vehicle is parked.

## Current Limitations

- The MVP supports one vehicle and one adapter family.
- Health Scan eligibility is currently enabled only for the versioned 2020
  Lexus NX 300 diagnostic profile.
- Quick Assessment is a short OBD snapshot. Milestone 9 covers continuous
  Health Scan on the pilot vehicle.
- Physical verification of the migrated diagnostic flows is still open.

See [Project Brief](documents/PROJECT_BRIEF.md) for product scope and
[Implementation Plan](documents/Impl/Implementation.md) for architecture and
milestone details.
