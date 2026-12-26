# M2.6 garage status and weekly fuel · DD1 draft

Owner objective: bring fuel remaining, odometer and local weather to Garage with concise, illustrative presentation. Also show accumulated fuel used and estimated cost in Driving insights, including provisional 019D readings with visible limitations. Preserve older trip behavior and explain unavailable historical readings.

Scope: read-only Garage status, freshness, source and unavailable states; weather location consent and fallback; weekly totals and partial/unpriced coverage; integration with the current vehicle selection, trip storage and price settings. Keep vehicle artwork, monitoring readiness and existing navigation. No production changes during this design phase.

Baseline: 742ba32. PM, UX and architecture reviews are independent. Draft only until interactive and workflow review.

## Design review

[Launch prototype](index.html) · [PM acceptance table](workflows.md) · [UX review and evidence](UX.md) · [Architecture](architecture.md)

DD1 / AC1 reviewed on prototype SHA-256 `dec433f56b4567424475bdeee12fd8a565b07cc348e838e6a8ea22b23f7a6da7`. PM passed 23 prototype workflow rows. UX recorded 41 uncropped prototype captures. Architecture review found the proposal feasible conditional on signed WeatherKit provisioning and device checks. Owner approved DD1 and AC1, with the explicit requirement to retain the existing Drive monitoring widget, including its connection status and actions. Implementation authorized. Native QA and UX acceptance remain pending.
