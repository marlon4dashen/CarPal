# CarPal agent models

Use `gpt-6.2-sol` for Builder and independent QA subagents. Use
`gpt-6.3-astra` for Product Manager, Architect and UX Designer subagents.

# CarPal design review

For every UI or UX decision, involve the CarPal factory UX Designer defined in
[the project role](documents/Impl/roles/UX_Designer.md). Request a design review
before implementation and review simulator evidence with that agent before
shipping. Apply its recommendations and record any conflicts with user intent,
accessibility, diagnostic accuracy or platform constraints. Follow the project
design and delivery conventions in [CLAUDE.md](CLAUDE.md).

Before closing a UI task, list every touched page and affected presentation
(including menus, sheets and alternate states). Have the UX agent review
full-screen simulator evidence for each and record per-page findings. Check
layout balance across the entire viewport, including unused space below the
last control. Address findings and repeat review on changed screens. Identify
any unverified pages explicitly and keep their review open.

## App messages

Use `$convert-to-user-friendly-messages` when writing or changing user-facing
copy. Have the UX Designer check the wording against the original evidence
and the available space. If the skill is unavailable, follow the plain-language
guidance in the project UX role. Keep developer diagnostics unchanged.

## Results first

Show the result and any action the driver needs to take. Keep warnings, missing data, meaningful uncertainty, privacy and consent visible. Move sampling counts, inspection steps, calculation rules and optional instructions into a CarPalInfo tooltip next to the feature. Give the icon a specific accessible name and a 44-point target. Review both the default view and the open tooltip.

## Factory milestone design cycle

Start every proposed or resumed milestone with the [design cycle](documents/Impl/DesignCycle.md). Show the verified interactive prototype and PM workflow table before building. Require independent QA and UX evidence against the same revision for each row before delivery.
