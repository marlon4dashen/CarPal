# Milestone 11 — NX 300 model blockout black-box test plan

**Status:** Architecture reviewed and approved for detailed-prototype verification.  
**Review date:** 2026-12-08  
**Design basis:** `documents/DD/Milestone11_NX300_Model_Blockout.md`, Git blob `9ec9b3018d292028514f37c6528a4a002794f8d9` (includes the owner-directed Astra iteration).  
**Implementation basis:** `documents/Impl/Milestone11_NX300_Modeling_Implementation.md`.

**Current model decision (2026-12-14).** Explore Vehicle loads `nx300-astra.glb` by default in Debug and Release for the 2020 Lexus NX 300 gasoline profile. The owner retired the generic SUV. Only the Astra mesh ships in the local prototype. If loading fails, show the labeled static vehicle image and keep system cards available. This decision supersedes earlier model selection and generic fallback requirements below. Public distribution remains outside scope.

**Astra scope amendment.** For the local Astra model, the owner requested modeled grille, hatch and wheel badges. The NX 300 hatch lettering and these emblems are permitted in this study. The unbadged requirements below apply to the earlier candidate. Image textures, private photos and plate data remain excluded. Report mirror span separately from body width. The viewer groups the top-level GLB nodes at import. Record visual review separately from runtime and public release decisions.

## Test objective

Independently verify that the locally authored blockout meets the measurable
dimension, structure, budget, offline import, fallback, fit, rotation, and
evidence requirements. Product judges whether the silhouette is recognizably
close to the NX generation; this is a documented product checkpoint, not a
pass/fail metric that QA can objectively derive from a mesh.

## Preconditions and test fixtures

- Verify that the app bundles only `nx300-astra.glb` and needs no model argument.
- Simulator/network can be run offline. No OBD adapter is required; testing
  uses the existing saved/mocked assessment only.
- Candidate fixture carries no real diagnostic measurements. A visual part
  selection can open the existing detail/unavailable content but must not
  assert health based on the model.

## Black-box cases

### A. Source scene, provenance, dimensions, and export budget

1. Open the delivered `.blend` scene in Blender 3.4.1. Confirm it opens without
   missing-reference warnings and contains only authored geometry/materials,
   with no source-photo planes, brand-logo images, or reference-image textures
   in the exported collection.
2. Confirm the named root and required editable body, glass, grille, lights,
   trim, and four wheel objects exist, with part objects named for review.
3. Measure the exported candidate's bounds in model coordinates. Require
   length 4.640 m, width 1.845 m, height 1.645 m, and wheelbase 2.660 m, each
   within ±2%. Check wheelbase between front and rear axle centers, not wheel
   exterior edges. Record measured values in the README.
4. Check the GLB is at most 4 MB, has at most 60,000 triangles after
   triangulation, has at most 8 core PBR materials, has no image textures, and
   has no external file URIs or non-core extensions. Any
   deviation blocks acceptance until documented and reviewed.
5. Re-export from the delivered `.blend` using the documented Blender 3.4.1
   GLB settings and compare the export with the committed candidate. Confirm
   the README includes Blender version, export choices, measured bounds,
   counts, SHA-256, source/photo provenance, required attribution, CC BY-SA
   model license, and restrictions. QA checks source references are not
   distributed with the app and the adapted asset carries license metadata.

### B. Offline load and fallback

1. Launch offline without a model argument and open Explore Vehicle. Confirm the NX 300 loads with no error.
2. Confirm the caption reads “NX 300 · Interactive 3D model” and the hood can open and close.
3. With a missing or malformed GLB, confirm the static vehicle image, unavailable message and system cards remain accessible.

### C. Default framing, rotation, and reset

1. With the candidate selected, reset the view. In the default camera frame,
   the whole car is visible, grounded, not clipped, and presented from a
   front-left three-quarter angle. Its nose is toward model −X, +Y is up, and
   the expected front and side are visually unambiguous. Confirm the model
   scale is comparable to the current generic viewer and not cropped by its
   container.
2. Capture the default frame. Drag across the model to rotate to an
   approximately broadside view; capture. Continue the drag to an approximately
   rear three-quarter view; capture. Reset and capture again. The orientation
   changes visibly after each drag, all geometry rotates as one vehicle, and
   reset returns to the same composition as the initial frame (allow small
   antialiasing/render variance; no persistent yaw/zoom offset).
3. Confirm no separate 2D overlay pin remains fixed to the screen while its
   corresponding vehicle region rotates. If region markers are present, they
   remain attached to their named/defined 3D anchors across the tested views;
   obscured points may be occluded by the body rather than sliding across its
   face. All named cards remain usable after reset and rotation.
4. Inspect default, broadside, front, and rear screenshots. If gestures cannot
   reproducibly reach the front/rear views, document the reachable angles or
   add a test-only view selector before treating four-view evidence as complete.
   Save screenshots with clear view labels under
   `artifacts/milestone11-nx300-modeling/screenshots/`.

### D. Regression and product checkpoint

1. Open Engine, Emissions, Electrical, and Tires through their labeled cards.
   Each destination and unavailable explanation matches its current evidence
   contract. The candidate does not add new OBD commands, fake readings,
   reclassify data, or display tire pressure when TPMS is unavailable.
2. Verify candidate/fallback switching does not change the saved assessment,
   vehicle identity, diagnostic profile eligibility, or Quick Scan state.
3. Product reviews default/front, side, rear, and three-quarter screenshots and
   records **pass**, **revise**, or **stop** for perceived resemblance. Include
   the trim-accuracy caveat and references reviewed. QA does not replace this
   subjective product decision with an invented similarity score.
4. Verify no reference photograph, watermark, or brand mark is bundled. Confirm
   the README attributes both Commons photos to Mr.choppers, links CC BY-SA
   3.0, notes changes, and states the model's ShareAlike distribution terms.
   This test only confirms package contents and notices; it does not provide
   legal clearance for the underlying vehicle design or public use.

## Evidence required for acceptance

- Blender screenshot of dimensions/object hierarchy plus measured bounds,
  axle-center wheelbase, triangle/object/material counts, and GLB size in the
  README.
- GLB hash and Blender export settings; a no-external-reference audit.
- Simulator screenshots for default, broadside, front, rear, and after reset.
- Test record identifying simulator model/OS, offline condition, selected
  candidate/fallback mode, pass/fail per case, and any visual/performance issue.
- Product's separate written silhouette checkpoint result.

Passing these tests accepts only a local/private blockout for further design
discussion. It does not accept high-detail surfacing, prove an exact production
vehicle match, establish IP rights, or authorize public distribution.
