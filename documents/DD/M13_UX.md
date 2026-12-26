# M13 • Interactive Garage UX

Owner request and M12 baseline, Git blobs for project brief `7698c2c0`, Garage DD `a43ed232`, implementation `fa37eecd` and Explore view `4f1370c3`. UX approves this interaction design for the local iPhone prototype. Runtime review pending.

## Portrait wireframe

The first line represents native navigation. Remaining rows are app content. The front-left alert illustrates a simulated fixture.

```
             Garage                 🔧   ⚙
  2020 LEXUS NX 300      Adapter connected
  [      View      |    Interactive     ]

         Full-width rotatable NX 300
         Soft yellow rim on one tire

  Open hood           Systems ⌄          ↺
  Demo · Front left pressure low
  Saved Quick Scan · time  →  report
  [              Quick Scan              ]
```

- Start in **View**. Allow orbit, pinch, hood and reset. Passive pins and inspection highlights remain visible. Tapping the car opens nothing. Hint that Interactive enables inspection.
- **Interactive** retains the camera and gestures. Tap the visible tire, engine, electrical or emissions region to open its sheet. Select the nearest visible surface. Dragging, pinching or tapping empty space never opens a sheet. Each wheel retains its vehicle-relative identity after rotation.
- Use a steady light-yellow contour around the affected surface. Preserve paint and wheel detail. Remove floating warning triangles. Add a short text cue and an inspection label in Systems so color and viewing angle are never required. Keep urgent saved advice explicit. Neutral pins convey location only.
- Systems offers equivalent access to the four systems and all four tires, including when the scene fails. Hide exterior targets in hood focus. Dismissing details preserves camera and mode.

## Detail and acceptance

Lead with wheel position, low status, large pressure and unit. Label simulated data on Garage and in the sheet. Show sample time only when known. Keep example pressures separate from scan history. Outside the demo, unverified TPMS shows unavailable. Tire size, reference pressure, temperature and tread require independent sources. Never infer them from the mesh. Other regions retain the latest vehicle-matched saved findings, time, limitations and next action even when disconnected. Unknown observations stay unavailable.

Check both modes, all four wheel positions from both sides, hidden surfaces, switching modes while zoomed, and demo exit. Verify Systems labels with VoiceOver, 44 pt controls, wrapping at large text sizes and static highlights under Reduce Motion. Main risks are mirrored wheel names, occlusion and region overlap on the hood. Confirm mesh orientation and priority before acceptance.
