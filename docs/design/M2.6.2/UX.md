# Trip efficiency · UX review

Design draft 1. [Open offline](draft1.html), tap Efficiency and use the simulated trip menu beside or below the report. Reset restores Complete on Habits in dark mode. The prototype isolates the additions to Efficiency. Existing fuel totals, export, travel mode and other report pages are outside the comparison. The header and tabs approximate native chrome.

Reviewed against bfcea08 (Project Brief, M2 DD and implementation notes, trip evidence plan, TripViews and fuel-v3), [PM v1](workflows.md) and [recorder draft](architecture.md). Used the plain-language copy skill. Keep stopped time inclusive of engine-off periods. Leave the first observation visible and put the provisional cold threshold in help. Ignition is unobserved. Keep idle fuel provisional even when every idle interval is covered.

Chrome at 390 × 844, simulated data. The UX walkthrough exercised the following states.

| PM | Browser review |
|---|---|
| E1–E4 | [Complete](evidence/Complete.png) shows a time breakdown, provisional idle fuel and first temperature with elapsed time to the reference. No ignition claim. |
| E5 | [Gaps](evidence/Gaps.png) shows three independent uncertainties in light mode. |
| E6 | Opened [time](evidence/trip-time.png), [fuel](evidence/idle-fuel.png) and [temperature](evidence/engine-temperature.png) help and dismissed each with Done. All three named controls measured at least 44 × 44 CSS pixels. |
| E7–E9 | Checked [Legacy](evidence/Legacy.png), [Warm](evidence/Warm.png) and [Short](evidence/Short.png). Reset, returned to history, reopened the trip and verified the original 6 min result. |

Native simulator review remains pending implementation. Validate actual intervals and fuel totals separately. Defer small screens, larger type, VoiceOver, localization, interrupted trips and exhaustive theme and state combinations to production validation.
