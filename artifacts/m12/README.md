# M12 Garage • local simulator evidence

Open [the screenshot gallery](index.html) in a browser. All screenshots use scripted OBD data on an iPhone 17 Pro simulator running iOS 26.5. The camera view shows the local NX 300 prototype. The model and markers indicate systems and approximate locations. They cannot identify a failed component.

- [Unit tests](unit.json) covered 102 tests including exact DTC mapping, grouped findings, unsupported codes and unassessed results.
- [Quick Assessment UI regression](quick-assessment.json) covered registration when needed, history, clean and service results, incomplete data, motion blocking and cancellation.
- [Vehicle journeys](garage-ui.json) cover direct 3D home, rotation, zoom, reset, hood, unavailable tire pressure, guided tooling and a saved warning tap followed by a replacement healthy scan.

The service fixture produces a confirmed P0171 and pending P0300. Both should appear under Engine. Advanced Tools requires an adapter session for live reads. No actual tire pressure or fuel economy diagnosis was tested or added. Physical OBD, VoiceOver, all text sizes, every device size and a missing-asset build remain unverified.
