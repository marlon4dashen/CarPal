# CarPal Project Instructions

## Codebase Hygiene

- Clean up obsolete code and assets as part of every change. Remove unreachable
  branches, unused types, functions, files, compatibility paths, and superseded
  image assets instead of leaving them for a later pass.
- Before deleting an asset, verify direct references, dynamically resolved asset
  names, tests, and paired resources. Runtime vehicle rendering requires both a
  full-detail base image and its matching paint mask; neither file replaces the
  other.
- Keep tests and documentation aligned with cleanup work. Do not preserve stale
  references to removed behavior or assets.
- Do not remove code or assets solely because a text search finds no literal
  reference; confirm runtime catalog and build-system usage first.

## CarPal design preference

Follow the [factory UX review process](AGENTS.md) for every UI and UX decision.

Keep the UI simple and visual. Prefer recognizable icons and images over explanatory text. Use restrained visual effects to draw attention to the exact component involved. Preserve accessible names, visible status cues and essential diagnostic context. View mode keeps the car free of markers and tap actions. One icon enables component interaction.

## Iteration delivery

- Complete each iteration with a focused Git commit and push it to the current tracking branch. This supersedes the earlier stage-only workflow. Follow any explicit instructions for the current task.
- Review the diff, stage only relevant files, and run appropriate tests before committing. For UI changes, exercise the affected flow in the simulator and inspect the screenshots.
- Review README.md each iteration. Update descriptions, setup steps and limitations when behavior changes. Refresh representative screenshots in docs/screenshots when visible flows change. Use simulated data and exclude private routes, VINs, credentials and personal files.
- Verify the remote branch contains the commit. Report the commit ID, tests, evidence and any unresolved issues. If the push fails, preserve local commits and explain the blocker. Never force-push to bypass divergence.
- After each tested and pushed iOS milestone, automatically build and install CarPal in place on the owner’s paired iPhone 17 Pro (你说是就是) using Xcode. Verify installation and report the result. If unavailable, report deployment pending. Never uninstall, erase data, or substitute another device.

## Results first

Show the result and any action the driver needs to take. Keep warnings, missing data, meaningful uncertainty, privacy and consent visible. Move sampling counts, inspection steps, calculation rules and optional instructions into a CarPalInfo tooltip next to the feature. Give the icon a specific accessible name and a 44-point target. Review both the default view and the open tooltip.

## Factory milestone design cycle

Start every proposed or resumed milestone with the [design cycle](documents/Impl/DesignCycle.md). Show the interactive prototype and PM workflow table before building. For prototype milestones, prioritize the functional model and a focused standard-simulator smoke check. Defer exhaustive edge-case and small-screen verification, recording what remains untested for production validation.
