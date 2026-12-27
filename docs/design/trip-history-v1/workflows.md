# Trip History · PM acceptance v1

[Open the interactive prototype](index.html). Use simulated records. Card selection opens the report. The separate role control edits one trip immediately. Filters change only the visible list, leaving monitoring, stored trips, report calculations and Driving insights unaffected.

| ID | Start and ordered actions | Expected result and evidence |
|---|---|---|
| H1 | Reset to five trips. Scan the newest and older cards. | Cards stay newest first. Compare date and time, elapsed duration, approximate distance or unavailable status, role, source, event count, latest brief and older status against the fixtures. Preserve warnings, incomplete and estimated endings in text. Only the actual newest trip can be latest. |
| H2 | Tap a card outside its role control. Return from the report. | The matching report opens without an editable travel picker. Return restores the list. |
| H3 | Tap Unconfirmed on the 20 min trip. Choose Passenger. Open the report and return. | The menu offers Unconfirmed, Driver, Passenger and Transit. Only that card changes. The report uses the corrected role. Selecting a role alone never opens the report. |
| H4 | Open filters. Choose Driver, set duration to 10–35 min and distance to 3–24 km. Tap Show 1 trip. | Only the incomplete 35 min, 24 km drive appears. The 8 min drive falls outside the inclusive ranges. Blank bounds are unrestricted. Unknown distance cannot satisfy a distance bound. Record matched cards and the active filter indicator. |
| H5 | Reopen applied filters. Change a bound and cancel. | The previous criteria and matching list remain. Reopen to confirm the discarded edit is gone. |
| H6 | Enter a minimum greater than its maximum. Try applying. Correct the range and apply. | The invalid range stays editable with a clear reason. Only valid values update results. |
| H7 | Set minimum duration to 60 min with no maximum. Show zero trips. Clear filters from the empty view. | The empty view identifies filtering as the reason. Clearing restores all saved trips and preserves role edits. |
| H8 | From a filtered list, open filters, tap Clear and show all trips. | All roles and unrestricted ranges are restored after confirmation. Trip order and saved roles remain intact. |
| H9 | Reset. Select Fail next save. Change Unconfirmed to Driver. Retry the same change. | The failed edit keeps Unconfirmed visible with a reason. Retry updates only that card. |
| H10 | Show Driver trips with blank ranges. Change the 8 min trip to Passenger. Clear filters. | The changed trip leaves the filtered list and reappears as Passenger after clearing. |
| H11 | Compare trips with and without saved GPS points. | Only the former shows a read-only map. Check the recorded line, gaps, ring and checkered flag. Tapping it opens the report. |

Production validation should also cover interrupted monitoring, no saved trips, unavailable distances, locale-specific decimals, large text, VoiceOver and compact screens. On save failure retain the old role and offer retry. Verify separate accessible names and 44-point targets for the report and role controls.

## PM walkthrough · Headless Chrome, 390 × 844

| IDs | Prototype verdict | Observed result |
|---|---|---|
| H1–H3 | Pass | Five cards in descending order, with two phone trips and a two-event warning. Changing the latest role to Passenger kept history open. The report showed Passenger without a picker. Back restored history. |
| H4–H6 | Pass | Combined criteria returned only the 35 min drive. Cancel restored the 10 min minimum. A 60–35 min range showed a correction message. Removing the upper limit allowed submission. |
| H7–H8 | Pass | Zero matches showed Clear filters. Clearing in the list and clearing in the sheet followed by confirmation both restored five cards. |
| H9–H10 | Pass | Failed save retained Unconfirmed. Repeating the selection saved Driver. Changing the 8 min Driver to Passenger removed it from the Driver list. Clearing restored all five with the corrected role. |
| H11 | Revised | The saved route and symbolic endpoints replace the plain area map. See the native review. |

The prototype stores edits in memory. Confirm persistence after relaunch, estimated ending labels and native controls separately.
