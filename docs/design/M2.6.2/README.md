# M2.6.2 · Trip time, idling and warm-up

Design draft 2 for owner review · [Try the report](index.html) · [Original PM workflows](workflows.md) · [Recorder design](architecture.md) · [Scan investigation](scan.md)

The [chart preview](index.html) opens directly on Efficiency. Switch between Time, Fuel and Cost, select a slice or legend row and tap the centre to restore the total. Tap the coolant line or use the arrows to inspect a reading. Start with Complete, then compare Gaps and Warm. The prototype uses synthetic drives. It extends the [per-trip evidence plan](../M2.6/trip-evidence.md) before weekly comparisons.

The first question is how much time the car spent stopped with the engine running. Idle fuel is part of total consumption. The second question is how coolant changed from the earliest observation. A temperature rise can happen while moving or stopped. Adding warm-up time or fuel to the other totals would count part of the drive twice.

The recorder starts after movement. Show the first observed coolant temperature and its timing. Reserve claims about cold starts for future evidence near engine start. A possible next step is to sample engine runtime and coolant together during an already verified connection before departure. Never infer an unobserved warm-up from an isolated parked scan.

For owner review, consider whether the observed temperature and elapsed time answer the question before expanding collection. Keep regional pricing, weekly comparisons and any estimate of avoidable cost outside this slice. Native UI, physical validation and production accessibility checks remain open.

## Chart revision

[Original prototype](draft1.html) · [Cost](evidence/chart-Cost.png) · [Time](evidence/chart-Time.png) · [Gaps](evidence/chart-Gaps.png) · [Light](evidence/chart-Light.png)

| Check | Preview result |
|---|---|
| Complete | 20 min, 1.80 L and CAD 3.06. The idle portion is 4 min, 0.06 L and CAD 0.10 at CAD 1.70/L. |
| Temperature | The example reaches 80°C at minute 6. Advancing one minute shows 83°C. |
| Gaps | Partial amounts replace uncertain fuel and cost shares. The trace breaks between minutes 5 and 10. |
| No price | Add fuel price applies a simulated price for this preview only. |
| Reset | Returns to Complete in dark mode with Cost selected. |

Browser walkthrough at 390 × 844 with simulated data. The original PM and UX reviews refer to draft 1. The browser prototype uses synthetic data. See [native implementation](native.md) for the app.
