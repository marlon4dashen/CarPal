# Milestone 8 Quick Assessment verification

Both Xcode schemes passed on iPhone 17 Pro with iOS 26.5. The
[regression suite](diagnostic-test-summary.json) passed 101 cases. The
[fresh-install UI journey](ui-test-summary.json) passed one end-to-end case
covering offline registration, Quick Scan, history after relaunch, motion
blocking, and cancellation while an assessment was ready to save.

The UI test used the Debug scripted adapter. Its raw ELM responses went
through the shared diagnostic readers, parser, assessment policy, and SwiftData
save path. The regression suite also reopened history made with the previous
SwiftData schema.

## Simulator screenshots

| Screenshot | Verified behavior |
| --- | --- |
| [Scan progress](01-quick-scan-progress.png) | Live readings are collected during the stationary scan. |
| [Clean assessment](02-quick-assessment-clean.png) | A sufficient warm-idle snapshot shows No issue detected, confidence, and coverage limits. |
| [Confirmed fault](03-quick-assessment-fault.png) | P0171 and its linked fault snapshot support Service soon and a diagnostic inspection. |
| [History after relaunch](04-quick-assessment-history.png) | The clean and fault assessments are visible after relaunch. |
| [Limited assessment](05-quick-assessment-limited.png) | Missing critical evidence produces Unable to assess with a retry action. |
| [Motion blocked](06-quick-assessment-motion-block.png) | A positive speed stops the scan and asks the driver to park. |
| [Cancellation confirmation](07-quick-assessment-cancel-confirmation.png) | A completed result waits for the user's decision. Ending the scan leaves history unchanged. |

The final history check confirmed that the three completed assessments were
saved once each. The motion and cancellation scenarios added no rows.
Physical Veepeak OBDCheck BLE and Lexus NX 300 validation remains open.
