# Milestone 11 — NX 300 detailed exterior prototype

## Candidate files

- Editable Blender scene: `NX300_Detailed_Exterior.blend`
- Reproducible generator: `build_detailed_exterior.py` (Blender 3.4.1)
- Binary GLB: `nx300-detailed-exterior.glb`
- App candidate resource: `CarPal/Resources/VehicleModels/nx300-detailed-exterior.glb`
- Prior blockout remains in `NX300_Blockout.blend` and `nx300-blockout.glb` as a historical iteration.
- Simulator captures: `screenshots/detailed-exterior/`

## Scope and use boundary

This is a locally authored exterior prototype informed by two user-approved
2020 NX 300 photos and published overall dimensions. The authoring pass refines
the shell with dense smooth longitudinal stations and one subdivision level,
then adds smooth-shaded side glazing tessellated against the evaluated shell,
projected headlamps/DRLs and rear lamps, grille slats, mirrors, handles,
window borders, panel/character lines, arch cladding, roof rails fitted densely
to the curved roof, a fitted rear spoiler, exhaust tips, and multi-spoke wheels.
It contains no Lexus logo,
badge, wordmark, reference image, watermark, or photo texture. It is not OEM
geometry, engineering CAD, a verified Signature trim replica, fitment data, or
diagnostic evidence. Wheel and tire styling is illustrative.

The app loads this candidate only in a debug/test launch using
`-useNX300DetailedExterior`. The generic compact CC0 model remains the default
and fallback. No diagnostic behavior or eligibility was changed.

## Reference attribution and licensing

Both permitted modeling references are photographs by **Mr.choppers**, his own
work captured on 2021-10-16 and retrieved on 2026-12-08. Wikimedia Commons
offers them under CC BY-SA 3.0 (and GFDL). Local copies are kept outside the
repository and app bundle:

1. [2020 Lexus NX300 Luxury in Eminent White Pearl, front right](https://commons.wikimedia.org/wiki/File:2020_Lexus_NX300_Luxury_in_Eminent_White_Pearl,_front_right.jpg) — SHA-256 `c03799e4d8d6274a6ae4ddb835b17946e80a07c3a959e043bd1135b9adac4bb1`.
2. [2020 Lexus NX300 Luxury in Eminent White Pearl, rear right](https://commons.wikimedia.org/wiki/File:2020_Lexus_NX300_Luxury_in_Eminent_White_Pearl,_rear_right.jpg) — SHA-256 `58464442e2483e301cf377d1432d218d74439cd72246659f57fffab03155c1cc`.

**Attribution:** “2020 Lexus NX300 Luxury in Eminent White Pearl, front right”
and “2020 Lexus NX300 Luxury in Eminent White Pearl, rear right” by
Mr.choppers, Wikimedia Commons, [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/).
Changes made: the photographs were used as visual modeling references for a
newly authored 3D exterior prototype; the images themselves are not included.
If the Blender scene or GLB is distributed, those adapted model files must be
provided under CC BY-SA 3.0 or a compatible ShareAlike license with this
attribution and a notice of changes. The app bundle carries the notice at
`CarPal/Resources/VehicleModels/NX300_MODEL_LICENSE.md`.

The photo license does not grant rights to the Lexus vehicle design,
trademarks, or trade dress. Keep this candidate local/private pending separate
rights review; this README does not authorize public or commercial release.

## Dimensions and asset budget

The 2020 NX 300 owner's manual gives the scale envelope as **4.640 m length ×
1.845 m width × 1.645 m height**, with **2.660 m wheelbase** ([manual,
Specifications](https://cdn.dealereprocess.org/cdn/servicemanuals/lexus/2020-nx300.pdf#page=407)).
Blender authoring axes are X length (nose toward −X), Y width, and Z height;
the glTF exporter writes Y-up coordinates.

| Measure | Exported candidate | Target | Deviation |
|---|---:|---:|---:|
| Length | 4.6820 m | 4.640 m | +0.91% |
| Width | 1.8777 m | 1.845 m | +1.77% |
| Height | 1.6731 m | 1.645 m | +1.71% |
| Wheelbase | 2.6600 m | 2.660 m | 0.00% |

All envelope measures are within the approved ±2% tolerance. The export has
**29 named scene objects**, **25,152 triangles**, **6 core metallic-roughness
materials**, and **0 image textures**. GLB size is **738,480 bytes** (about
721 KiB), below the 4 MB and 60,000-triangle limits. The export has no external
data URIs or non-core glTF extensions. Side panes use opaque double-sided
material, tessellation fitted to the evaluated body, and a +0.018 m controlled
offset. SHA-256:
`e213c79cd1d9915f5682f00222f4488beba141a28e6334ddccf5abfa74bc1603`.

Blender 3.4.1's built-in glTF 2.0 exporter wrote a binary GLB from the selected
`NX300_VehicleRoot` collection, applying modifiers and exporting core PBR
materials only; cameras, lights, textures, animations, compression, and
non-core extensions are excluded.

## Simulator verification and review

The focused `CarPal-UI-QA` journey runs on **iPhone 17 Pro, iOS Simulator 26.5**
with the development candidate selected. The test-only `-m11CleanCapture` flag
hides the interactive markers and uses a lower, farther camera so the full
vehicle fits in the capture; ordinary app framing is unchanged. The restored
compact-lamp candidate passed **1/1** in
`/tmp/CarPalM11CleanRollbackFinal.xcresult`: candidate loaded offline, rotation
and reset worked, and the existing Engine destination remained usable. The
screenshots include front and rear three-quarter views, side, default, and reset.
Independent QA passed the final artifact integrity and technical rendering
checks: app/source hashes match, dimensions and asset budgets pass, photos are
not embedded, and the generic CC0 model remains the default.

**Product checkpoint: REVISE; not accepted.** The attempt to enlarge the lamp
surfaces produced detached-looking projections at the shell edges, so this
export restores the earlier compact fitted lamps. The lower capture camera
shows the whole vehicle, but the screenshots remain three-quarter views and the
lamp treatment still needs a better modeling approach. The generic fallback
remains the default; this stays a local prototype pending Product/QA and
separate rights review.
