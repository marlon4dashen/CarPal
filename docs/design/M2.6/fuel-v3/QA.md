# Fuel readings QA · v3

## Independent prototype replay

All nine [PM workflows](workflows.md) passed in offline Chrome 159.0.8154.113. The [evidence matrix](evidence/README.md) covers 152 full viewports at 320 × 568 and 390 × 844, light and dark, on HTML SHA-256 `be1a25da646f90171a9880f50fe9ac2d2e08da7d4b5be19ee9c2e41a4d4750ed`.

Run [check.cjs](check.cjs) with Node 22 and playwright-core 1.66.1. Set CHROME for installations outside /Applications. To preserve the reviewed references, direct the replay to a fresh output directory.

```sh
NODE_PATH=/tmp/m26tools/node_modules EVIDENCE=/tmp/fuel-v3-replay node check.cjs
```

| Workflow | Browser evidence |
|---|---|
| A01 | 2.04 L and $3.47 appeared with the provisional label and accuracy warning. |
| A02 | The 35.7% tank level and gasoline category appeared without a consumption or price claim. Help explained grade uncertainty. |
| A03 | The direct result showed 2.04 L without the provisional warning. Details showed 8.5 L/100 km. |
| A04 | Partial and provisional status stayed visible next to the 1.02 L and $1.73 subtotal. Help confirmed 12 of 24 km. |
| A05 | Cancelling manual entry left price unset. Selecting Toronto West and Premium enabled regional pricing and restored $3.47. |
| A06 | Zero disabled Save. Entering 2.00 gave $4.08 on the full drive and $2.04 on its partial counterpart. Returning retained $4.08. |
| A07 | Outside tap and keyboard Escape preserved the scroll position. Details showed rate and pricing. Readings help explained the 730 g/L assumption. |
| A08 | Cancel produced no file. The [saved synthetic JSON](evidence/CarPal-Fuel.json) matched a strict field and value comparison including 181 elapsed-time samples. No identity, VIN, route or coordinates appeared. |
| A09 | The empty scenario hid the readings card and fuel export. Reset restored the full example. |

These browser checks use synthetic data. Native recording, system picker behavior and field accuracy require separate evidence.

## Native replay

Sol replayed the nine workflows on iOS 26.5 with saved synthetic drives. Application source revision SHA-256 `52f7e457b96827fa769f7cb59af500814046bd0604100f8c78f1e9c0b6e46a4a` (`git diff HEAD -- CarPal | shasum -a 256`). Standard evidence uses iPhone 17 Pro and iPhone 17 (402 × 874 pt). Compact evidence uses iPhone SE third generation (375 × 667 pt). All workflows are exercised by `CarPalUITests/NX300Vehicle3DJourneyTests.swift`. The ordinary scenarios use a dated CAD 1.70 manual price under the offline fixture exception in [README.md](README.md). A05 exercises the synthetic regional quote.

The first two native runs used app diff `f56d54f5358eb2dc90a5f7a7eaac07d1317e6834df9fe74fc6039bcc0e53d447`. They initially exposed XCTest coordinate rounding, ambiguous picker selectors, and report rows reported as hittable beneath a fixed tab bar. The corrected harness tolerates floating-point rounding for the 44 pt controls, selects the explicit grade, enters numerical characters individually, and scrolls report controls into the unobstructed viewport before tapping. Native iOS Files may open either on Browse or on a previously selected local folder. Only the Browse root has a visible Cancel button; a remote accessibility proxy labelled Cancel can overlap More in the folder view.

### Final revision results

| Workflow | Standard light/dark | Compact light/dark | Native evidence |
|---|---|---|---|
| A01 | Pass / Pass | Pass / Pass | 2.04 L, $3.47 and provisional label displayed. Accuracy warning visible. |
| A02 | Pass / Pass | Pass / Pass | 35.7% tank and gasoline, no fuel amount/cost/price action. Readings help opened and dismissed. |
| A03 | Pass / Pass | Pass / Pass | Direct 2.04 L, no provisional warning, expanded rate 8.5 L/100 km. Competing readings and direct priority additionally tested in [unit.md](unit.md). |
| A04 | Pass / Pass | Pass / Pass | Partial provisional 1.02 L and $1.73, coverage 12/24 km; help dismissal returns to same saved result. Boundary pairing, gaps and interruptions covered by native units. |
| A05 | Pass / Pass | Pass / Pass | Draft 2.00 cancelled; no implied cost. Save disabled until grade chosen. Diesel absent for gasoline. Toronto West Premium quote 1.700/L and resulting $3.47. |
| A06 | Pass / Pass | Pass / Pass | Zero disabled Save. Corrected 2.00 produces $4.08 full and $2.04 partial and retains $4.08 on return. Compact saved record independently present in simulator preferences after the next launch. |
| A07 | Pass / Pass | Pass / Pass | Estimate and readings help buttons have distinct accessible names and 44 pt targets within numerical tolerance. Help opens and dismisses outside. Details expand and show 8.5 L/100 km and saved price. |
| A08 | Pass / Pass | Pass / Pass | Both viewport sizes and themes cancelled, reopened Files, selected On My iPhone and explicitly saved. The four actual local files were byte-identical. |
| A09 | Pass / Pass | Pass / Pass | Empty trip retained distance and omitted fuel consumption, cost, pricing and fuel export. Prototype-only Reset checked independently above. |

### Same-revision evidence

The 152 full-screen screenshots are in `/tmp/FuelV3Evidence/`. Files are named by PM row and presentation. `final-id-primary/` and `final-compact-primary/` use dark for A01/A05–A08 and light for A02–A04/A09. `final-standard-alt/` and `final-compact-alt/` use the opposite themes. The matching XCTest result bundles are `/tmp/FuelV3-final-id-primary-rest.xcresult` (5 passed), `/tmp/FuelV3-final-compact-p.xcresult` (A05/A06 price passed; A01/A07 completed before export selector failure), `/tmp/FuelV3-final-compact-other.xcresult` (9 passed), and `/tmp/FuelV3-final-standard-alt.xcresult` (6 passed including native Files export). The final remaining bundles `/tmp/FuelV3-final-id-last.xcresult` and `/tmp/FuelV3-final-compact-last.xcresult` passed all 2 and 3 cases respectively. Each viewport/theme combination has 38 named captures, with every A01–A09 row represented. The earlier compact harness failure was superseded by the completed explicit export replay. All nine row workflows passed on the final source revision.

### Actual native Files export

The standard alternate workflow cancelled when the Files picker opened, confirmed the report remained visible, reopened the picker and explicitly saved to On My iPhone. The actual local `CarPal-Fuel.json` was copied from simulator-only File Provider Storage to `/tmp/FuelV3Evidence/final-standard-alt/CarPal-Fuel.json`. The repository copy [CarPal-Fuel.json](CarPal-Fuel.json) has SHA-256 `c7d5dfda3b0dbcc29a2358e3a5c8403afc47392b458e832508e7e941cff2df18` (58,122 bytes). [review.py](review.py) independently reproduced 2.04 L from 181/181 retained sample frames, over 1,800 seconds and 24 km. Schema 1 recorded simulation, provisional source 019D, complete coverage, recorded frame count, retention stride 1, 730 g/L density, 0.02 g/s/count, raw vehicle and engine words, elapsed seconds, recording segment, received outcome, flow delay, speed, RPM, airflow, raw tank and type. The field allowlist excluded trip/vehicle identity, VIN, name, route, coordinates, absolute time, adapter/network identifiers, pricing, market and grade. The other three native size/theme replays saved byte-identical files. Compact light preserved the earlier file with the system Keep Both action, producing `CarPal-Fuel 2.json`. Native unit [retained-export evidence](unit.md) additionally checks thinning metadata and persisted report byte stability.

### Remaining coverage beyond synthetic row replays

The independent hardware reference drive, reopening the same stored vehicle/trip after process relaunch, forcing unavailable and recovered regional service, native hardware keyboard dismissal and forced failed-export retry remain open. The in-memory fixture permits reliable saved-trip interaction but does not reopen the same mock vehicle UUID after relaunch. The simulator-local price preferences were independently inspected after relaunch, and unit checks establish effective-date, vehicle and simulation separation, provisional weekly exclusion, and retention metadata. The prototype verifies keyboard Escape and click-outside dismissal. No physical-device or on-car data was used.
