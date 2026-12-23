# Trip fuel readings · PM acceptance v3

[Interactive example](index.html) · [Earlier validation plan](../fuel-v2/validation.md)

A driver reviewing a completed trip needs to distinguish recorded values, provisional estimates and missing information. V3 changes the [v2 proposal](../fuel-v2/README.md) by allowing a clearly marked provisional 019D estimate while accuracy remains unverified. Preserve the existing vehicle-wide regional and dated manual prices. Trip-only overrides from v2 are out of scope. Tank level and fuel type alone never establish fuel consumption, price or grade.

Start in Trip History → saved trip → Efficiency. Reset before each prototype row. Each scenario uses simulated observations. Record the entire viewport before, during and after each action on the same build. Repeat the interactions in both themes on compact and standard iPhone sizes. Native QA must use saved synthetic trips and inspect the exported file, including metadata. The prototype models a Files picker. It downloads simulated JSON locally.

| ID | Start and fixture | Ordered actions | Expected visible result and saved state | Prototype state and native QA evidence |
|---|---|---|---|---|
| A01 | 24 km of usable 019D readings, regional $1.70/L | 1. Select full. 2. Review the collapsed card. | 2.04 L and $3.47 CAD marked provisional without opening help. Estimate remains distinguishable from a verified measurement. | Full · capture the default estimate, warning and reading context. |
| A02 | 012F and 0151 context without usable flow | 1. Select unsupported. 2. Open About fuel readings. 3. Tap Done. | Show the last reported tank percentage and fuel type. Explain the limits of these readings. No inferred litres, grade, price or cost. Dismissal preserves the card. | Unsupported → readings help → return · verify no pricing action. |
| A03 | Direct 015E readings available | 1. Select direct. 2. Inspect the estimate. 3. Open Fuel details. | Direct measurements take priority. Never add 019D to the same intervals. No provisional 019D warning on a direct estimate. | Direct → details · inspect source and totals. Replay competing readings natively. |
| A04 | Only 12 of 24 km covered by 019D | 1. Select partial. 2. Inspect the card. 3. Open About this estimate. 4. Dismiss. | Both partial and provisional status visible by default. 1.02 L and $1.73 cover just 12 km. Help gives coverage. No extrapolation. | Partial → estimate help → return · verify distance and subtotal. |
| A05 | Eligible fuel but no price | 1. Select missing. 2. Tap Set fuel price. 3. Choose My price. 4. Enter 2.00. 5. Cancel. 6. Reopen regional setup. 7. Choose Toronto West and Premium. 8. Save. | No cost or implied zero. Cancel keeps 2.04 L and discards the draft. Save is disabled until a grade is chosen. Explicit regional selection gives $3.47. | Missing → price sheet → manual → missing · capture both price sources and cancellation. |
| A06 | Full with regional price | 1. Edit fuel price. 2. Choose My price. 3. Enter 0. 4. Correct to 2.00 effective by departure. 5. Save. 6. Open partial on the same car. 7. Return to full. | Invalid value cannot save. Full shows $4.08 and partial $2.04. Fuel unchanged. Only this vehicle’s eligible drives use the saved price from its effective date. | Regional → manual → invalid → saved → partial → full · check another car, earlier date and simulation separation natively. |
| A07 | Full, details collapsed | 1. Open About this estimate. 2. Dismiss outside. 3. Reopen by keyboard. 4. Press Escape. 5. Open Fuel details. 6. Collapse. 7. Open About fuel readings and tap Done. | Estimate help explains pairing. Fuel readings help explains provisional assumptions. Details expose 8.5 L/100 km and price basis. Each dismissal preserves totals and position. Both info controls have specific accessible names and 44-point targets. | Full → help → full → expanded → collapsed · verify keyboard and native accessibility. |
| A08 | Full with retained fuel samples | 1. Tap Export fuel data. 2. Cancel. 3. Reopen the Files picker. 4. Tap Save. 5. Inspect JSON. | Saving requires explicit action. Cancel leaves report unchanged. Output includes raw retained 019D readings, elapsed times, speed, RPM, available airflow, totals and coverage, with no trip or vehicle identifier, VIN, route or coordinates. It cannot imply the entire recording survives thinning. | Full → Files → cancel → Files → file · record the system sheet and inspect each field, filename and sample count. |
| A09 | No usable fuel data | 1. Select empty. 2. Inspect actions. 3. Reset. | Missing data stays unknown. No invented values or empty export. Reset restores the original full example. | Empty → full · capture both states. Reset is prototype-only. |

### Native checks beyond the simulated flows

- A01 and A03. Require gasoline from 0151 or a gasoline profile when reported type is unknown. Exclude explicitly conflicting fuel types. Check that 019D estimates stay out of weekly figures. Give direct 015E priority.
- A04. For the provisional algorithm, convert the 019D vehicle word at 0.02 g/s per count and assume 730 g/L. Test pairing at 1 second and gaps at 10 seconds, then just above both limits. Exclude interrupted intervals. These are working assumptions pending independent validation.
- A05 and A06. Replay unavailable, loading and recovered regional prices. Cancel leaves the previous setting intact. Save persists for the vehicle across relaunches.
- A08. Compare the JSON with retained observations after thinning. Test Files cancellation and a failed export followed by retry. Inspect a real saved sample only with consent.

## PM prototype results

PM replayed the flows in Chrome at 390 × 844 using SHA-256 `be1a25da646f90171a9880f50fe9ac2d2e08da7d4b5be19ee9c2e41a4d4750ed`. See [interaction checks](check.cjs) and [independent example calculations](pm.cjs). Run each with Node, playwright-core and Chrome. The calculations apply only to these complete, unthinned sample sequences. The mock exports the vehicle word. Verify both raw words, pairing flags and thinning metadata in native QA. No on-car accuracy or native acceptance is implied.

| ID | PM verdict | Observed |
|---|---|---|
| A01 | Pass | 2.04 L and $3.47 had a visible provisional warning before interaction. |
| A02 | Pass | 35.7% at 9:29 AM and gasoline remained after Done. No litres, pricing controls or cost. |
| A03 | Pass | Direct example showed 2.04 L, $3.47 and 8.5 L/100 km without a provisional warning. |
| A04 | Pass | Partial and provisional labels accompanied 1.02 L and $1.73 for 12 of 24 km. |
| A05 | Pass | Manual cancellation left fuel unpriced. Regional Save required a grade. Toronto West Premium yielded $3.47. |
| A06 | Pass | Zero disabled Save. Saving 2.00 changed full to $4.08 and partial to $2.04. Returning to full preserved $4.08. |
| A07 | Pass | Outside click and Escape dismissed help. Expanded details showed 8.5 L/100 km and survey price. Readings help explained the 730 g/L assumption. |
| A08 | Pass after correction | Initial example omitted raw counts and airflow. Retest after cancel and save found 181 observations in CarPal-Fuel.json. Integrating raw counts yielded 2.04 L. No route or identifying fields appeared. |
| A09 | Pass | Empty retained 24 km without a fuel action. Reset restored the initial estimate. |
