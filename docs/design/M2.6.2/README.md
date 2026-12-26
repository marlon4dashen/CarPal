# M2.6.2 · Trip time, idling and warm-up

Design draft 1 for owner review · [Try the report](index.html) · [PM workflows](workflows.md) · [Recorder design](architecture.md) · [Scan investigation](scan.md)

Open a saved trip and choose Efficiency. Start with Complete, then compare Gaps and Warm. The prototype uses synthetic drives. It extends the [per-trip evidence plan](../M2.6/trip-evidence.md) before weekly comparisons.

The first question is how much time the car spent stopped with the engine running. Idle fuel is part of total consumption. The second question is how coolant changed from the earliest observation. A temperature rise can happen while moving or stopped. Adding warm-up time or fuel to the other totals would count part of the drive twice.

The recorder starts after movement. Show the first observed coolant temperature and its timing. Reserve claims about cold starts for future evidence near engine start. A possible next step is to sample engine runtime and coolant together during an already verified connection before departure. Never infer an unobserved warm-up from an isolated parked scan.

For owner review, consider whether the observed temperature and elapsed time answer the question before expanding collection. Keep regional pricing, weekly comparisons and any estimate of avoidable cost outside this slice. Native UI, physical validation and production accessibility checks remain open.
