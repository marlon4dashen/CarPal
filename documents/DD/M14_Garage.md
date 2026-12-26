# Garage interaction and tire scan preview

This revision supersedes the M13 mode picker, passive pins and yellow markers. View opens with an unobstructed model. Only rotation, zoom and the hand icon are active in the viewer. The hand toggles Interactive mode in place. Turning it off hides component controls, closes the hood and removes markers and highlights. The surrounding Garage keeps scan, report, history and profile navigation.

In Interactive mode, white outlines follow the wheel and hood geometry. Rear outlet contours indicate the emissions system approximately. The electrical region has no verified fault mapping. The Systems menu remains an alternative to tapping geometry.

Use Debug with `-useMockAdapter -mockScanScenario lowTirePressure`. A completed Quick Scan displays all four simulated readings and identifies the low position separately from the OBD assessment. The preview is restricted to scan IDs created during the current demo session. Only the OBD result persists. Other scans report TPMS unavailable. A physical dashboard warning, wheel-specific sensor data and TPMS malfunction status each require verification before real readings are enabled.
