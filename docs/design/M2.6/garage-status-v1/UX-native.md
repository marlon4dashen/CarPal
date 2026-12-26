# Native design review for Garage and weekly fuel

[DD1](README.md) · [AC1](workflows.md) · [Original prototype review](UX.md) · [Native evidence](native-evidence/)

## Approved changes to the prototype

- Keep the full Drive monitoring widget, connection status, checkpoints and setup actions at the owner’s request. Scrolling is acceptable on short screens if every action is reachable. Keep the vehicle interaction opt-in.
- UX approves Open-Meteo for the owner’s private build. The current profile lacks WeatherKit provisioning. For L01–06 replace the prototype Apple mark, consent wording and legal destination together. Identify Open-Meteo and approximate location sharing before continuing. Show the phone as the location source, the model time and a linked provider name beside real conditions. The management sheet should explain estimation and allow disabling weather independently of trips. Demo data needs its own consent, a visible sample label and no real location or provider request. A demo capture cannot verify real permission, attribution or recovery.
- Preserve individual observation times for tank and odometer. Keep manually entered mileage undated. The native vehicle editor and complete regional price editor take precedence over abbreviated mock sheets.
- Reviewed labels, help, permission and warning copy against data sources using the plain-language message skill. Requested scrollable weather consent and recovery with reachable controls, distinct guidance for restrictions and disabled services, accurate save-failure feedback after a completed scan, and consistent text for missing prices.

## Native comparison

Review open pending uncropped simulator evidence. The browser walkthrough and source inspection alone do not verify native layout, spoken announcements or behavior.
