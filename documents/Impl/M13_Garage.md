# Interactive Garage

[Product requirements](../DD/M13.md) and [UX design](../DD/M13_UX.md)

In Debug enable `-useMockAdapter` and pass `-mockScanScenario lowTirePressure`. This presents a simulated tire snapshot as soon as the supported NX 300 Garage opens. The fixture uses a fictional 28 psi cutoff for the display only. The scripted OBD responses follow the healthy scenario. A saved OBD report can coexist with the separate tire demo. Relaunch with another scenario to remove the simulated pressures.

Wheel nodes carry their own names and use driver-relative left and right. The model groups the engine bay and exhaust with nearby geometry, so region taps and highlights indicate approximate inspection areas. Switching modes preserves the current camera. The Systems menu provides equivalent navigation.

[NHTSA TireWise](https://www.nhtsa.gov/vehicle-safety/tires) describes pressure, original tire size, tread inspection and tire age. Use the vehicle label for recommended cold pressure and original size. Tread depth requires inspection. Manufacturing date comes from the tire identification number. No real TPMS, temperature, age or tread data is available through this profile.

## Simulator checks

Run NX300Vehicle3DJourneyTests on CarPal-UI-QA. Verify passive taps in View, active wheel and engine taps in Interactive, independent wheel selection, removal on relaunch, unavailable readings, scan replacement, zoom, rotation, hood and tools.
