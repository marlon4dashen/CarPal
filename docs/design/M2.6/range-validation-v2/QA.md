# DD2 independent native QA

App source revision is SHA-256 `e993d16e0ea7c44de914974e9619b6086531bf4e263d2812427bd5aa369f3507` of `git diff HEAD -- CarPal` in the isolated trial. UI test source SHA-256 `ed85d54aa7246ec880b23616fff3792668fefe577b6dde19127b034e722903e1`. Scheme CarPal-UI-QA built successfully against iOS 26.5 (arm64 simulator). Runs on iPhone 17 (standard) and CarPal-Compact-UX (compact) executed with the same build and synthetic mock fixtures. Test results are tracked as they become available.

| Row | Native QA verdict and evidence |
|---|---|
| R01 | Both UI journeys passed. Compact standard JSON exported through Files and independently inspected: [R01 standard export](native-evidence/compact/R01-standard-export.json). 10 listed, 12 replies from 21 checks; no enhanced section or identity/location/range/transcript fields. Baseline command trace pending independent transport tests. |
| R02 | Light and dark status assertions passed on standard and compact, with retained standard fuel and unavailable range. |
| R03 | Both sizes and themes reached one-tap results after visible progress, with standard fuel data and unavailable dashboard range. [Compact dark report](native-evidence/compact/dark-R03-R15-outcome.png). |
| R04 | Named information button measured at least 44 × 44 points on both sizes/themes. Opening and dismissing it preserved the report. Largest Dynamic Type passed on Pro. Actual VoiceOver focus remains open. [Large text help](native-evidence/standard-pro/accessibility-R04-help.png). [Standard light help](native-evidence/standard/light-R04-help.png). |
| R05 | Light and dark reports and No data this time displayed on both sizes. |
| R06 | Light and dark reports and Unreadable reply displayed on both sizes. |
| R07 | Light and dark reports and Request declined displayed on both sizes. |
| R08 | Initial acceptance expected Scan complete and failed because timeout invalidated the adapter. AC2 requires reconnect whenever synchronization is uncertain. Live screenshot confirms retained report and reconnect prompt. Corrected test passed the timeout and disabled Scan again assertions on Pro, standard and compact. [Pro timeout](native-evidence/standard-pro/light-R08-timeout.png). |
| R09 | Stop stayed stopped through the test wait on both sizes/themes. [Compact stopped](native-evidence/compact/light-R09-stopped.png). |
| R10 | Both sizes showed connection lost and disabled retry. [Compact disconnected](native-evidence/compact/light-R10-safety.png). |
| R11 | Passed on both simulators. Operator stopped guidance present and no dashboard range result. The independent transport suite passed 170 unit tests, including restoration, timeout, cancellation and motion. Garage and full lifecycle coverage pending. |
| R12 | Both sizes showed speed unknown and ended the scan. [Standard speed unknown](native-evidence/standard/light-R12-safety.png). |
| R13 | Files dismissal retained the report on both sizes and themes. |
| R14 | Explicit native Save passed on both sizes and themes. Both exports contain four exact matched frames with per-request UTC timestamps and simulated marker. Standard and enhanced data are separate, and no VIN, location, transcript or range field appears. [Standard JSON](native-evidence/standard/R14-reply-export.json) · [Compact JSON](native-evidence/compact/R14-reply-export.json). |
| R15 | Direct retry completed on both sizes/themes. The isolated Pro run confirmed a fresh start after going back through Garage and Advanced Tools. [Reopened scan](native-evidence/standard-pro/light-R15-reopened.png). |
| R16 | Timeout and mixed-save tests passed in both themes on standard and compact and in light mode on Pro. Verified four ordered outcomes (received, no data, declined, unreadable), timestamped requests and only matched response bytes where applicable. [Standard mixed JSON](native-evidence/standard/R16-mixed-export.json) · [Compact mixed JSON](native-evidence/compact/R16-mixed-export.json). |

Physical vehicle transport, dashboard correlation and actual vehicle signal interpretation remain open. No iPhone installation or field test was part of these simulator runs.

The combined reply test reached report, help, Files dismissal and Files save on both sizes and themes. Its initial reopen step expected the Advanced Tools sheet to remain open, while Back returned to Garage. A corrected isolated native check navigated through Garage and passed the fresh-entry assertions.
