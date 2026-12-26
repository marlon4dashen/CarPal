# Milestone design cycle

For prototype milestones, use this cycle as a guide to the primary functional
flow. A standard-simulator smoke check is sufficient for iteration. Defer
small-screen, edge-case, exhaustive row-by-row QA and full-screen evidence
until production validation, and list the deferred checks in the handoff.
The detailed gates below apply when preparing a production release.

Start here for every milestone or sub-milestone, including ideas promoted into milestones. When resuming, check for a verified baseline before coding. Reuse it for unchanged scope. Keep design work separate from production code.

1. **Program Director** opens design_draft. Record the goal, audience, existing experience, constraints and exclusions. Assign PM and UX to separate roles. Keep their work together under the project's milestone documentation, for example docs/design/<milestone>/v1/. Use stable relative links.
2. **Product Manager** designs the workflow, considers alternatives and owns the acceptance criteria (AC). Write one independently testable row per outcome. Specify the starting screen and data, each tap in order, observable response, final state, side effects and what must stay unchanged. Include relevant empty, loading, permission, error, cancellation, retry, return and accessibility paths. Resolve vague criteria before handoff.
3. **UX Designer** builds an interactive prototype with representative simulated data, real copy and the project's visual system. Use Figma if available and authorized, otherwise a local self-contained HTML/CSS/JS prototype or equivalent. Provide an entry point, reset and reproducible state controls. Wire navigation, taps, back and recovery paths. Link each UI row to its screen/state and capture full-screen references. Keep private data out of mocks. For work with no interface, document why visual checks are inapplicable and give an executable behavior example.
4. **Design review**. PM walks the prototype against each row. UX checks interaction, layout, accessibility and relevant device sizes and themes. Architect checks feasibility and data availability. Record reviewer, outcome and evidence per row. Fix dead ends and rerun failed paths. A screenshot alone cannot verify an interaction.
5. **Program Director** gives the user a working link or local file, short try-it steps, AC table and open tradeoffs before implementation. Incorporate feedback. Pause for unresolved product choices or requested sign-off. Otherwise proceed after verified review. Record the DD revision, AC version, immutable prototype snapshot and evidence links as design_approved in the project log and dashboard. Never infer user approval.
6. **Architect** maps every AC ID to reproducible black-box checks, test inputs, device and expected evidence. **Builder** receives those checks, the DD and the same versioned mock. Block missing mappings and report deviations. Changes to intent, behavior or layout go back through design review in a new revision. Retain earlier evidence and invalidate affected results.
7. **Independent QA** repeats each row on the built product. Record build, environment, actual result, evidence and verdict. **UX** compares matching full-screen states side by side with the frozen mock, including layout, copy, gestures, transitions, dismissal and recovery. Capture recordings or step sequences for interactions. Record differences by ID. Unit tests complement this walkthrough.
8. **Delivery** blocks completion for missing, failed, blocked, untested or stale rows and unresolved visual differences. Route defects to Builder and rerun affected checks and regressions independently. PM accepts the resulting experience. PD reports row totals, evidence, deviations and outstanding device checks before release.

## Copy into each milestone

Milestone / goal / exclusions · DD revision · AC revision · prototype snapshot and launch/reset steps · reviewers and dates · build and environment

| AC ID | User goal and starting state | Ordered actions | Expected visible result and saved state | Mock screen or state | QA procedure and required evidence |
|---|---|---|---|---|---|
| AC-01 | … | 1. … 2. … | … | … | … |

Keep the agreed expectations fixed. Append a verification row per AC ID, build and required environment. Use Pass, Fail, Blocked or Untested. A visual N/A needs a reason for non-UI work.

| AC ID | Prototype walkthrough and evidence | Build and device | Actual result and evidence | QA verdict | UX comparison and evidence | Defect and retest |
|---|---|---|---|---|---|---|
| AC-01 | Untested | — | — | Untested | Untested | — |

Example workflow for a trip report

| AC ID | User goal and starting state | Ordered actions | Expected visible result and saved state | Mock screen or state | QA procedure and required evidence |
|---|---|---|---|---|---|
| AC-01 | Driver has opened a saved trip with 3 stops | 1. Open Habits 2. Tap ⓘ beside Driving events 3. Tap outside | Initially 3 stops and no method paragraph. Help opens beside the counts and explains the stop rule. Dismissal preserves 3 stops and scroll position. | Habits → Counts → Help → Counts | Replay with the same fixture. Capture before, open and dismissed states. Compare both themes and verify the accessible button name. |
