# Why the December 26 export lacks Lexus readings

Most likely the manually deployed Garage build replaced the earlier Lexus trial on the phone. Times below are local, UTC−05. The export lacks a build identifier and profile decision, so attribution remains provisional.

| Time | Evidence |
|---|---|
| 10:38 | The separate Lexus trial was installed from the range checkout. |
| 12:24 | Xcode recorded a successful CarPal build and run on a physical iPhone 17 Pro. The cached local device binary contains GarageStatusView and GarageWeatherView and lacks the Lexus progress text, clusterEligible and ATSH7C0. The separate range binary has the opposite markers. |
| 13:16 | A completed real scan has 55 replies from 60 standard checks and no cluster field. |
| 18:00 | Merge f418c3d combined the two features in local master. |

In [CapabilityScan](../../../CarPal/Scan/CapabilityScan.swift), an eligible completed scan creates cluster even for an unsupported protocol. Missing cluster therefore provides no evidence that the car rejected any of the four requests. The other explanation on a combined build is an eligibility skip. [Vehicle matching](../../../CarPal/Features/VehicleHome/NX300VehicleExploreView.swift) requires Lexus, NX, 2020, NX 300 and Gasoline. [Profile matching](../../../CarPal/ContentView.swift) requires a VIN and accepts an empty profile ID or the enabled lexus-nx300-2020-na profile with matching version (currently 1.0.0).

Repeat while parked on a build containing the merge. Check for Lexus readings on the results page and four outcomes in the export. Record the dashboard range and average consumption at the same time. If still absent, inspect the saved profile match without changing registration. A future export should include a feature revision and skip reason without identity or coordinates.
