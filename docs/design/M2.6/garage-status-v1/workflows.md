# Garage and weekly fuel · PM acceptance draft AC1

[Design brief](README.md) · [Interactive prototype](index.html) · DD1 · iOS baseline `742ba32`

Drivers should see how much fuel remains, the last available mileage and local weather without leaving Garage. Keep cumulative fuel use and its estimated value in Driving insights alongside distance. This separates the remaining tank percentage from litres consumed. A dated saved reading is useful when disconnected. Inferring usage from tank changes, reconstructing old drives, and changing the trip recorder are outside this design.

**How to test**. Open the linked fixture afresh for each row. The fixture sets up the starting data for Dec 19, 2026. On iOS, seed equivalent synthetic data and navigate to the named screen. For weekly rows, start from Garage → Actions → Trip History → Driving insights. Record the full viewport before and after every listed action, including open presentations, dismissal and return. Repeat in both themes on compact and standard iPhones. Unless explicitly called out, preserve trip records, prices, vehicle selection, permissions, monitoring and scroll position. No real location, vehicle or price data is required.

| ID and mock | Starting state | Ordered actions | Expected result and saved state | Additional native evidence |
|---|---|---|---|---|
| [G01](index.html?state=G01) | Garage, recent readings and consented weather | Open Garage. Read the three indicators. | 62% tank, 82,416 km odometer and 18 °C partly cloudy. Source or time distinguishes saved readings from current conditions. Car and monitoring remain accessible. | Compare units, gauge and source to input. Also check true 0% and 100%. |
| [G02](index.html?state=G02) | Garage, older observations | Return to Garage while disconnected. | Show the age or date of retained readings. No live claim. | Compare different observation dates and verify refresh preserves each true timestamp. |
| [G03](index.html?state=G03) | Garage, missing car data | Open Garage. | Missing measurements stay unavailable. Any owner-entered mileage is identified as manual. Other available data remains usable. | Repeat with each reading absent independently and both absent. No fake zero or empty gauge. |
| [G04](index.html?state=G04) | Two vehicle profiles | Tap the vehicle name. Select the other vehicle. Reopen the picker and return to the first. | Readings follow the selected car. Returning restores the first car’s data. Weather remains local to the phone. | Repeat with demo and real profiles. Verify no stale cross-car results or price leakage. |
| [G05](index.html?state=G05) | Garage, saved values | Open About car readings. Dismiss. | Help distinguishes sources and freshness. Garage values and position survive dismissal. | Record accessible name, target size and focus return. |
| [G06](index.html?state=G06) | Garage in view mode | Tap car. Enable inspection. Exit inspection. Open Actions. Choose Trip History. Return. | Car initially ignores taps and has no markers. Inspection remains opt-in. Existing menu and history remain reachable. | Verify tool and settings destinations, monitoring and return state. |
| [L01](index.html?state=L01) | Garage, weather off | Tap Local weather. Cancel. | Explain location use and sharing before consent. Cancel leaves weather off, with no location request or network lookup. | Check system permission and request logs, including pre-existing trip permission. |
| [L02](index.html?state=L02) | Weather off, permission undecided | Tap Local weather. Tap Continue. Choose Allow While Using App. Wait. | Loading appears before local conditions. Other readings remain visible throughout. Only weather consent and authorized access change. | Check approximate location, foreground use and absence of routes, VIN or trip data in the request. |
| [L03](index.html?state=L03) | Location denied | Open Settings. Enable location access. Return to Garage. | Denied access initially explains why weather is unavailable. After permission changes, weather can load again without changing vehicle data. | Deny at the system prompt, revisit and verify no weather request. |
| [L04](index.html?state=L04) | Consented weather lookup failed | Restore connectivity. Retry. | Failed state offers recovery. Loading resolves to weather without changing vehicle readings or prompting again. | Record failure, retry and result. Test revocation during lookup. |
| [L05](index.html?state=G01) | Garage, weather enabled | Tap current conditions. Choose Turn off weather. Return to Garage. | Conditions disappear and weather lookups stop. Existing trip location permission remains unchanged. | Reopen Garage and verify no background lookup or retained weather display. |
| [L06](index.html?state=G01) | Garage, weather enabled | Open Apple Weather. Return. | Attribution opens the provider’s legal page and leaves Garage unchanged. | Verify provider mark in both themes and legal URL on device. |
| [W01](index.html?state=W01) | This week, three direct drives at CAD 1.60/L | Open Driving insights. | 84 km, 8.40 L used and CAD 13.44 estimated cost for the current local calendar week. No provisional warning. | Verify eligibility and boundary cases below. |
| [W02](index.html?state=W02) | Three drives, two with usable fuel | Review totals. Open weekly help. Dismiss. | Partial coverage visible by default. Only 5.60 L and CAD 8.96 count. Help explains coverage. No extrapolation. | Repeat with gaps inside one drive and partial provisional coverage. |
| [W03](index.html?state=W03) | At least one contributing drive lacks a price | Review weekly totals and price action. | Retain litres, indicate missing price and withhold cost. No priced subtotal or implied zero. | Test a manual price starting after the first drive and an expired regional quote. |
| [W04](index.html?state=W04) | No eligible trips this week | Open insights. | Empty state explains when drives appear. No invented totals. | Replay after local week rollover. Prior reports are unchanged. |
| [W05](index.html?state=W05) | Trips with distance but no usable fuel | Open insights. | Keep distance. Explain unavailable fuel. No litres or cost derived from tank, grade or distance. | Include legacy records with no fuel totals. |
| [W06](index.html?state=W06) | Weekly totals | Open About this estimate. Dismiss. | Help explains eligible drives, sampled coverage and date-based prices. Closing restores the same totals. | Verify accessible label, 44-point target and focus return. |
| [W07](index.html?state=W07) | Trip History, older drive without saved fuel | Select Dec 10. Open Efficiency. Return to history. | Retain recorded distance and any saved context. Missing fuel remains unknown. No backfill from current Garage or weather. | Compare original record before and after. Repeat with saved direct and provisional totals, preserving individual warnings and applicable price. |
| [W08](index.html?state=W08) | Three eligible provisional drives | Open insights. | 8.40 L and CAD 13.44 clearly marked provisional. Accuracy warning covers use and cost by default. | Check stored gasoline estimates only. Tank level alone cannot qualify. |
| [W09](index.html?state=W09) | Direct and provisional drives | Open insights. | 8.40 L and CAD 13.44 include each drive once. Combined estimate retains provisional warning. | Reverse order and repeat with a missing price. No double counting. |
| [W10](index.html?state=W10) | Weekly total CAD 13.44, saved CAD 1.60/L effective Dec 14 | Edit manual price to 1.75. Cancel. Reopen. Enter 1.75 effective Dec 14. Save. | Cancel preserves CAD 13.44. Save yields CAD 14.70 for 8.40 L. Only this vehicle’s applicable price changes. | Reopen, confirm persistence and check invalid input, other vehicles and earlier dates. |
| [A01](index.html?state=A01) | Garage and weekly report | Increase text size. Traverse with VoiceOver. Open and dismiss each help control. | Values, units, freshness, uncertainty and actions remain readable and spoken in context. Scroll reaches all controls. | Record full screen, focus order and announcements at accessibility sizes. Verify contrast, 44-point targets and unused space below the last control. |

## Calculation checks

Use the existing eligibility rules in [FuelSummary](../../../../CarPal/Trips/FuelSummary.swift). Count each finished, positive-duration drive with vehicle readings once, starting within the current local calendar week and ending by now. Match car and simulation mode. Include unconfirmed drives and exclude passenger, transit, phone-only and personal records. Keep the separate 30-day trend windows unchanged.

AC1 proposes including valid saved provisional totals in weekly results, superseding the weekly exclusion in [fuel v3](../fuel-v3/workflows.md). Keep direct readings preferred for a drive. Flag provisional if any included amount is provisional. Flag partial independently for missing drives or gaps. Use full precision until display. For example, 2.80 L at CAD 1.50 plus 5.60 L at CAD 1.75 gives CAD 14.00. A regional survey must be eligible for each drive and at most eight days old on its date. Withhold cost while unresolved or if any contributing amount lacks a price. Preserve the [existing pricing model](../../../../CarPal/Trips/FuelCard.swift).

## Verification

PM reviewed the interactive DD1 draft in headless Chrome at 390 × 844 using [pm.cjs](pm.cjs) and the fixture links above. Run `node pm.cjs` with playwright-core on the Node module path and Chrome installed. Set `CHROME` for an alternate executable. Reviewed prototype SHA-256 `dec433f56b4567424475bdeee12fd8a565b07cc348e838e6a8ea22b23f7a6da7`.

The design walkthrough checks simulated outcomes only. L06 intercepts the legal URL locally. A01 verifies large-text navigation only. Native VoiceOver, permission handling, actual weather service, real trip eligibility, storage and price calculations remain open for device testing. Trend dates and partial coverage placement were corrected during review. The tank display now distinguishes zero from unknown in code. Exercise a zero fixture on iOS.

| ID | PM prototype walkthrough | Reference | iOS build and actual result | Independent QA | Native UX comparison |
|---|---|---|---|---|---|
| G01 | Pass | [View](evidence/G01.png) | — | Untested | Untested |
| G02 | Pass | [View](evidence/G02.png) | — | Untested | Untested |
| G03 | Pass | [View](evidence/G03.png) | — | Untested | Untested |
| G04 | Pass | [View](evidence/manual.png) | — | Untested | Untested |
| G05 | Pass | [View](evidence/G05.png) | — | Untested | Untested |
| G06 | Pass | [View](evidence/menu.png) | — | Untested | Untested |
| L01 | Pass | [View](evidence/consent.png) | — | Untested | Untested |
| L02 | Pass | [View](evidence/loading.png) | — | Untested | Untested |
| L03 | Pass | [View](evidence/settings.png) | — | Untested | Untested |
| L04 | Pass | [View](evidence/L04.png) | — | Untested | Untested |
| L05 | Pass | [View](evidence/L05.png) | — | Untested | Untested |
| L06 | Pass | [View](evidence/G01.png) | — | Untested | Untested |
| W01 | Pass | [View](evidence/W01.png) | — | Untested | Untested |
| W02 | Pass | [View](evidence/W02.png) | — | Untested | Untested |
| W03 | Pass | [View](evidence/W03.png) | — | Untested | Untested |
| W04 | Pass | [View](evidence/W04.png) | — | Untested | Untested |
| W05 | Pass | [View](evidence/W05.png) | — | Untested | Untested |
| W06 | Pass | [View](evidence/W06.png) | — | Untested | Untested |
| W07 | Pass | [View](evidence/eff.png) | — | Untested | Untested |
| W08 | Pass | [View](evidence/W08.png) | — | Untested | Untested |
| W09 | Pass | [View](evidence/W09.png) | — | Untested | Untested |
| W10 | Pass | [View](evidence/saved.png) | — | Untested | Untested |
| A01 | Pass | [View](evidence/A01.png) | — | Untested | Untested |
