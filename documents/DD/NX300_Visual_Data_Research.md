# Product research: visual vehicle information for 2020 Lexus NX 300

Status: PM research input; not a product approval or implementation plan.
Scope is one 2020 Lexus NX 300, 8AR-FTS gasoline profile, with the Veepeak
OBDCheck BLE. CarPal's current standard OBD catalog and profile are the
starting point. **No live read from the user's physical car/adapter is
verified by this research.** A catalog entry or published manual does not
prove that a PID is supported by the exact ECU, adapter, market, or vehicle.

## Product recommendation

Use the 3D vehicle as a navigation aid to a small set of explainable system
details, not as a claim that CarPal monitors the whole car. Begin with the
existing Quick Assessment, engine, emissions, and electrical observation.
Keep each value paired with its source, observation time, and support state.
Offer a compact list/grid alternative for accessibility. Keep tires, brakes,
transmission, and driver-assistance regions visually present only if they open
an explicit “Not available in this CarPal profile” explanation; do not color
them as good/bad or imply inspection.

The 2020 NX 300 owner's manual says TPWS uses wheel pressure transmitters,
warns below a threshold, and can show individual pressure readings on the
vehicle multi-information display. This means tire pressure is a plausible
future product area, but does not mean standard OBD-II or CarPal's Veepeak
session can read it. Access would need validated Lexus manufacturer-specific
diagnostics or another documented TPMS integration, plus testing on the pilot
vehicle. [2020 NX 300 owner's manual, TPWS display and limitations](https://cdn.dealereprocess.org/cdn/servicemanuals/lexus/2020-nx300.pdf#page=344).

## Candidate map

| Visual region | Driver question | Candidate information and source | Support confidence for this setup | Recommendation and guardrail |
| --- | --- | --- | --- | --- |
| Center / overall vehicle | “What did my last scan find?” | Saved Quick Assessment status, evidence summaries, confidence and recommendation; existing local CarPal assessment | Implemented locally; exact physical session still needs validation | **Show first.** Label as a saved OBD-limited assessment and show age. No percentage or “safe to drive” statement. |
| Engine | “What engine information was observed?” | DTC/readiness/freeze-frame/Mode 06 from existing tools; live PID catalog has engine load `04`, coolant `05`, fuel trims `06/07`, RPM `0C`, throttle `11` | Code/readiness tools exist; PID values are conditional on ECU support. No per-PID NX 300 physical verification documented | **Show evidence first.** Add selected live observations only after supported-PID discovery and real-device checks. Keep RPM/speed context-specific; a number alone is not a fault. |
| Exhaust / emissions | “Are emissions monitors ready?” | OBD readiness (Mode 01 PID 01) and catalyst/other supported Mode 06 test results; existing CarPal diagnostic tools | Standard OBD path implemented, but exact ECU/test availability varies and remains hardware-pending | **Show now as scan evidence.** Use “Ready / Not ready / Not reported” with scan time. Never promise an emissions-test pass. |
| Electrical / under hood | “What voltage did the control module report?” | Control-module voltage, Mode 01 PID `42`, in current CarPal live-data catalog | Decoder/catalog exists; NX 300 and Veepeak physical response not yet evidenced | **Prototype with unavailable state.** Label exactly “Control-module voltage”, not “battery health”. Timestamp and source required. |
| Fuel / engine operation | “What fuel correction or load did the ECU report?” | Short/long-term fuel trim, calculated load, throttle and coolant from current catalog | Conditional standardized PIDs; exact physical support and meaningful baseline need validation | **Future detail after testing.** Present as observations with units/time and context, not independent red/green health judgments. |
| Wheels / tires | “What is each tire pressure?” | NX owner's manual documents Lexus TPWS sensors and pressure display in the multi-information display | OEM vehicle feature confirmed by manual; CarPal standard OBD catalog and current decoded service do not expose per-wheel TPMS | **Future integration.** Investigate licensed/validated manufacturer-specific ECU access or independent TPMS. Until then say unavailable; do not insert door-sticker target pressure as measured pressure. |
| Brakes / ABS | “Are my brakes/ABS okay?” | Standard powertrain OBD does not establish pad wear, rotor condition, or full ABS health. ABS DTCs would require an appropriate module/profile reader | No CarPal brake-wear signal or validated NX 300 ABS reader in current scope | **Do not show a health state.** Future code-only module support must be named as fault-code coverage, not brake inspection. |
| Transmission / AWD | “Is the transmission or AWD healthy?” | No current CarPal transmission/AWD module reader or validated health rule; engine speed/load do not establish transmission condition | Not established | **Omit health visualization.** Consider only after OEM module access and profile validation. |
| Battery | “How healthy is my battery?” | Standard PID `42` reports control-module voltage. It is not battery state of health, capacity, or a verified 12-V battery test. Hybrid traction battery PIDs would be manufacturer-specific and NX 300 is not NX 300h | No battery health capability established | **Do not show battery-health gauge.** A specifically sourced voltage observation may appear under electrical, with cautious label. Do not conflate NX 300 and NX 300h. |
| Cabin / ADAS / body | “Are airbags, cameras, lane assist, or body systems healthy?” | No supported CarPal module/data source in current profile | Not established | **Omit.** Avoid implying whole-vehicle coverage from a decorative 3D model. |

## Proposed staged visual interaction

1. **Pilot home:** NX 300 illustration, latest saved Quick Assessment category,
   time, and next action. A scan ring may display defined evidence categories
   only; current product has no 85% score.
2. **Verified system details:** engine/emissions evidence from existing tools;
   then selected live readings for this profile after physical support testing.
   Each value shows unit, source, and freshness. Unreported values remain
   “Not available” rather than zero or green.
3. **One optional research track:** determine whether TPWS readings can be
   accessed under an authorized Lexus/Toyota diagnostic source using the
   Veepeak; if not, decide whether a separate TPMS accessory is worthwhile.
   Do not mix NX 300h hybrid battery signals into the NX 300 gasoline profile.
4. **Expand later:** add brake, transmission, AWD, battery-test, or additional
   vehicle regions only when a source, safety interpretation, and test plan
   exist for each.

## Evidence and references

- Repository profile: `lexus-nx300-2020-na`, 2020 NX 300 / NX300, 8AR-FTS,
  gasoline, CA/US; profile explicitly limits assessment to standard
  OBD-accessible systems and says pilot OEM thresholds are not fully validated:
  [`diagnostic_profiles.json`](../../CarPal/Resources/diagnostic_profiles.json).
- Current CarPal live PIDs: load, coolant, short/long-term trims, RPM, speed,
  throttle, control-module voltage:
  [`live_data_catalog.json`](../../CarPal/Resources/live_data_catalog.json).
- Existing UI tools and Quick Assessment are in the app, but this is not proof
  of physical NX 300 responses. Hardware validation remains open.
- Toyota/Lexus service information is the appropriate source for future
  manufacturer-specific reads and repair data. Its official service portal
  provides model/year-specific repair manuals and owner resources:
  [Toyota/Lexus Technical Information System](https://techinfo.toyota.com/).
- Lexus hosts owner's manuals and warning-light explanations:
  [Lexus Manuals & Resources](https://www.lexus.com/manuals).

The exact pilot trim/market, physical Veepeak responses, firmware behavior,
and any manufacturer-specific PIDs remain unverified. This research proposes
content candidates; the Architect must verify protocols and the UX Designer
must map each approved value to an honest visual state before implementation.
