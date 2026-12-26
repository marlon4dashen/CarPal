# CarPal agent models

Use `gpt-6-sol` with light reasoning effort for Builder subagents. Use
`gpt-5.6` with the lowest available reasoning effort for independent QA
subagents. Use `gpt-6.3-astra` with light reasoning effort for Product
Manager and Architect subagents. Use `gpt-6.3-astra` with light reasoning
effort for UX Designer subagents.

# CarPal design review

For every UI or UX decision, involve the CarPal factory UX Designer defined in
[the project role](documents/Impl/roles/UX_Designer.md). Request a design review
before implementation and review simulator evidence with that agent before
shipping. Apply its recommendations and record any conflicts with user intent,
accessibility, diagnostic accuracy or platform constraints. Follow the project
design and delivery conventions in [CLAUDE.md](CLAUDE.md).

For prototype milestones, review the primary functional flow on a standard
simulator and record any known issues. Small-screen, exhaustive alternate-state,
edge-case and full-screen evidence reviews may be deferred. Identify deferred
checks explicitly for later production validation.

## App messages

Use `$convert-to-user-friendly-messages` when writing or changing user-facing
copy. Have the UX Designer check the wording against the original evidence
and the available space. If the skill is unavailable, follow the plain-language
guidance in the project UX role. Keep developer diagnostics unchanged.

## Results first

Show the result and any action the driver needs to take. Keep warnings, missing data, meaningful uncertainty, privacy and consent visible. Move sampling counts, inspection steps, calculation rules and optional instructions into a CarPalInfo tooltip next to the feature. Give the icon a specific accessible name and a 44-point target. Review both the default view and the open tooltip.

## Factory milestone design cycle

Start every proposed or resumed milestone with the [design cycle](documents/Impl/DesignCycle.md). Show the interactive prototype and PM workflow table before building. For prototype milestones, prioritize a working functional model and a focused standard-simulator smoke check. Independent QA and UX may review the primary flow; defer exhaustive row-by-row verification until production validation.
