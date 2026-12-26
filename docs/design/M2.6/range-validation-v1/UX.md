# UX design review · DD1 / AC1

Source ed68601, CapabilityScanView, DiagnosticExportButton and CarPalTheme. Reviewed the [prototype](index.html) against the [evidence](README.md) and [workflow](workflows.md). SHA-256 0dfdb94a65e0e277c0f0731a9023c173904cfb54434d4f2afba1ea88063196c7. Open locally, select a sample outcome and enable Check instrument cluster before Start scan. Reset restores the default, with the switch off. Scan again uses the visible setting. Reopening the page clears it.

**Design review passes for the prototype.** [Browser replay](review.cjs) uses Playwright Core and Chrome. Run with node review.cjs. [Full viewport evidence](ux/) covers light 390 × 844 and dark 320 × 640 at 125% text. Sample clock and vehicle are fixed. The scenario bar, browser checkbox and mock file picker stand in for test controls, SwiftUI Toggle and the iOS exporter. The abbreviated standard report demonstrates placement only. Keep native sensor data, privacy disclosure, park guidance and standard report behavior.

| Workflow | Presentation and evidence | UX finding |
|---|---|---|
| R01–02 | [Ready](ux/light-ready.png), [standard](ux/light-Standard.png), [other vehicle](ux/dark-Other-car.png), [expanded](ux/light-readings.png) | The choice comes before Start. Use normal vertical scrolling for large type. Reserve the lower space for wrapping. Keep other cars free of the switch. |
| R03–04 | [Result](ux/light-Reply.png), [ready help](ux/light-help.png), [result help](ux/dark-result-help.png) | Keep dashboard range unavailable prominent. Cluster time belongs with the response. Only the separate standard check supplies tank percentage. Help fits at large text. Return focus to the 44-point “How to compare dashboard range” button. |
| R05–08 | [No data](ux/light-No-data.png), [unreadable](ux/light-Unreadable.png), [declined](ux/light-Declined.png), [timeout](ux/light-Timeout.png) | The same slot explains each outcome in words. No inferred units, zero, or permanent support judgment. |
| R09–12 | [Progress](ux/light-progress.png), [stopped](ux/light-Stopped.png), [disconnect](ux/light-Disconnected.png), [motion](ux/light-Moving.png), [unknown speed](ux/light-Speed-unknown.png) | Keep short messages and recovery together at the top. Empty space below is appropriate without a report. Preserve partial standard evidence if available. |
| R13–14 | [Export](ux/dark-export.png), [privacy caption](ux/dark-retry.png) | Disclosure remains adjacent to Export. Save and Cancel fit on the short screen. Native Files controls take precedence. |
| R15 | [Retry](ux/dark-retry.png), [fresh result](ux/light-retried.png) | The explicit choice sits immediately above Scan again. The bottom margin leaves the action clear. |

All native comparisons remain open pending the same build and independent QA. Verify VoiceOver, Dynamic Type, light and dark layouts, scrolling through lower controls, outside dismissal, native file picker and failure alert, interruption, returning and reconnection. No change to diagnostic interpretation or trip storage is approved by this review.
