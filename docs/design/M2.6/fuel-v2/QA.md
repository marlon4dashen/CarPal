# Fuel prototype QA · v2

Independent design replay of the [PM workflows](workflows.md) using the [browser checks](check.cjs). The [full viewport evidence](evidence/README.md) records the tested HTML hash and links each interaction to light and dark captures at 390 × 844 and 320 × 568. Rows ending in `-end` show the bottom of the scroll area. Identical views share one file. The replay captured all 260 views on v2. It linked 178 views to byte-identical v1 images, leaving 60 distinct new files. All links resolve.

The tested HTML SHA-256 was `d7865884a899c1558c946c12cd2d1540efbd303326e568f6dfad4a5231ee0fbb`.

Run from this folder with Node 22, playwright-core 1.66.1 and Chrome 159. Use the installed module directory for NODE_PATH and set CHROME if the browser is outside /Applications. Use EVIDENCE to direct a fresh replay outside the reference folder.

```sh
NODE_PATH=/tmp/m26tools/node_modules EVIDENCE=/tmp/fuel-replay node check.cjs
```

| Workflow | Design result in all four configurations |
|---|---|
| F01 | Pass. Full trip showed 2.04 L, 8.5 L/100 km and $3.47 CAD with Toronto West premium at $1.70/L and the Dec 14 survey date. |
| F02 | Pass after compact layout and text revision. The covered 12 of 24 km showed 1.02 L and $1.73. |
| F03 | Pass. The NX showed 24 km, a last reported tank level of 35.7% at 9:31 AM and gasoline. No grade, numeric litres, cost, edit or retry appeared. The named tank help target was at least 44 × 44. Its explanation separated tank level from usage. Done, tapping outside and Escape preserved the reading. |
| F04 | Pass. Missing price allowed entry. Retry showed checking, prevented a second retry, then recovered $3.47 without changing fuel or distance. |
| F05 | Pass. 0.6 km showed 0.06 L and $0.10 without an average rate. |
| F06 | Pass. A $2.00 edit yielded $4.08 for this trip. Partial retained $1.73 and returning preserved the edit. |
| F07 | Pass. Cancelling restored the survey amount and reopening discarded the draft. |
| F08 | Pass. Blank, zero, negative, letters, 100 and four fractional digits each triggered an accessible invalid state and visible feedback. Comma input 2,000 recovered to $4.08. A positive amount below one cent displayed below $0.01. |
| F09 | Pass. Restoring the quote survived switching trips. |
| F10 | Pass. The named info button measured at least 44 × 44. Tap outside and keyboard Escape preserved report position and text. |
| F11 | Pass. Reset cleared the manual amount and the recovered quote. |
| F12 | Pass. Gasoline provided three options with no default and disabled Save. Diesel was absent. Cancel left cost unknown. Explicitly saving Toronto West premium showed $3.47 and preserved the other examples’ override and regional subtotal. |
| F13 | Pass. Unknown fuel type offered four options, including Diesel. Save was disabled until selection. Cancelling and entering $2.00 per litre yielded $4.08. Removing the edit restored the missing price. Selecting Toronto West Diesel at $1.65/L yielded $3.37 with no change to 2.04 L or 8.5 L/100 km. |

Additional paths covered Trip History and return, Habits, Health, Efficiency, every help variant, entering and removing a price on a missing quote. No horizontal viewport overflow, page exceptions or HTTP requests occurred during the offline replay.

The full-screen images show the closed selectors before and after the selection. Browser-native dropdown overlays are outside the page screenshot. The replay checked the exact available choices and disabled state in the DOM.

Browser-only evidence. Both tank level and gasoline are simulated values. The supplied parked scan returned both 012F and 0151. Sustained availability during a drive remains unverified. Native persistence, virtual keyboard, accessibility services, actual vehicle measurements and real regional prices remain unverified.
