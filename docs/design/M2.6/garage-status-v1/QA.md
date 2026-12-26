# Native independent QA

Baseline app revision `742ba32`; approved design `ed68601`. Latest app-only fingerprint supplied by the implementation lead is `ceeb4e1aaf45d6710e1e76733a06e3870640f5b2ecf11eaa101b10fabb75900f` (SHA-256 over sorted changed/untracked CarPal file paths, NUL, file bytes, NUL).

Native evidence uses XCUITest with synthetic adapter and in-memory history on iOS 26.5. Standard device: iPhone 17 Pro (`5B5C4A54-FA9A-4311-9EE3-5D62F5BF4440`). Compact device: CarPal-Compact-UX (`7D5CF1CA-8017-456F-A7B0-EC8356F30AE8`). Full-screen attachments and test result outcomes are recorded under [native-evidence](native-evidence). The approved Open-Meteo provider replaces Apple Weather in L06.

The test suite is under `CarPalUITests/NX300Vehicle3DJourneyTests.swift`, through the existing CarPal-UI-QA scheme. Build command:

```sh
xcodebuild -project CarPal.xcodeproj -scheme CarPal-UI-QA \
  -destination 'platform=iOS Simulator,id=5B5C4A54-FA9A-4311-9EE3-5D62F5BF4440' \
  -derivedDataPath /tmp/CarPalGarageStatusQA build-for-testing
```

## Open verification boundaries

- Existing app supports a single registered vehicle profile, so G04's UI picker workflow is unavailable. Isolated vehicle/mode storage tests are separate from a multi-profile native interaction.
- Weather simulation deliberately never requests or shares location. L01/L02/L04/L05 fixture screenshots are evidence for the in-app states only; they do not verify actual system permission, network, or provider attribution navigation. L03 permission denied/recovery and L06 provider attribution therefore remain open.
- Large Dynamic Type is exercised with a launch accessibility content-size override. VoiceOver announcements and focus behavior require additional device testing.
- Runtime calendar rollover, live adapter readings, cross-profile price persistence and old-trip data migration require additional evidence beyond the synthetic UI fixture.

## Workflow results

Native test execution is in progress; row conclusions will be updated from test logs and exported evidence.
