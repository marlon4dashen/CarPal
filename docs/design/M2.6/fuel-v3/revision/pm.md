# Trip fuel readings v3.1 · PM prototype review

[Offline prototype](index.html) · [Workflow table](../workflows.md) · [UX review](../UX.md) · [Revised screenshots](evidence/README.md)

PM replayed A01–A09 offline in Chromium 159.0.8154.113 on SHA-256 `f07a3dc0b573bfad369965fb797e055c7e9cfa929d72d763b5b3e8df36929324`. The [interaction checks](../check.cjs) ran at 390 × 844 and 320 × 568 in light and dark modes. All 152 viewport checks passed. UX reviewed the same revision including expanded manual price details and reported no blockers. To repeat, copy both scripts and the revised HTML into one temporary directory and run each script there with Node, playwright-core and Chrome.

| Row | Result | Observation |
|---|---|---|
| A01 | Pass | 2.04 L and $3.47 appeared with the provisional 019D label and accuracy warning. |
| A02 | Pass | 35.7% and gasoline remained after Done. The card explained why consumption was unknown. Help clarified grade. No estimate or pricing action appeared. |
| A03 | Pass | Direct details showed 8.5 L/100 km with 2.04 L and $3.47. No provisional label appeared. |
| A04 | Pass | Partial and provisional status stayed visible. 1.02 L and $1.73 covered 12 of 24 km. Help preserved the subtotal. |
| A05 | Pass | Cancelling manual entry left cost unknown. Regional Save required a grade. Toronto West Premium yielded $3.47. |
| A06 | Pass | Zero disabled Save. Saving $2.00/L produced $4.08, $2.04 on partial, then $4.08 on return. Expanded details showed $2.000/L and identified the saved price. |
| A07 | Pass | Outside tap and Escape closed help without moving the report. Details showed the regional rate. Both named help buttons met the 44 CSS pixel minimum. |
| A08 | Pass | Cancel produced no download. Save produced CarPal-Fuel.json with 181 simulated observations including airflow, raw vehicle counts and elapsed time. Exact field comparison excluded identifiers and route data. |
| A09 | Pass | Empty hid readings and export. Reset restored the full example. |

The [independent calculation](../pm.cjs) reproduced 2.04 L over 24 km for both full and direct examples and 1.02 L over 12 km for partial. These examples use unthinned synthetic samples.

The revised context-only explanation matches FuelSummary.swift. Both readings help variants, gasoline grade and source-switching guidance, saved price details and the export disclosure match FuelCard.swift for these fixtures.

## Native PM acceptance

Reviewed the [workflow requirements](../workflows.md), [independent simulator QA](../QA.md), [full-screen UX review](../UX.md) and [native unit results](../unit.md) against the same application diff. Running `git diff 1d62b1a -- CarPal | shasum -a 256` returned `52f7e457b96827fa769f7cb59af500814046bd0604100f8c78f1e9c0b6e46a4a`. QA passed all nine synthetic workflows on standard and compact iPhones in both themes. UX reviewed all 152 native screenshots. PM accepts the captured flows with the limits below. Native fixtures use saved synthetic drives with a dated $1.70/L price for ordinary examples. A05 separately exercises the regional quote.

| Row | PM decision | Evidence and scope |
|---|---|---|
| A01 | Accept | The collapsed card shows 2.04 L, $3.47 and the provisional 019D warning. Unit checks cover fuel eligibility and weekly exclusion. |
| A02 | Accept | 35.7% and gasoline remain after dismissing help. Consumption and pricing stay unavailable. Native popovers dismiss with an outside tap. |
| A03 | Accept | Direct details show 8.5 L/100 km without the provisional warning. Unit checks cover competing sources on one connection. After a reconnect, integration stays with the first source and skips incompatible intervals. |
| A04 | Accept | The partial, provisional subtotal is 1.02 L and $1.73 for 12 of 24 km. Unit checks cover pairing, gaps and interruptions. |
| A05 | Accept tested flow | Cancel discards the $2.00 draft. Regional Save requires a grade. Toronto West Premium produces $3.47. Service loading, outage, recovery and regional settings after relaunch remain open. |
| A06 | Accept tested flow | Zero disables Save. Saving $2.00/L gives $4.08, $2.04 on partial and $4.08 on return. Unit tests check effective dates and weekly aggregation by vehicle and simulation mode. Price isolation across vehicles and modes, date-picker editing and a full relaunch replay remain open. |
| A07 | Accept touch flow | Touch dismissal, named 44-point targets, details expansion and collapse passed. Keyboard activation, Escape and a VoiceOver walkthrough remain unverified on iOS. |
| A08 | Accept normal flow | Files cancellation and explicit Save passed. PM matched all four exports to the [saved example](../CarPal-Fuel.json) by SHA-256, reran `review.py` on the standard light export and reproduced 2.04 L from 181 of 181 observations over 1,800 seconds and 24 km. QA inspected identifiers and metadata. Thinning has unit coverage. Failed export and retry remain open. |
| A09 | Accept | The empty saved trip offers no fuel amount, price or fuel export. Reset belongs only to the prototype. |

The decisions cover only the listed simulator evidence. The [open UX review](../UX.md#open-review) tracks larger text, saved price history, inapplicable prices, save failure and other unverified presentations.

**Hardware validation remains separate.** No independent dashboard or fill-up comparison establishes 019D accuracy. The assumed scale and gasoline density remain provisional. No real driver's export was reviewed.
