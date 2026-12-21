# M2.6 v2.1 · A weekly letter from CarPal

[Open the demo](index.html) in a browser. Tap Read letter or Notification. Quiet and Limited open through Driving insights only. Reset restores the original unread issue. Saving lasts for this demo session only.

[Architecture constraints](QA.md) · [Supporting statistics concept](../v1/README.md)

Help a driver spot patterns worth acting on. Replace the comparison-first entry with a short letter for the selected car and completed local week. Keep underlying charts in Driving insights. Lead with the effect on time or money, grounded observations and one optional experiment. Use the existing results-first style. Keep calculations behind a disclosure.

## Product rules

Create one stable letter per vehicle and completed week, using only eligible Driver trips and available local evidence. Show an unread invitation in Garage only for an actionable issue. Quiet and Limited are archive-only. Dismissing hides that invitation without deleting the letter. Opening marks it read on every surface. A notification is optional, requires permission and opens that same letter. Never require notification access. Save an experiment only on explicit tap. Persist by letter ID. Tapping again removes it. No calendar events, reminders or vehicle commands.

Lead with the strongest story. Add distinct, useful observations with independent evidence and explicit time windows. Omit weak or repetitive points. Give each its own disclosure. Prefer recurring time impact to a weaker fuel observation. Use comparable route and direction, weekday and departure window. Exclude trips with gaps in the relevant evidence. Never infer a destination label, intent, traffic cause or guaranteed savings. An isolated episode cannot establish a habit. Quiet means adequate data with no clear change. Limited means insufficient comparable evidence. Neither warrants a coaching prompt.

## Simulated issue · Dec 14–20 · 2020 Lexus

- **Commute** · Three weekday return trips after 5 pm took about 10 minutes longer than usual. Much of the difference was time stopped with the engine running. If your schedule allows, try a slightly earlier departure once and compare. Evidence shows 36, 38, 40 minutes against 26, 28, 30 on three comparable prior trips. Medians are 38 and 28 minutes. Median stopped time was 12 versus 3 minutes. These are differences between medians, never a claim about what caused the delay.
- **Fuel** · Future concept requiring new data collection. Across four departures, the engine ran for 20 minutes before moving. Estimated fuel used was 0.40 L, about $0.64 at the saved $1.60/L price. Integrate valid direct fuel flow over those same intervals. Avoid extrapolation. Suggest getting ready before starting when feasible, preserving time needed for visibility. This is observed cost, not promised savings.

## Acceptance criteria · v2

Use a clean local fixture unless otherwise stated. Verify each row on the frozen prototype and again on the production build. Capture full-screen states in both themes and a sequence for each interaction.

| ID | Starting state and actions | Expected result | Verification |
|---|---|---|---|
| AC-01 | Reset → Garage → dismiss unread invitation | Invitation disappears. The saved letter remains available. | Capture Garage before and after. |
| AC-02 | After dismissal → Driving insights → open issue | Dec 14–20 Lexus letter opens. No new letter is created. | Compare vehicle, week and story across entry points. |
| AC-03 | Fresh Garage → open invitation → Back | Commute opens. Back restores Garage without an unread invitation. | Reopen via insights and check read status. |
| AC-04 | Simulated Notification → open letter → Back | Same issue opens directly. Back exits normally. | Check issue identity and no duplicate unread item. Device QA also denies notifications and verifies manual access. |
| AC-05 | Commute → expand evidence → collapse | Ten-minute difference and stopped-time context agree with the six drives. Details hide again. | Recompute medians and compare collapsed and expanded copy. |
| AC-06 | Commute → save experiment → Back → reopen → remove | Saved choice survives navigation. Removal reverses it without sending anything. | Capture both toggle states and check for duplicate saves. |
| AC-07 | Select Fuel → open evidence | Four departures, 20 minutes, 0.40 L and approximately $0.64 match. No promised savings. | Multiply litres by saved price. Check no Commute text leaks through. |
| AC-08 | Select Quiet | Reassuringly neutral summary, no unsupported claim or experiment. | Verify evidence is adequate and no invented change appears. |
| AC-09 | Select Limited | Missing evidence is clear. No trend, zero-as-missing or coaching. | Compare with Quiet. |
| AC-10 | Change story and save an experiment → Reset | Original unread Garage fixture returns with no saved experiment. | Reopen Commute and verify initial state. |
| AC-11 | Use keyboard to open, dismiss help and go back | Named controls, visible focus and predictable return. | Record keyboard path. Repeat with VoiceOver on device. |

Production QA additionally checks vehicle isolation, duplicate scheduled deliveries, stale notification routing, role corrections, missing fuel prices and incomplete sensor coverage. Scenario controls and Reset are prototype-only.


## Design review

PM and UX reviewed simulated workflows in Chrome. For local replay use Node 22, playwright-core, Chrome on macOS and an empty actual directory beside check.cjs. Run node check.cjs. Attach independent native QA and UX evidence by ID after implementation. The demo uses authored examples, simulated notifications and a static Garage image.

| ID | Prototype evidence | Design | Native QA and UX |
|---|---|---|---|
| AC-01 | [01](evidence/01.png) [01a](evidence/01a.png) | Pass | Untested |
| AC-02 | [02](evidence/02.png) [02a](evidence/02a.png) | Pass | Untested |
| AC-03 | [03](evidence/03.png) | Pass | Untested |
| AC-04 | [04](evidence/04.png) [04a](evidence/04a.png) | Pass | Untested |
| AC-05 | [05](evidence/05.png) | Pass | Untested |
| AC-06 | [06](evidence/06.png) | Pass | Untested |
| AC-07 | [07](evidence/07.png) | Pass | Untested |
| AC-08 | [08](evidence/08.png) | Pass | Untested |
| AC-09 | [09](evidence/09.png) | Pass | Untested |
| AC-10 | [10](evidence/10.png) | Pass | Untested |
| AC-11 | [11](evidence/11.png) [11a](evidence/11a.png) [11b](evidence/11b.png) | Pass | Untested |

## AC-12 · Multiple insights

Open Commute from Garage. Read the evening delay and the separate 30-day acceleration pattern. Expand each independently. Verify 12 and 8 events across 200 km each yield 6 and 4 per 100 km. Switch to Quiet or Limited and verify the trend disappears. [Example](evidence/12.png). Native verification pending.

Demo text and SVG are fixtures. For production, compute eligible facts locally, compare like driving conditions and coverage, and keep numbers and dates locked. Optional on-device language selection can order approved observations, with deterministic phrasing available offline. Never infer distraction or blame. Compose artwork from reusable layers using observed drive times, with a neutral fallback. Keep it stable for the issue and avoid recreating private routes.
