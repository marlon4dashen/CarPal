# CarPal UX review · Fuel readings v3

[Prototype](index.html) · [PM workflows](workflows.md) · [Full-screen references](evidence/README.md) · [Sample JSON](evidence/CarPal-Fuel.json)

The CarPal UX Designer reviewed the current vehicle-wide FuelCard, TripViews, DiagnosticExportButton and [v2 constraints](../fuel-v2/README.md) before the build. The owner’s request to show provisional estimates now supersedes the v2 restriction. Apply the plain-language copy skill to keep the provisional status, incomplete coverage and export scope visible. Keep the density assumption in About fuel readings. Keep the existing speed and fuel coverage rule in About this estimate.

Frozen browser HTML SHA-256 `be1a25da646f90171a9880f50fe9ac2d2e08da7d4b5be19ee9c2e41a4d4750ed`. Open the example offline. The report scrolls between the header and tabs. Scroll outside the report on small screens to choose simulated scenarios and Reset. All prices, observation times and measurements are fictional.

## Prototype findings

Reviewed the full viewport and scroll-end captures at 320 × 568 and 390 × 844 in light and dark themes. The existing metrics stack on compact screens. The first card keeps the amount and its uncertainty together. The second card separates the vehicle’s last readings from calculated totals.

| Row | UX verdict and evidence in the capture index |
|---|---|
| A01 | Pass. Full shows 2.04 L and $3.47 with provisional status and warning. The readings tooltip explains 730 g/L and the verification limit. The compact scroll-end view includes the complete privacy caption above the tabs. |
| A02 | Pass. Context preserves 35.7%, time and Gasoline. Help explains why neither use nor grade follows. No cost or edit appears. |
| A03 | Pass. The direct trip has no 019D warning or absent tank placeholder. Expanded details show the rate and price basis. Native integration must verify source priority. |
| A04 | Pass. The partial trip explicitly limits the 1.02 L and $1.73 to 12 of 24 km. Both caveats are visible without help. |
| A05 | Pass. Missing price keeps litres and offers setup. The gasoline grade starts blank. Switching to manual and cancelling leaves the trip unpriced. |
| A06 | Pass. The regional and dated manual sheets fit both viewports. Zero disables Save. A valid choice updates both eligible simulated trips. Native persistence and earlier eligibility require separate checks. |
| A07 | Pass. Both info controls have specific names and 44 × 44 targets. Estimate help supports outside and keyboard dismissal. Fuel details disclose 8.5 L/100 km and $1.700/L. |
| A08 | Pass. Export and its disclosure stay together. Cancel produces no download. Save produces a synthetic file with relative times. The simulated Files panel and sample fields illustrate intent. Check the actual native file, pairing, retained sample metadata and privacy separately. |
| A09 | Pass. No readings leaves distance, the missing-data message and open space above the tabs. There is no empty export action. Reset returns to the full example. |

## Native review scope

Keep review open for Trip report → Efficiency, both cards, both info popovers, expanded and collapsed Fuel details, manual and regional price sheets, grade selection, invalid and cancelled edits, price lookup, and Files presentation, cancellation, save and failure. Verify the tab bar, navigation return and compact scroll end in the simulator. The browser cannot verify VoiceOver, Dynamic Type, native pickers, on-device data capture or real-world accuracy.

## Astra · initial simulator review and v3.1

Reviewed uncropped native captures from the first QA run in `/tmp/FuelV3Evidence/{compact,id}` against v3. App diff SHA-256 `f56d54f5358eb2dc90a5f7a7eaac07d1317e6834df9fe74fc6039bcc0e53d447`. The initial run used one theme per scenario. These findings apply only to this build.

| Workflow and presentation | Initial finding |
|---|---|
| A01 · Efficiency, collapsed | Dark. The 2.04 L and $3.47 estimate, provisional status and caution fit before the tabs on both phones. The compact stack needs scrolling for details. |
| A02 · Context and readings help | Light. Both preserve the 35.7% tank reading, time and Gasoline with no inferred cost. Compact outside dismissal preserves position. Revise the explanation to avoid attributing missing flow to sample timing. Generalize help for reports without tank data. Standard help still open. |
| A03 · Direct and expanded | Light. No provisional warning. Standard shows 8.5 L/100 km but lacks the saved price. Compact expansion falls below the tabs and needs a scrolled check. |
| A04 · Partial, estimate help and return | Light. Both give $1.73 for 1.02 L with partial and provisional labels. The compact scroll reveals the 12 of 24 km scope. Both popovers fit. Return keeps the subtotal. |
| A05 · Unpriced, regional sheet, market, manual keyboard and cancellation | Dark. Both retain 2.04 L and omit cost after Cancel. Blank grade disables Save. The market list scrolls. The keyboard leaves controls visible. Compact captured an incomplete draft. Use some of the spare sheet space to restore vehicle-wide scope. Grade choice and save still open. |
| A06 · Edit and reprice | Untested in first captures. Check zero, corrected entry, saved prices, date picker, partial and return. |
| A07 · Full estimate help and Fuel details | Dark. Both estimate popovers fit and dismiss without moving totals. Add the applied manual price below the standard expanded rate. Compact expansion and full readings help still open. |
| A08 · Export | The scroll end clears the tabs. Specify saved readings and available airflow in the privacy caption. Files, cancellation, save and failure still open. |
| A09 · Empty | Light. Both show missing readings with no fuel action. Native uses a 1 km fixture and retains the separate trip diagnostics action. Space below it is appropriate for a short report. |

[Revised interactive example](revision/index.html) · [unchanged PM workflows](workflows.md). HTML SHA-256 `f07a3dc0b573bfad369965fb797e055c7e9cfa929d72d763b5b3e8df36929324`. Applied the plain-language review to A02, A05, A06 and A08. Kept the provisional assumption and pairing explanations in their respective popovers. Native outside dismissal differs from the prototype’s Done button.

Astra replayed all nine rows with the [browser checks](check.cjs) pointed at the revision and an extra Fuel details expansion after A06 Save. Chrome 159.0.8154.113 passed both sizes in both themes. See [revised browser captures](revision/evidence/README.md). Reviewed A02-help, A05-regional, A06-price and A01-full-end across all four combinations. The context explanation and grade help fit. Vehicle scope and privacy stay visible in the sheet. The saved $2.000/L fits below the rate. The longer export disclosure clears the tabs at scroll end. Native re-review remains open.

## Astra · native v3.1 comparison

App diff SHA-256 `52f7e457b96827fa769f7cb59af500814046bd0604100f8c78f1e9c0b6e46a4a`. See [QA environments](QA.md) and the [v3.1 browser reference](revision/evidence/README.md). Local full-screen capture names below are relative to `/tmp/FuelV3Evidence`. The review covers simulated saved drives at the captured text size. The standard and compact devices give more room than the prototype. The native app also preserves its separate trip diagnostics action below Fuel readings.

### Compact dark · final-compact-primary

| Workflow · captures | Visual review |
|---|---|
| A01 · provisional, readings | Pass. The stacked figures, 019D label and accuracy caution fit above the tabs. Scrolling brings both export captions into view without an empty tail. |
| A05 · no-price, regional, draft, cancel, market, grade, quoted, saved | Pass. The unpriced 2.04 L report returns unchanged after Cancel. The 2.00 draft and starting date fit above the number pad. The grade prompt, vehicle scope, route privacy and Ontario source fit. The long market list scrolls. All grade names wrap cleanly. Toronto West Premium shows $1.700/L and the survey date before Save. The report shows $3.47. |
| A06 · invalid, valid, saved, partial, return | Pass for captured states. Save visibly changes from disabled for zero to enabled for 2.00. The keyboard leaves the example and effective date visible. Full $4.08, partial $2.04 and restored $4.08 keep their uncertainty labels. |
| A07 · estimate, details, details-scrolled, readings and both dismissed states | Pass for touch. The pairing explanation clears the tab bar. The readings popover fits the density assumption and verification limit. Outside dismissal restores each position. Full details show 8.5 L/100 km and $1.700/L with the manual source. |
| A08 · A01-readings | The disclosure names saved readings, available airflow, VIN and route exclusions. The separate diagnostics action is visually distinct. |

### Standard · final-standard-alt

Reviewed all full-screen PNGs under each row prefix. Light for A01 and A05–A08, dark for A02–A04 and A09. Verdicts cover the pictured states.

| Workflow | Visual review |
|---|---|
| A01 | Pass. All three figures fit one line. The warning precedes the price action and the scroll end exposes both captions above the tabs. |
| A02 | Pass. The corrected message explains why 35.7% and Gasoline cannot establish usage. The grade limitation fits the popover. Dismissal preserves the time and removes no context. No pricing action. |
| A03 | Pass. Direct fuel has no 019D warning or empty tank row. The rate and $1.700/L saved price fit under Fuel details, including after scrolling. |
| A04 | Pass. The default 1.02 L and $1.73 are explicitly partial and provisional with 12 of 24 km covered. Help repeats the distance and explains pairing. Dismissal preserves the subtotal. |
| A05 | Pass. Set fuel price appears without a cost. Cancel discards 2.00. The regional form leaves space below the survey link for the native menus. Blank grade disables Save. Toronto West and Premium expose a dated $1.700/L quote, then $3.47 after Save. |
| A06 | Pass. Zero disables Save. The corrected entry, date and instructions clear the keyboard. Full, partial and return show $4.08, $2.04 and $4.08 without changing fuel. |
| A07 | Pass for touch. Both anchored popovers and their dismissed states fit. Expanded and scrolled details identify the saved price. Collapse restores room for the readings card. |
| A08 | Pass for the normal flow. The later settled Browse sheet supersedes the transitional capture in final-id-primary. The native close control returns to the same report. The local folder’s large blank center has an explicit empty state. The filename and Save remain clear. Save returns to the report. |
| A09 | Pass. The 1 km fixture leaves ample room after the independent trip diagnostics action. The short report stays top-aligned without inventing fuel or offering an empty fuel export. |

### Cross-checks · final-id-primary, final-compact-primary and final-compact-alt

Reviewed all captures for A02–A06 and A09 across these three sets. Together with final-standard-alt, the pictured states pass on both sizes in both themes.

- A02. Compact scroll restores the timestamp, Gasoline, export and disclosures above the tabs. Help fits without obscuring its anchor. Standard shows the whole short report.
- A03. The compact expansion initially sits below the fold. The scrolled captures confirm both values and Edit fuel price are reachable. Standard has room to expand in place.
- A04. Both caveats fit before scrolling. Compact needs a scroll for the exact distance, also available in help. The popover extends onto the tab background without clipping text. Standard shows coverage inline.
- A05. Both menus, regional setup, selected quote, number pad, cancellation and saved report match the reviewed flow. The compact footer fits between the pickers and survey. Standard leaves breathing room below the survey link.
- A06. Both keyboard states leave Save and the start date visible. The partial amount retains its scope. Returning restores the original full drive with the new price.
- A09. Both sizes keep missing data explicit. Space below diagnostics varies with height and needs no extra content.

### Final cross-check · A01, A07 and A08

Reviewed the remaining standard dark and compact light reports and both compact Files flows. **All nine workflows pass visual review for the captured touch paths** across 152 full-screen images, 38 per set. The four final folders are `final-id-primary`, `final-standard-alt`, `final-compact-primary` and `final-compact-alt`.

- A01. The compact light warning fits before the tabs. Standard dark presents the amounts in one row. Each scroll end shows the complete disclosure.
- A07. Both help messages fit and dismiss to the same content. The scrolled expanded view confirms the rate and applied price clear the tabs. The native popover uses outside dismissal in place of the prototype’s Done button.
- A08. The settled standard dark and compact sheets open in On My iPhone. Both empty and occupied folders leave filename and Save visible. The space between toolbar and filename belongs to Files. Cancel and Save return to the same totals and position. The settled standard captures replace the first transitional image.

### Open review

Unverified presentations include the expanded date picker, saved-price history, regional loading, unavailable and recovered states, an inapplicable saved price, price save failure, export failure and retry. Hardware keyboard dismissal, VoiceOver, larger text, persisted settings after relaunch and the independent accuracy check remain open. No approval is implied for these cases.
