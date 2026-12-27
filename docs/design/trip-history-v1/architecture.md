# Trip history feasibility

Architect review · design only

- **Filters.** Keep the existing finished-trip, vehicle and simulation scope. Decode each [TripRecord](../../../CarPal/Trips/TripMonitor.swift) once per payload revision. Compare unrounded Trip.duration in seconds and [estimatedDistance](../../../CarPal/Trips/PhoneTrip.swift) in km. Match Trip.detail availability by requiring a non-nil average and finite, nonnegative distance. Missing distance remains visible without a distance constraint and never matches a numeric distance filter. Preserve estimated-end and incomplete indicators. Trip.detail is formatted for display and prefixes the role only for phone-backed trips.
- **Area map.** Fit the saved route with padding and a minimum 350 m span. Reuse Habits segmentation and driver event locations. Show a ring and checkered flag for first and last fixes, or one neutral marker for a single fix. Disable gestures and hit testing. Omit the preview when coordinates are missing. No live location or reverse geocoding.
- **Editing.** Place the travel picker beside the navigation button as a separate control. Use the same eligibility as [trip detail](../../../CarPal/Trips/TripViews.swift), phone evidence or OBD. Read role from the payload, defaulting to unknown. TripRecord.tag re-fetches the finished record, checks vehicle and simulation identity, updates the role and detail, then saves or rolls back. Refresh the list and report from the saved payload on success. On failure keep the previous role and offer retry. Filters change only the displayed list.

## Simulator checks

Use simulated records just below, at and above each cutoff, plus unavailable distance. Combine filters and clear them. Check counts, order and unchanged records. Compare a route with a trip that has no saved GPS points. Edit a role without opening the report, verify in detail and after relaunch, then confirm the report has no picker and return. Confirm cancellation and failed saves leave the prior role intact. Preserve warnings, event counts and trip evidence throughout.
