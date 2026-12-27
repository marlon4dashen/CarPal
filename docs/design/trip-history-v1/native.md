# Trip History · Native UX review

CarPal UX Designer reviewed the full iPhone 17 Pro simulator screens from the final route-symbol run, dark appearance, simulated vehicle and 17 temporary trips. [Prototype](index.html) · [PM checks](workflows.md). Images below retain the complete viewport. The scenario differs from the five-trip browser fixture.

| Screen | Finding |
|---|---|
| [History](evidence/native/History.png) · H1, H11 | Pass. The shallow full-width maps show both saved paths. The hollow circle and checkered flag are distinct on both street and regional views. Maps attribution and Legal remain visible. Date, distance, duration, warning, event count and editable travel type remain separate. |
| [Role](evidence/native/Role.png) · H3 | Pass. The menu stays on the card. All four roles fit and Unconfirmed is checked before editing. |
| [Report](evidence/native/Report.png) · H2 | Pass. The matching vehicle, start time and duration identify the trip. The report has no second role picker. The blue route matches History. Habits retains its interactive green and red pins, event dots and timestamps. |
| [Filters](evidence/native/Filters.png) · H4 | Pass on retest. Dark text on cyan resolves the previous low contrast. Driver, at least 10 min and at most 12 km produce “Show 12 trips”. The four fields and action fit above the keyboard. |
| [Filtered](evidence/native/Filtered.png) · H4, H11 | Pass. Filters (3), 12 trips and “Driver · ≥ 10 min · ≤ 12 km” match the sheet. Clear filters remains visible. Older trips without maps stay compact and none gains the latest marker. |

## Open checks

The simulator smoke sequence selects Driver, opens the report, returns, applies Driver plus a 10 min minimum and 12 km maximum and clears filters. The five screenshots do not independently establish persistence, validation and cancellation, empty results, failure recovery or role changes under active filters. Retain these checks for production with phone-only trips, estimated endings, unavailable map tiles, different localities, VoiceOver, larger type, light appearance and compact screens.
