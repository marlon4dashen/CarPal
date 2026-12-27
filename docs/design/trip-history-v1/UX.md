# Trip History · UX review v1

[Open offline](index.html) · [PM workflows](workflows.md) · [Architecture](architecture.md)

Reviewed the Project Brief, M2 DD, TripViews, TripMonitor, TripFrame and PhoneTrip at 739b7c2. Applied the plain-language copy skill. The browser mock uses the existing CarPal palette and simulated saved records. It approximates system menus and navigation. The report and Driving insights are return-path previews. Keep existing monitoring status, interruption recovery and Driving insights independent of filters.

## Interaction

Open a report from the body of its card. Keep travel mode in its own 44-point control. Changing it updates the saved role immediately. Preserve the old choice on failure. Keep warnings, estimated distance, missing coverage, event counts, source and the newest trip’s brief visible. Latest always identifies the newest actual trip.

Use the full card width for a shallow read-only map. Fit the recorded route with room for native attribution and both badges. Match Habits with a blue line interrupted at recording gaps. Reserve interactive event dots for Habits. Mark the first recorded location with a hollow circle on white and the last with a checkered flag on black. Contrast and shape differentiate these points without colour. Neither endpoint guarantees the actual start or destination. The owner requested changes to History only. Retain the existing interactive green and red markers in Habits. The prototype report is a navigation example and reuses the History artwork. The [native report](evidence/native/Report.png) shows the intended distinction.

The offline North York and Barrie maps are illustrative SVG artwork. In the app use saved coordinates and MapKit labels only. Omit the map when the route is unavailable. No geocoder, live location or independent gestures. Tapping the map opens the report. The updated path and symbols supersede the area-only preview.

Select Filters, choose Driver, set duration to 10–35 min and distance to 3–24 km. Show 1 trip. Change its role to Passenger, then clear filters. Reset restores all fixtures. On narrow screens scroll below the device for preview controls.

## Browser walkthrough

Chrome, 390 × 844. Frozen HTML SHA-256 `d6ec13b5cb126702a7ab06b331c0a218ecbde1a28f20871233bd42aa02373545`.

| Coverage | Result |
|---|---|
| H1–H3, H11 | [History](evidence/history.png), [report](evidence/report.png), [light theme](evidence/light.png). Verified role change, report, return and map tap navigation. Verified exactly two maps and three cards without maps. Both themes show distinct endpoint symbols, a continuous first trip and a gap on the second. |
| H4–H6 | [Builder](evidence/builder.png), [result](evidence/filtered.png), [invalid range](evidence/invalid.png). Combined bounds include the upper limit. Cancel preserved prior results. |
| H7–H10 | [No matches after retagging](evidence/no-match.png), [failed save](evidence/failure.png), [empty history](evidence/empty.png). Verified clearing, reset, retry and exclusion of missing distance with a zero lower bound. |

The [native review](native.md) confirms the revised symbols on the standard simulator. Repeat the exact PM sequence on the simulator. Defer compact devices, large type, VoiceOver, locale-specific input, interrupted monitoring and exhaustive edge cases to production validation.
