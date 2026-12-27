# Trip History · UX review v1

[Open offline](index.html) · [PM workflows](workflows.md) · [Architecture](architecture.md)

Reviewed the Project Brief, M2 DD, TripViews, TripMonitor, TripFrame and PhoneTrip at 739b7c2. Applied the plain-language copy skill. The browser mock uses the existing CarPal palette and simulated saved records. It approximates system menus and navigation. The report and Driving insights are return-path previews. Keep existing monitoring status, interruption recovery and Driving insights independent of filters.

## Interaction

Open a report from the body of its card. Keep travel mode in its own 44-point control. Changing it updates the saved role immediately. Preserve the old choice on failure. Keep warnings, estimated distance, missing coverage, event counts, source and the newest trip’s brief visible. Latest always identifies the newest actual trip.

Show a small read-only regional map beside the metrics when a trip has a usable saved route. The offline SVG maps of North York and Barrie are illustrative artwork. In the app, fit a broad MapKit region to saved coordinates. Keep native attribution visible and use native labels only. A locality name may not appear at every zoom. No geocoder, live location, independent gestures, pins or route overlay. Tapping the thumbnail opens the report. Omit the preview for absent or invalid routes. This rule applies equally to phone and vehicle trips.

Select Filters, choose Driver, set duration to 10–35 min and distance to 3–24 km. Show 1 trip. Change its role to Passenger, then clear filters. Reset restores all fixtures. On narrow screens scroll below the device for preview controls.

## Browser walkthrough

Chrome, 390 × 844. Frozen HTML SHA-256 `bb23cc0610865bb1cd3758b824328d1daa4f65885930f83232f63da77c37254c`.

| Coverage | Result |
|---|---|
| H1–H3, H11 | [History](evidence/history.png), [report](evidence/report.png), [light theme](evidence/light.png). Verified role change, report, return and map tap navigation. Verified exactly two maps and three cards without maps. |
| H4–H6 | [Builder](evidence/builder.png), [result](evidence/filtered.png), [invalid range](evidence/invalid.png). Combined bounds include the upper limit. Cancel preserved prior results. |
| H7–H10 | [No matches after retagging](evidence/no-match.png), [failed save](evidence/failure.png), [empty history](evidence/empty.png). Verified clearing, reset, retry and exclusion of missing distance with a zero lower bound. |

Native checks remain pending. Repeat the exact PM sequence on the simulator. Defer compact devices, large type, VoiceOver, locale-specific input, interrupted monitoring and exhaustive edge cases to production validation.
