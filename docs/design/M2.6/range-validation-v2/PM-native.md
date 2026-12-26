# DD2 native product review · AC2

Review scope is the [16 workflows](workflows.md) against the [frozen prototype](index.html), SHA-256 `0a52d32dc6dcd70c80db0db8d52264282687eca3a2287fdb63f4c4183953caa0`. Isolated app diff SHA-256 `e993d16e0ea7c44de914974e9619b6086531bf4e263d2812427bd5aa369f3507` from `git diff HEAD -- CarPal`. [Independent QA](QA.md) and [simulator captures](native-evidence/) provide row evidence. See [native UX review](UX-native.md) for screen coverage and outstanding checks.

The 16:57:07 CarPal XCTest bundle on 24 Dec 2026 records 170 passes, zero skipped and zero failed. I checked the summary and reviewed the [transport assertions](../../../../CarPalTests/CapabilityScanTests.swift). They cover standard-only traffic, protocol rejection, four single addressed requests with fresh speed checks, response matching, cancellation cleanup, motion between requests, restoration failure and timeout. These establish behavior with a test executor. They cannot establish physical adapter compatibility or the meaning of any raw value.

## Decisions

- Keep the original Start scan and Scan again actions. The eligible car gets the checks automatically. Separate raw evidence from standard sensor counts. No new permission, switch or automatic export.
- R08 has a safety constraint. A transport timeout can leave the adapter out of sync. Preserve the timeout outcome, stop further checks and require reconnection before retry. The mock's immediate retry only applies to a usable session. See [transaction boundaries](architecture.md).
- Keep dashboard range unavailable. The driver can compare the scan time with a separately recorded dashboard reading. No confirmed range signal, vehicle-specific fuel calibration or field correlation exists.

## Row decisions

The table records product behavior observed in the native tests. Pass applies to the named behavior only. Final acceptance requires independent QA and UX evidence on the same revision for every row. The original Outcomes tests failed at the timeout expectation. The initial ReplyAndRetry automation failed to locate Cancel. The corrected run reached both Files returns on both sizes before failing at navigation back into the scan. Assertions reached earlier in these runs establish individual observations only.

| ID | PM assessment | Evidence and limits |
|---|---|---|
| R01 | Pass | Both OtherCar runs retained standard list, save and immediate retry. [Standard JSON](native-evidence/compact/R01-standard-export.json) omits Lexus data. |
| R02 | Pass | Unsupported connection retained standard report. Protocol rejection test stops at ATDPN. |
| R03 | Pass | One start reached an unavailable range result. The command trace verifies the four requests and restores standard addressing. |
| R04 | Open | Named 44-point help target opens and dismisses. testRangeDD2LargeText passed at Accessibility XXXL in 46.3 seconds. Actual VoiceOver focus return remains unverified. |
| R05 | Pass | No data displayed. The mixed export confirms this encoding. The standalone status was exercised on both sizes and themes. |
| R06 | Pass | Unreadable status and malformed parser cases observed. The mixed export confirms this encoding. The standalone status was exercised on both sizes and themes. |
| R07 | Pass | Rejection displayed and negative reply recognized. The mixed export confirms this encoding. The standalone status was exercised on both sizes and themes. |
| R08 | Pass | Selective TimeoutAndMixed run passed with reconnect, retained timeout and disabled retry. Additional device runs are tracked in QA. |
| R09 | Pass | Stop persisted beyond simulated completion. The transport cancellation test restored addressing without a subsequent probe. |
| R10 | Pass | Both Safety runs confirmed connection loss and disabled retry. |
| R11 | Pass | Both Moving runs prompted parking. A separate motion test stopped after the first enhanced request when speed changed. |
| R12 | Pass | Both Safety runs showed speed uncertainty and no completed scan. |
| R13 | Pass | Both sizes in both themes reached R13-return after cancelling Files and could start a fresh export. |
| R14 | Pass | Save returned in both themes on both sizes. Inspected [standard](native-evidence/standard/R14-reply-export.json) and [compact](native-evidence/compact/R14-reply-export.json) saved files. Four matching replies have timestamps and outcomes. No VIN, location, inferred range or raw adapter transcript. |
| R15 | Pass | Direct retry reached the Lexus report. After the original navigation failure, testRangeDD2Reopen passed in 43.5 seconds. [Fresh entry](native-evidence/standard-pro/light-R15-reopened.png) has no prior result or extra switch. |
| R16 | Pass | The [mixed export](native-evidence/standard-pro/R16-mixed-export.json) matched the four visible outcomes. No bytes were invented for missing or malformed data. |

Across the 16 rows, 15 product behaviors passed and R04 remains open for VoiceOver. PM accepts the one-tap parked evidence workflow for an owner trial. This decision covers collection and manual export only. Full release review remains open. Also verify identity mismatch, interruption during backgrounding, vehicle or connection changes, Garage side effects and file write failure. The simulated scans cannot establish results on the owner's physical car or adapter.
