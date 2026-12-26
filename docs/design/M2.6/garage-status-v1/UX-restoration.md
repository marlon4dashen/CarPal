# Garage restoration on the Lexus scan build

## Design baseline

[DD1](README.md) and [AC1](workflows.md) remain applicable for the same restoration scope. Verified [prototype](index.html) SHA-256 `dec433f56b4567424475bdeee12fd8a565b07cc348e838e6a8ea22b23f7a6da7` matches the owner-approved PM walkthrough. Retain [native changes](UX-native.md) including the complete Drive monitoring widget, separate reading times, manual mileage without an invented date, Open-Meteo for private builds, separate consent for simulated conditions, and complete vehicle and price editors.

The earlier screenshots belong to a different build. They establish the expected visual treatment only. In particular, the earlier G01 showed weather setup. L04 demonstrated conditions separately. The Lexus rotates on drag, so review scrolling from the margin as well as dragging on the model. Inspection markers require opt-in.

See the [tank reading addendum](DD1-tank-addendum.md) for the later accuracy clarification.

## Native review scope

- G01–G06 cover Garage, recent and older readings, zero and full tank, either or both readings missing, vehicle editor and manual fallback, readings help, vehicle inspection, Actions, Advanced Tools, Settings, monitoring and Trip History.
- L01–L06 cover weather off, consent and cancellation, system permission, loading, unavailable and retry, current conditions, management, turning off weather, Settings recovery, attribution and return.
- W01–W10 cover Driving insights, estimate help, partial, unpriced, empty, unavailable, provisional and mixed results, older trip report and Efficiency, manual and regional price editors, cancellation and save.
- A01 covers text scaling, scrolling, help, accessible targets, spoken values and focus return. Capability scan also has a new failure message when a completed scan cannot save Garage readings.
