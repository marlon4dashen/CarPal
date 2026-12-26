# DD2 / AC2 design review

[Open the prototype](index.html), choose a simulated outcome, tap Start scan and wait two seconds. Use Reset for the initial vehicle. The scenario strip is for reviewers only. The scan starts and retries without a Lexus setting. [DD1](../range-validation-v1/UX.md) is superseded by the owner’s request for automatic collection.

UX design pass for index.html SHA-256 0a52d32dc6dcd70c80db0db8d52264282687eca3a2287fdb63f4c4183953caa0 against [DD2](README.md), [AC2](workflows.md) and CarPal ed68601. [Replay](review.cjs) with Node, Playwright Core and Chrome. [Full viewport captures](ux/) pair 390 × 844 light and 320 × 640 dark with 125% text. The sample time, shortened standard report, mock file dialog and illustrative JSON support visual review. Real adapter behavior, response validation, native system dialogs and export bytes require separate verification.

| Rows | View and evidence | UX finding |
|---|---|---|
| R01–02 | [Ready](ux/light-ready.png), [other car](ux/light-Other-car.png), [unsupported](ux/light-Unsupported.png) | Preserve the existing ready view and blank space below its action. Other cars keep standard results. An unsupported connection needs one brief explanation without false values. |
| R03, mixed | [Reply](ux/light-Reply.png), [mixed](ux/dark-Mixed.png) | Place Lexus readings between Fuel use and the standard list. Keep dashboard range unavailable visible. Each row reports receipt only. Long values reflow below labels without clipping. Show the observation time and keep raw bytes in the export. |
| R04 | [Comparison help](ux/dark-result-help.png) | Use one 44-point CarPalInfo named “How to compare dashboard range”. Guidance fits at enlarged text. Focus returns after dismissal in the mock. Native outside dismissal replaces mock Done. |
| R05–08 | [No data](ux/light-No-data.png), [unreadable](ux/light-Unreadable.png), [declined](ux/light-Declined.png), [timeout](ux/light-Timeout.png) | Text distinguishes outcomes independently of color. An absent reply never implies zero. Preserve partial results and report only checks attempted. |
| R09–12 | [Progress](ux/light-progress.png), [stop](ux/light-Stopped.png), [disconnect](ux/light-Disconnected.png), [moving](ux/light-Moving.png), [unknown speed](ux/light-Speed-unknown.png) | Keep status and recovery adjacent near the top. Empty lower space is appropriate when there are no results. |
| R13–15 | [List](ux/light-readings.png), [export](ux/dark-export.png), [retry](ux/dark-retry.png), [fresh result](ux/light-retried.png) | Disclosure stays next to Export. Scan again remains clear of the bottom edge with no extra confirmation. |

All native rows remain open pending matching build evidence, including both themes, large type, VoiceOver, navigation, interruption, Files and export failure. No change to existing Garage storage or trip calculations.
