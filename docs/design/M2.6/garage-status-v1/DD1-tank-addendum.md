# DD1 addendum · Tank reading accuracy

Applies to the [Garage design](README.md), [interactive reference](index.html?state=G01) and [AC1](workflows.md). The archived prototype remains frozen at the approved hash. This addendum supersedes only how a reported tank percentage is qualified and explained.

The owner observed that the Lexus fuel level reading (OBD 012F) sometimes rises after a drive. The observation does not establish a cause, a refill, a particular amount of fuel used or an error margin. Keep the reported percentage and the original time and source. Do not use changes in this reading to calculate consumption.

| AC1 row | Action | Expected visible and spoken result |
|---|---|---|
| G01, G02, G03, G06, L01–06 | View the Garage with a tank reading from the car or a saved drive. | Under “Tank level”, display “About 62%” as a single localized value. Keep the gauge and original timestamp. Verify “About 0%” and “About 100%” remain readable and distinct from missing data. |
| G03, G04 | View a vehicle with no reading. | Show “Unavailable” without a qualifier or gauge. Preserve available mileage and manual attribution. |
| G05 | Open and dismiss About car readings. | Add “The tank reading can rise after a drive, even without refueling.” Retain source, date and manual mileage guidance. Dismissal restores position. |
| A01 | Increase type size, scroll to readings, open and dismiss help. | Keep “About” with the spoken percentage. Allow wrapping without truncating the value or hiding the odometer. Keep the specific help label and 44-point target. |

Keep the original date, odometer, warnings, simulation label and Drive monitoring actions visible or reachable. Review the changed Garage and help popover in both themes, on standard and compact devices, including the large type layout. The verbal qualifier avoids relying on recognition of a mathematical symbol.
