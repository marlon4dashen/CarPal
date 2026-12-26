# Milestone 11 — NX 300 model blockout implementation plan

**Status:** Architecture approved for a detailed local prototype pass using user-approved Wikimedia Commons CC BY-SA 3.0 references. Preserve photo attribution and ShareAlike obligations; this is not public-release clearance for the Lexus design.  
**Architecture review date:** 2026-12-08  
**Design basis:** `documents/DD/Milestone11_NX300_Model_Blockout.md`, Git blob `9ec9b3018d292028514f37c6528a4a002794f8d9` (includes the owner-directed Astra iteration).  
**Related baseline:** Milestone 10 GLTFKit2 + SceneKit viewer and 2020 NX 300 vehicle profile.

**Current model decision (2026-12-14).** Explore Vehicle loads `nx300-astra.glb` by default in Debug and Release for the 2020 Lexus NX 300 gasoline profile. The owner retired the generic SUV. Only the Astra mesh ships in the local prototype. If loading fails, show the labeled static vehicle image and keep system cards available. This decision supersedes earlier model selection and static image fallback requirements below. Public distribution remains outside scope.

**Astra scope amendment.** For the local Astra model, the owner requested modeled grille, hatch and wheel badges. The NX 300 hatch lettering and these emblems are permitted in this study. The unbadged requirements below apply to the earlier candidate. Image textures, private photos and plate data remain excluded. Report mirror span separately from body width. The viewer groups the top-level GLB nodes at import. Record visual review separately from runtime and public release decisions.

## 1. Decision and boundary

Use the already installed **Blender 3.4.1** at `/Applications/Blender.app` to
author an editable `.blend` scene and a local GLB candidate. Autodesk Fusion
and Alias were not found on the development Mac. Alias 2026 is listed by
Autodesk for Windows 10/11, while Fusion's mesh export targets OBJ/STL/3MF/FBX,
so neither is the low-friction route for this iOS viewer. Blender's built-in
glTF 2.0 exporter directly supports binary GLB.

This milestone produces a more detailed dimensioned exterior prototype for
product review, not manufacturing or service CAD. Keep it in the **local,
private prototype** until packaging, CC BY-SA attribution/share-alike, and
separate vehicle-design/trademark rights have been reviewed. Do not identify it
as an official Lexus asset. Do not change diagnostic code or data
eligibility.

## 2. Reference and provenance workflow

1. Use the published 2020 NX 300 owner's-manual dimensions as the hard envelope:
   length **4.640 m**, width **1.845 m**, height **1.645 m**, wheelbase
   **2.660 m**. Set Blender scene units to meters. Place the front and rear
   axle centers 2.660 m apart; center the vehicle about the longitudinal
   origin, point the nose toward **−X**, use **+Y up**, and center width on Z.
   The expected bounds are approximately X `[-2.320, +2.320]`, Y `[0, 1.645]`,
   Z `[-0.9225, +0.9225]`. Validate the actual exported coordinate frame in
   the app; Blender's authoring viewport axes are not by themselves proof of
   GLB/runtime orientation.
2. Treat dimensions as envelope constraints only. The owner's manual lists
   tire-dependent tread widths; it does not establish the exact Signature
   wheel/tire option. Do not label wheel size, trim cues, panel contours, or
   paint formula as verified without a source.
3. Use the two user-approved Wikimedia Commons photographs for the detail pass:
   Mr.choppers, [2020 Lexus NX300 Luxury in Eminent White Pearl, front
   right](https://commons.wikimedia.org/wiki/File:2020_Lexus_NX300_Luxury_in_Eminent_White_Pearl,_front_right.jpg)
   and [rear
   right](https://commons.wikimedia.org/wiki/File:2020_Lexus_NX300_Luxury_in_Eminent_White_Pearl,_rear_right.jpg),
   own work captured 2021-10-16, CC BY-SA 3.0 (also offered under GFDL).
   Record author, source page, license URL, access date, and file hashes in the
   asset README. Keep reference-image copies outside the app bundle; do not
   embed them as textures, GLB images, or source-photo planes in the exported
   collection. Keep any local modeling copies separate from distributable
   artifacts. If the adapted Blender scene or GLB is distributed, attribute the
   photographer, identify changes, link the license, and distribute the model
   under CC BY-SA 3.0 or a compatible license. Do not distribute either photo
   with CarPal. This license covers the photography, not rights to the Lexus
   design or marks; do not reproduce logos/badges or imply OEM provenance.
   The user explicitly accepted this license route. Do not use Edmunds gallery
   images because the site's Visitor Agreement prohibits derivative use.
4. Use a neutral white body approximation for the requested Eminent White Pearl
   profile, clear/tinted glass, dark tires, and simple trim. It is a visual
   placeholder, not a validated paint formulation or exact Signature package.

## 3. Detailed exterior pass structure

Use a named root collection/object `NX300_VehicleRoot`, with editable objects
for `NX300_Body`, `NX300_Glass`, `NX300_Grille`, `NX300_Lights_Front`,
`NX300_Lights_Rear`, `NX300_Trim`, and four distinct wheel objects
`NX300_Wheel_FL`, `NX300_Wheel_FR`, `NX300_Wheel_RL`, `NX300_Wheel_RR`.
Additional named objects are allowed up to 40. Keep component origins/pivots
meaningful, transforms applied, normals outward, no source-photo planes in the
exported collection, and no source imagery embedded in the `.blend` delivery.
Separate named wheel meshes support later visual anchors; they do not claim
that CarPal can read TPMS.

Prioritize silhouette, continuous glazing, and characteristic surfacing. Add
clear geometry for the spindle grille opening (without emblem), headlamp/DRL
units, lower intake/fog-light recesses, hood creases, door/shoulder lines,
mirrors, handles, arch cladding, roof rails/spoiler, rear lamps, hatch, lower
bumper/exhaust tips, and multi-spoke wheels. Avoid logos, badges, text, and
marks implying an official Lexus/OEM asset. No interior, opening parts,
suspension, underbody, or mechanical animation. Use selective smooth shading.

## 4. Detailed-pass asset budget and safeguards

For this blockout, enforce these preliminary limits:

- At most **60,000 triangles** after export triangulation.
- At most **4 MB** for the binary GLB.
- At most **40 named scene objects** and 8 simple core materials.
- No image textures; use base color, metallic, and roughness
  only. Do not use custom shaders, Blender-only nodes, Draco compression,
  animations, or non-core glTF extensions.

These limits are intentionally conservative for an iOS prototype and
measurable from the exported GLB. If acceptable blockout quality cannot fit,
record the actual values and request an architecture/product budget review
before changing them. High-detail work needs a separate product checkpoint,
fresh budget, and on-device performance review; do not extrapolate this budget
to a final asset.

## 5. GLB export and app integration

1. Save the editable scene as `NX300_Detailed_Exterior.blend` under
   `artifacts/milestone11-nx300-modeling/`. Keep references outside the app and
   inventory them in a README.
2. In Blender select the `NX300_VehicleRoot` collection and use **File →
   Export → glTF 2.0**, format **glTF Binary (.glb)**. Export visible vehicle
   objects only; apply modifiers; include core metallic-roughness materials;
   export no image textures. Do not export cameras, lights, background, reference
   planes, or hidden construction geometry.
3. Record Blender version, export options, measured bounds/wheelbase, triangle
   count, object/material count, GLB file size, reference provenance, and
   limitations in `artifacts/milestone11-nx300-modeling/README.md`. Inspect the
   GLB independently for missing external image/data URIs and unsupported
   extensions. Retain a hash for the exported candidate.
4. Bundle only `nx300-astra.glb` and load it without a model selector.
   Make the viewer's node lookup asset-independent: anchors attach under a
   common vehicle root and use named candidate nodes when present; absence of
   optional part nodes must not prevent model loading. Do not add candidate
   meshes as mandatory dependencies for diagnostic/data behavior.
5. Preserve the current async/concurrency boundary: parse with
   `GLTFAsset(url:)` inside `Task.detached`; build `SCNScene(gltfAsset:)`, mutate
   nodes, attach to `SCNView`, and update camera/anchors on the main actor. Keep
   the GLB local/offline. Use only core glTF metallic-roughness material
   features that GLTFKit2 bridges successfully to SceneKit.
6. Test the candidate in an iOS 17+ simulator with the current GLTFKit2 loader.
   Verify the expected front-left three-quarter default view, consistent
   nose/front orientation (front toward −X in model coordinates), ground
   contact, wheelbase/overall scale, no clipping, no missing materials, fit in
   the existing scene frame, rotation, reset, and static image fallback. Do not
   claim visual compatibility solely because an external GLB validator accepts
   the file.

The current GLTFKit2 loader is not a standards-compliance guarantee. Keep the
asset to core glTF 2.0 geometry and metallic-roughness materials, and rely on
the actual CarPal simulator import/render path as the compatibility gate.

## 6. Product/rights checkpoint

The measurable checkpoint is dimensions, wheelbase, editable component
separation, GLB budget, and technical rendering. Resemblance to the NX
generation is subjective: Product must review the four orthographic and
three-quarter views in the app and record a pass/revise/stop decision before
any high-detail surface modeling. Passing does not clear rights or permit
public distribution. Public release requires a separate rights review of
vehicle design, trademarks/badges, reference photography, and derivative work.

## 7. Architecture approval

Architecture approves this detailed local prototype pass and black-box test
plan as of **2026-12-08**, against reconciled DD blob
`bc23d1797fc83f75bb91562c484ff6576fa60aad`. The DD records the accepted tool
availability, revised budget, license attribution boundary, and subjective
product checkpoint. User authorization plus this plan authorizes the Builder
handoff. The local/private boundary remains mandatory.
