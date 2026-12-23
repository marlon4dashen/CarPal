# Per-trip fuel and cost · PM workflows v1

[Open prototype](index.html) · [Collection plan](../trip-evidence.md)

A driver reviewing a saved trip needs to know how much fuel the car reported, how much that fuel may have cost and how much of the drive the estimate covers. The existing card uses vehicle pricing settings. Here an edit belongs only to the selected trip. Keeping the original quote allows undo without a network request. Never extrapolate missing litres from distance or airflow.

Start at the saved trip’s Efficiency view. Reset before each row. Each scenario stands for a different trip. Record the full viewport before and after every change and preserve the action sequence. Compare the same states on iOS when built. The scenario selector and Reset are prototype controls. No location, account, Bluetooth or network access is required. Prices are simulated Canadian dollars. No live provider or weekly calculation is in scope.

| ID | Starting state | Ordered actions | Expected result and saved state | Prototype and QA evidence |
|---|---|---|---|---|
| F01 | Complete 24 km trip | 1. Select full. 2. Inspect the estimate and price source. | 2.04 L, 8.5 L/100 km and estimated $3.47 at $1.70/L. Toronto West premium and survey date identify the regional estimate. No edit. | Full · capture values, units and source. |
| F02 | Only half of 24 km has paired readings | 1. Select partial. 2. Compare coverage and totals. | 12 of 24 km covered. 1.02 L, 8.5 L/100 km and $1.73 apply only to the covered part. Limitation visible with help closed. | Partial · verify both distances and subtotal. |
| F03 | NX without verified fuel use | 1. Select unsupported. 2. Inspect available actions. | Distance remains. Explain missing fuel. No invented litres, rate, cost, price edits or retry. | Unsupported · capture missing-data state and controls. |
| F04 | Complete readings without price | 1. Select missing. 2. Tap Try again. 3. Wait for the simulated quote. | Cost unknown with manual entry available. Show pending state without duplicate retry. Recover to $3.47. Distance, 2.04 L and 8.5 L/100 km stay fixed. | Missing → checking → resolved · capture all three. |
| F05 | Less than 1 km covered | 1. Select short. 2. Inspect results. | 0.6 km, 0.06 L and estimated $0.10 remain available. Withhold the normalized rate. | Short · verify absent rate and available totals. |
| F06 | Full at $1.70/L | 1. Tap Edit fuel price. 2. Enter 2.00. 3. Save. 4. Select partial. 5. Return to full. | Editor closes. Manual $2.00/L gives $4.08 on full, unchanged after return. Partial retains $1.73. Fuel and distance unchanged. | Editor → full → partial → full · verify source and scope. |
| F07 | Full at regional price | 1. Edit fuel price. 2. Enter 2.00. 3. Cancel. 4. Reopen editor. | No saved edit. $3.47 and the regional source remain. Draft discarded. | Editor → full → editor · check original value. |
| F08 | Full with editor open | 1. Try saving blank, zero, −1, letters, 100 and 1.2345 separately. 2. Correct to 2,000. 3. Save. 4. Reopen and save 0.001. | Reject each invalid entry with feedback. Remain in editor without saving. Accept positive CAD/L with one or two integer digits and up to three decimal places using comma or point. Corrected cost $4.08. At the minimum, display less than one cent. | Invalid → corrected → full · capture error and recovery. |
| F09 | Full after saving 2.00 | 1. Reopen editor. 2. Tap Restore original price. 3. Switch away and back. | Original regional $1.70/L and $3.47 return. Manual value removed only for this trip. | Editor → full → return · compare source to F01. |
| F10 | Partial, help closed | 1. Activate About this fuel estimate. 2. Tap outside. 3. Open again by keyboard. 4. Press Escape. | Explain paired readings and estimated cost. Both dismissals preserve totals, coverage and position. Specific accessible name and at least 44 × 44 target. | Partial → help → partial · inspect accessible name, target and keyboard behavior. |
| F11 | Manual full price and successful missing-price retry | 1. Tap Reset. 2. Inspect full. 3. Select missing. | Original full example returns at $3.47. Missing starts without a quote. No draft or override survives. | Prototype only · compare to initial F01 and F04. |
| F12 | First use, no regional preferences | 1. Select setup. 2. Tap Set up regional prices. 3. Select Toronto West and Premium. 4. Cancel. 5. Repeat and Save. | Cancel leaves cost unknown. Save sets this car’s preferences without GPS and shows estimated $3.47 for this trip. Existing quotes and per-trip overrides stay intact. | Setup → editor → cancel → editor → saved · inspect scope and permission behavior. |

## PM walkthrough · v1

Chrome at 390 × 844, simulated data. SHA-256 of [index.html](index.html) was `161a6be21c8f9fe4a3aaa7e9586c3f7ea048167cac87827885c59d63ceeda869`. PM independently replayed the actions above. See also [QA replay](check.cjs) and [screen references](evidence/). All native checks remain open.

| ID | PM verdict | Observed |
|---|---|---|
| F01 | Pass | 2.04 L, 8.5 L/100 km, $3.47. Dec 14 Ontario survey at $1.70/L for Toronto West premium. |
| F02 | Pass | 12 of 24 km clearly marked with 1.02 L, 8.5 L/100 km and $1.73 for 12 km. Cost and the full Edit fuel price control remained visible at 320 × 568 after shortening the coverage text. |
| F03 | Pass | NX showed 24 km, unverified fuel and no pricing actions. |
| F04 | Pass | Missing price gave manual and retry choices. While checking, neither action repeated. $3.47 returned with unchanged fuel. |
| F05 | Pass | 0.6 km, 0.06 L, $0.10 and no average. |
| F06 | Pass | Full retained $4.08 after visiting partial at $1.73. |
| F07 | Pass | Cancel retained $3.47 and reopening showed 1.700. |
| F08 | Pass after fix | Six invalid values kept the editor open with feedback. 2,000 yielded $4.08. Initial rounding to zero for a positive cost was fixed. Retest at 0.001 showed < $0.01 CAD. |
| F09 | Pass | Restored original $3.47 after switching away and back. Removing a manual price on the unpriced drive returned to missing with retry available. |
| F10 | Pass | Named 44 × 44 control opened coverage and survey details. Outside click and Escape restored the same partial report. |
| F11 | Pass | Reset cleared both a manual override and a recovered quote. |
| F12 | Pass | Cancel left cost unset. Save showed $3.47 on the second car without a location prompt. First car retained the manual $4.08. |
