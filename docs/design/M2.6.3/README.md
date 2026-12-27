# M2.6.3 · Advanced driving intelligence

Design draft 1 · Owner review pending · App baseline `9d5fad3`

[Try the prototype](index.html) · [PM walkthrough](workflows.md) · [Data and checks](architecture.md) · [UX review](UX.md)

## What happened on this drive?

In the preview, tap the 20 min Driver trip, then open **Driving patterns** on Habits. Select a bar, compare **Gaps** and **Older** with the complete trip, then use **Reset** to return to Trip History. Keep the route and driving events in place. A single collapsed section lets the driver choose how much detail to see. No new tab, trip history badge or weekly score.

1. **Where did I spend the time?** Compare stopped time and four moving speed ranges using bars on one scale. Tap a row to inspect distance and time. Distance helps explain why a short faster stretch can account for much of a journey.
2. **How much fuel did moving take?** View consumption per 100 km where fuel and distance were recorded together. For example, 1.20 L over 12 paired km gives 10.0 L/100 km. Do not average individual rates or divide by stopped distance. Require at least 1 km of paired distance for each displayed rate. Keep provisional fuel visibly qualified.
3. **How often did I wait?** Inspect recorded stops, the longest wait and how much stopped time had engine activity. A brief stop need not qualify as a long-stop event. Keep the existing Driving events criteria unchanged.

## Boundaries

[Efficiency](../M2.6.2/README.md) still owns total fuel, cost, idle share, before-driving fuel and coolant warm-up. Avoid another donut or a second price editor. Driving patterns covers the journey after departure. Engine speed can distinguish running from zero RPM when available. A stopped car alone cannot identify traffic, a red light, a pickup or an avoidable delay. Speed ranges cannot establish road type, speed limits or safe driving. Do not recommend a driving speed from this comparison.

Use existing vehicle readings, with no new location, traffic or weather service. Use a small per-trip summary before chart samples are reduced. Earlier reports retain their existing evidence. Do not present partial history as complete. Phone-only and non-driver reports do not gain vehicle measurements. No change to trip capture, storage or native screens in this design iteration.

## Review decision

Review whether the speed ranges and waiting detail are useful together in Habits. Keep cross-trip rankings, route comparisons and weekly coaching for later design. Before release, validate paired fuel and stop recording against real trips, including interruptions and engine restarts. Native QA and simulator review begin after implementation.
