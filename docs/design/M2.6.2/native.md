# M2.6.2 · Native trip efficiency

The owner approved the interactive chart revision and added parked monitoring to this iteration. The proposed Before driving section received UX review before implementation.

## Collection

Automatic monitoring uses the existing verified adapter and single serialized reader. The parked accumulator retains a first observation, latest frame and running totals in memory. It requires matching runtime replies, positive RPM and zero speed. Reject mismatched runtime progression and intervals longer than ten seconds. Connection changes, diagnostic pauses, failure and vehicle changes clear the accumulator. Attach it only when the trip starts within ten seconds of the last reading. The first runtime indicates how much of startup may have preceded recording. No cold soak or complete ignition-to-departure fuel claim is supported.

The drive uses elapsed seconds between matched observations. Idle time requires a completed wait between movements. A gap or unconfirmed final stop contributes no confirmed idle fuel. The model uses the same accepted fuel contributions as the existing recorder. Other use includes transitions, so it cannot be labeled solely as moving fuel. The saved summary and segmented coolant chart are independent of chart frame thinning. Phone-only and older reports retain their existing presentation.

## Prototype scope

Trip History → saved vehicle trip → Efficiency. Check the Cost, Time and Fuel chart, labels and help, Engine temperature chart and help, and Before driving summary and help. Existing price sheets, readings and export remain available. Production validation still needs physical parked sampling and background continuity, small screens, accessibility, all alternate data states and vehicle-specific validation of provisional fuel. The 80°C example is descriptive.

## Verification

182 Swift tests in 34 suites passed on the iPhone 17 simulator before the final cost display adjustment. The checks include duplicate and conflicting runtime responses, a simulated Lexus fuel interval with a missing sample, runtime resets, idle integration, interruption and persistence.

The iPhone 17 Pro walkthrough used a synthetic saved drive. The fixture supplies pre-departure frames directly and therefore does not establish real adapter latency or connection timing. The UX review passed the breakdown selector, unclassified time, idle fuel, temperature selection, parked readings and all three help popovers. The reviewer identified a cent difference when rounding the two cost shares independently. The display now assigns that cent to other use after rounding idle cost. Stored amounts and slice proportions retain full precision.

The final testTripWarmUp walkthrough passed. [Cost](../../screenshots/trip-cost.png) shows CAD 2.94 plus 0.10 for CAD 3.04 total. [Temperature and Before driving](../../screenshots/trip-temperature.png) show the selected reading and separate 0.03 L estimate.
