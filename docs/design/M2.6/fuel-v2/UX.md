# CarPal UX review · Trip fuel v2

[Prototype](index.html) · [PM workflows](workflows.md) · [Full viewport evidence by state](evidence/README.md)

CarPal UX Designer reviewed the simulated report at 320 × 568 and 390 × 844 in both themes. Frozen HTML SHA-256 `d7865884a899c1558c946c12cd2d1540efbd303326e568f6dfad4a5231ee0fbb`. Open it offline. On a small screen scroll beyond the phone preview for simulated trips, theme and Reset. The report scrolls separately above the tab bar. Settings and corrections last for this page session.

The layout follows [the report tabs](../../../screenshots/habits-focus.png) and the [existing fuel card](../../../screenshots/automatic-price.png). Source SHA-256 prefixes are TripViews.swift 5f40a87a, FuelCard.swift 917272c1, FuelSummary.swift 6a6f77ef and OntarioFuel.swift 802b8698. Applied the convert-to-user-friendly-messages skill. The NX example distinguishes the last reported tank level (012F) and fuel type (0151) from consumption. The 9:31 AM time is simulated. Gasoline identifies the fuel family. Only the driver selects the grade for pricing. Survey values and dates are fictional.

| ID | Prototype UX finding |
|---|---|
| F01 | Pass. Distance, litres, average and estimated CAD cost align in reading order. Area, grade, price and date remain together. On the taller screen the space below the card separates it from navigation. |
| F02 | Pass. Earlier compact layouts pushed the cost and then the edit label across the scroll boundary. Shorter wording and closer spacing keep the limit, half bar and 12 km subtotal together. Coverage is readable without colour. |
| F03 | Pass. The NX keeps distance and the unavailable message above a timestamped 35.7% tank level and reported gasoline. Neither grade nor cost appears. The tank help explains the limitation separately from the fuel estimate help. Both leave the trip unchanged. The spare space below the card provides separation from navigation without inventing additional measures. |
| F04 | Pass. The pending state removes duplicate retry actions. The reading rows stay in place. Recovery adds the estimate. Manual entry remains possible when lookup fails, with removal returning to the unpriced state. |
| F05 | Pass. The short drive keeps distance, litres and cost. The missing average is explained. Help gives the 1 km threshold. |
| F06 | Pass. Price sheet labels CAD per litre and states trip scope. Manual cost and source replace the estimate together. The second trip keeps its own value. |
| F07 | Pass. Cancel closes the sheet and discards the draft. Reopening shows the previous price. |
| F08 | Pass. Each invalid value remains editable with a visible correction and an invalid field state. A comma is accepted. A small positive cost displays below one cent. |
| F09 | Pass. Restore is separate from Save and Cancel. Returning to the report shows the original regional source. |
| F10 | Pass. The named 44-point control opens help beside the estimate. Outside tap and Escape dismiss it without changing results. The longest help remains inside the compact viewport with Done reachable. |
| F11 | Pass. Reset clears simulated changes. The preview controls are outside the phone view. |
| F12 | Pass. The regional sheet explains the gasoline reading and location privacy. Grade starts blank even after selecting an area. Only gasoline grades are offered. Cancel discards the choice. Explicit Premium selection enables saving the regional quote. |
| F13 | Pass. Unknown fuel type leaves all four grade options available, with no preselection. Per-trip pricing remains available. Removing that price restores the unpriced state. Explicit Diesel selection yields a separate regional quote. |

## Other presentations and limits

The report’s back action opens a single simulated Trip History entry. Habits and Health have navigation placeholders with sparse content and a working return to Efficiency. Their unused space reflects this limited scope. Those pages do not propose changes to the production layout.

Browser screenshots show the selectors before and after selection. QA checks their option lists through the DOM because the browser draws open menus outside the captured page. Only browser prototype evidence is available. Native Efficiency, all help variations, price and regional sheets, open system pickers, keyboard, accessibility text sizes, VoiceOver, dark and light appearance, history and sibling-tab transitions remain open for simulator and device review. No release approval is implied.
