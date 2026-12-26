# M12 Garage • iPhone UX v1

Design proposal for DD v1 `a43ed232`, project brief `6c305221`, VehiclePresentation `08e591b2` and existing Explore `473e8a24` (Git blobs). Visual reference [Astra studio render](../../artifacts/milestone11-nx300-modeling/astra/front.png). See the [reconciled implementation](../Impl/M12_Garage.md).

## Portrait wireframe

Fictional example showing one mapped engine finding. The first two lines represent iOS chrome. Everything below is app content.

```
  9:41                              ▂▄▆  ◉
  My garage                       🔧   ⚙

  2020 LEXUS
  NX 300  ⌄                  ● Vehicle ready

           ⚠
           │     _________
          _▼___ /       __\
        /_____ /_____ /   |  ·
        |_____|  ◉ _____◉_/
             ░░░░░░░░░░░░

   Open hood        Systems ⌄       ↺

  ──────────────────────────────────────
  SAVED QUICK SCAN  ·  9 min ago      ↗
  Service soon
  Tap the warning to review the finding.

  [              Quick Scan             ]
                Scan history
```

Give the car the widest uninterrupted band, roughly 85–92% of screen width at rest. Blend graphite into a cool diffuse pool behind the body with a soft contact shadow below. Avoid a card border, artificial reflections, automatic spin and persistent expanded lists. White title, pale secondary copy, clear cyan primary action with dark text. Tap identity to edit. Keep history and saved report reachable even when disconnected.

## Interaction and evidence

- Drag and pinch the scene, scroll outside it. Reset restores framing. Open hood hides pins while focused. Closing restores them. Systems always offers the four regions and their warning labels in a compact menu.
- Use small neutral points for exploration. Replace an affected point with a raised, camera-facing extruded warning triangle and legible exclamation. Anchor to model space. Group multiple findings by region, use highest applicable severity and keep every finding in the sheet. Amber for attention, red for urgent. Color alone never conveys urgency.
- Only use approved mappings from the latest saved vehicle-matched ScanResult findings. AssessmentPreview alone cannot localize faults. Unknown locations stay in the report. Never infer pressure, fuel economy, battery health or a failed component from a generic code. Neutral points imply no verdict.
- Tap warning or its equivalent Systems item to open a dismissible sheet. Show region, finding title, saved scan date, evidence, why it matters and saved next action. Preserve limitations and confidence. Keep technical details secondary. Opening a sheet never starts a read.
- Use the saved assessment status and scannedAt on home. Keep older results visibly dated. No scan, partial coverage, unavailable and interrupted states must never turn into an all-clear. Tapping Tires explicitly explains unavailable pressure. Unsupported profiles omit NX geometry. A model error leaves a labeled static fallback with equivalent navigation.
- Drive connection messaging and retry from adapter state. Keep existing preflight and disabled reasons. Wrench opens Advanced Tools with a connection step when needed. Give each tool a purpose before launch. Trouble Codes reads stored states, Freeze Frame explains conditions when recorded, Live Data graphs a signal, Emissions Readiness checks monitors, ECU Self-Tests shows interpreted test results.

## Acceptance

On a standard iPhone, see identity, full vehicle, saved status and primary action without scrolling at default type. Verify multiple angles and zoom, warning hit testing, sheet dismissal, refresh after a replacement scan and both tool connection states. VoiceOver order follows toolbar, identity, connection, scene, equivalent controls, saved result and scan actions. Use 44 pt minimum control targets, explicit icon labels, 4.5:1 body text contrast and no clipping at accessibility sizes. Allow vertical reflow. Honor Reduce Motion. Risk areas are obscured pins and ambiguous mappings. Keep equivalent controls and full report access. No open aesthetic decision blocks prototyping.
