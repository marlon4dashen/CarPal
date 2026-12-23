# M2.6.1 · Fuel v2 · Tank level, fuel type and trip consumption

[Try the prototype](index.html) · [PM workflows](workflows.md) · [Lexus validation protocol](validation.md) · [Browser QA](QA.md) · [UX review](UX.md) · [Screens](evidence/README.md)

Design only. This revision extends the [v1 recording and pricing contract](../fuel-v1/README.md). The driver can see the last recorded tank level and use the reported fuel category to simplify price setup even when trip consumption is unavailable. Simulation times and prices are fictional. No raw owner export is stored here.

## Try these three cases

| Simulated trip | Action | Expected result |
|---|---|---|
| NX · No fuel rate | Open the info button by Last tank level. | A timestamped 35.7% reading and Gasoline remain available. No invented litres, grade or cost. |
| First use · Gasoline | Open regional setup and choose the grade purchased. | Gasoline options only. Save requires an explicit selection. |
| Unknown fuel type | Open regional setup or enter a price. | Choose manually without a preselected fuel grade. |

On small screens, scroll below the preview for simulation controls. Reset restores the demo. The simulated NX example represents a drive with no verified rate. A valid rate and a tank reading may coexist. Show the same independent tank and type rows when available on priced trips too. Combined layout, missing individual readings and fuel-type conflicts still need their own design review before native development.

## Collection and data decisions

- **012F · Tank level.** In the supplied parked scan, 5B hex is 91, yielding 91 × 100 ÷ 255 = 35.7%. Request an early and a late reading when possible, with opportunistic refreshes at most once per minute in the existing auxiliary budget. Do not delay a core read or keep the vehicle awake. Store first and latest valid raw byte, decoded percent, sample time, source and status for this trip only. Label the time of the last reading. Do not imply an arrival reading or a current tank level. Preserve a valid zero. If unavailable, omit the row. No tank size is needed. Never convert a gauge difference to trip litres or use it to fill a signal gap.
- **0151 · Fuel category.** Check once per verified vehicle connection and recheck after a vehicle switch. The supplied byte 01 indicates gasoline. Resolve only known, unambiguous codes. A missing, conflicting, unsupported or ambiguous category leaves manual choice available. Never guess octane or ethanol content. A saved driver selection remains in force for compatible categories. A conflict requires confirmation before applying automatic prices to new trips. Never rewrite past quotes.
- **019D · Candidate flow.** Collect only in a future opt-in engineering test. Keep unvalidated readings out of cost, trip consumption and weekly totals. Use [the protocol](validation.md) to decide whether the source is suitable. The existing Capability Scan exports snapshots and cannot test continuous accuracy.
- **Persistence.** Use optional versioned fields in the existing checkpoint, scoped to the vehicle, trip and simulation namespace. Record outcomes separately from values. No lifecycle changes to completed trips, no legacy backfill and no upload of tank or fuel data. Refuelling detection and range predictions are deferred.

## Review boundary

Architecture accepts F01–F02 and F04–F11 under the [v1 constraints](../fuel-v1/README.md). F03 requires preserved sample time, independently nullable fields and honest coverage. F12–F13 require fuel-type filtering and explicit grade confirmation in the editor. The current app does not collect these samples automatically. Browser tests exercise the proposed presentation only. No change to production, polling or device installation is authorized by this design review.
