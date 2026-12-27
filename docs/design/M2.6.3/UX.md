# M2.6.3 · Driving patterns UX review

[Open offline](index.html) · [PM v1](workflows.md) · [Interval rules](architecture.md)

From Trip History, open the simulated Driver trip. Expand Driving patterns in Habits. Choose a time bar and open About driving patterns. Controls beside or below the device switch examples and theme. Reset restores the original history entry. The mock isolates this addition. Existing routes, alerts, driving events and other report sections retain their native behaviour.

## Design decisions

Use one collapsed disclosure with a separate 44-point info target. Keep the selected range readable outside the chart and expose selection to assistive technology. Use one visible qualifier for the moving estimates. Keep unclassified time visible independently of missing fuel. Waiting describes stops between movements only. A zero engine reading and a missing reading are distinct. Existing Efficiency totals and predeparture estimates stay outside this section.

The synthetic 20 min example allocates 238 seconds stopped, 239, 358, 299 and 60 seconds moving, plus six unclassified transition seconds. Round durations only for display. Moving distances of 1, 3.9, 5.5 and 1.6 km pair with 0.150, 0.390, 0.495 and 0.165 L. This gives 1.20 L over 12 km. The default selection shows 9.0 L/100 km against 10.0 across all movement.

## Chrome walkthrough

Reviewed at 390 × 844 using simulated data. Reference source 9d5fad3, Project Brief, DD and implementation M2, TripViews, TripEvidenceSummary and the [trip evidence plan](../M2.6/trip-evidence.md). Applied the plain-language copy skill. HTML SHA-256 `c4d9304789846b93ef4d82304ef7de329122bf11a6451bf6b296f8d33755c432`.

| Checks | Result |
|---|---|
| P1–P4 | [Collapsed](evidence/collapsed.png), [expanded](evidence/complete.png), [stopped](evidence/stopped.png). Reopened and selected all five bars. Stopped has no consumption rate. All waiting rows fit above the tabs. |
| P5–P6 | [Gaps](evidence/gaps.png), [insufficient paired distance](evidence/partial.png), [older trip](evidence/older.png). Missing fuel and only 0.50 km paired both suppress the rate. Older reports retain trip totals and omit unsupported patterns. |
| P7–P8 | [Help](evidence/help.png), [dismissed](evidence/dismissed.png), [light](evidence/light.png). Dismissal preserved the selection and scroll position. Reset restored the collapsed entry flow. |

Native simulator review awaits implementation. Defer small devices, larger text, VoiceOver, role and source variations, interrupted drives and exhaustive recording boundaries to production checks.
