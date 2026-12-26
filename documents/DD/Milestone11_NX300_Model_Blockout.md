# Milestone 11 — 2020 NX 300 Exterior Model Blockout

**Current model decision (2026-12-14).** Explore Vehicle loads `nx300-astra.glb` by default in Debug and Release for the 2020 Lexus NX 300 gasoline profile. The owner retired the generic SUV. Only the Astra mesh ships in the local prototype. If loading fails, show the labeled static vehicle image and keep system cards available. This decision supersedes earlier model selection and generic fallback requirements below. Public distribution remains outside scope.

**Earlier unbadged candidate:** Detailed Blender exterior prototype is built and simulator-verified. QA passes technical checks; PM still says REVISE because it reads as a generic compact crossover rather than a recognizable NX 300. Public distribution remains unapproved pending licensing and vehicle-design review.  
**Product source:** [Milestone 10 visual vehicle prototype](Milestone10_NX300_Visual_Vehicle_Prototype.md), [NX 300 UX specification](NX300_3D_UX_Spec.md), and the current CarPal vehicle profile.  
**Candidate deliverable:** a dimensioned exterior blockout authored in Blender for review in CarPal's local iPhone prototype.

## Owner-directed Astra iteration

The current local visual study follows the owner’s graphite NX 300 photographs. For this candidate the owner requested modeled Lexus emblems on the grille, hatch and wheel centers, plus a more natural side profile and parked front wipers. The hatch includes NX 300 lettering. Keep photos and registration details out of the asset. This amendment supersedes the earlier color and badge constraints only for the local Astra study. The owner prefers the original grille and lighting design without an artificial reflection panorama. Review the lamp returns, window-to-door joints, fuel flap clearance, nose rake and paired wheel spokes against the owner’s photos. See [Astra evidence](../../artifacts/milestone11-nx300-modeling/astra/README.md).

## Original purpose

Create a recognizable, proportionally grounded exterior model for the user's
2020 Lexus NX 300 Signature in Eminent White Pearl. The model should make the
vehicle-centered CarPal experience more personal and let us assess whether a
vehicle-specific visual is worth further modeling effort.

This milestone is a visual prototype, not manufacturing CAD, a service manual,
or a legally validated exact Lexus replica. The target trim and paint describe
the user's vehicle profile; trim-specific styling has not yet been verified.
Until source rights and distribution are reviewed, the asset is for local,
private prototype use only and must not be published, redistributed, or
presented as an official Lexus asset. Keep Milestone 10's generic CC0 SUV as the
app fallback until the candidate passes product and QA review.

## Scope

- Author an exterior blockout in Blender, with a native editable `.blend` source
  and a GLB export for the existing GLTFKit2 + SceneKit viewer.
- Model the recognizable outer silhouette and major visual regions: body,
  roof/glass, wheel arches, four wheels, grille, and principal front/rear light
  forms. Use simple materials and geometry appropriate to an iPhone viewer.
- Use official published overall dimensions as scale constraints. The 2020
  NX 300 owner's manual lists **4,640 mm length × 1,845 mm width × 1,645 mm
  height**, and a **2,660 mm wheelbase**. These measurements anchor scale and
  proportions; they do not define every body contour.
- Use profile context **2020 Lexus NX 300 Signature, Eminent White Pearl** as a
  styling target only. Do not infer that Signature-specific exterior details
  have been confirmed from dimensions or generic catalog data.
- Keep the app's existing diagnostic-data eligibility and displays unchanged.
  The geometry is illustrative and does not establish that any component is
  monitored or healthy.

Reference for dimensions: [2020 Lexus NX 300 Owner's Manual, Specifications](https://cdn.dealereprocess.org/cdn/servicemanuals/lexus/2020-nx300.pdf#page=407).

## Staged delivery and review checkpoint

1. **Reference and blockout:** assemble a reference sheet from sources suitable
   for local modeling; document their origin and usage constraints. Build a
   simple, neutral-material exterior blockout to the dimensional envelope.
   The first candidate is complete, but PM found its silhouette too generic.
   Any further silhouette pass must use stronger multi-angle references.
   Product requested front, level side, rear, and three-quarter views. The user
   chose public visual references instead of supplying personal photos. The
   first pass used a public composite as private guidance and PM rejected it
   for visible glazing gaps, a slab-like cabin transition, and a generic rear.
   That image is not used in the new pass.
2. **Authorized detailed pass:** Product approved using the exact 2020 NX 300
   Commons front/rear photographs under CC BY-SA 3.0. Author a more detailed
   exterior in Blender using these photos as modeling references; record
   attribution, license, changes, hashes, and compatible share-alike terms.
   Reference photos remain outside the app bundle and are not embedded in the
   GLB or exported Blender collection. The adapted model must retain required
   attribution and be distributed under CC BY-SA 3.0 or a compatible license.
3. **Product and QA review:** review the detailed GLB in the CarPal viewer from
   front, side, rear, and three-quarter angles; verify dimensions, rotation,
   reset, materials, and fallback. The generic CC0 model remains the app
   default until both review gates pass.

The product review may reject the detailed pass, request changes, or keep the
generic CC0 asset. CC BY-SA grants rights to the referenced photographs under
its terms; it does not clear separate Lexus design or trademark rights. Passing
the prototype review does not approve public distribution.

## Acceptance criteria

1. The Blender source scene and exported GLB are included in a local project
   artifact directory, with a short README recording Blender version, export
   settings, asset dimensions, and known limitations.
2. The modeled overall length, width, height, and wheelbase match the published
   values above within **±2%** when measured in the Blender scene. Report actual
   measured values in the README.
3. The model has distinct, editable named geometry or collections for the
   body, glass, wheels, grille, and front/rear light forms. This is sufficient
   for visual blockout review; it does not require functional mechanical
   assemblies.
4. Front, side, rear, and three-quarter views communicate a compact luxury SUV
   with proportions judged recognizably close to the 2015–2021 NX generation by
   product review. Trim-specific Signature accuracy is explicitly marked
   unverified unless supported by documented references.
5. The candidate GLB imports offline in the existing iOS viewer, renders
   without missing materials or major orientation/scale defects, and supports
   rotation and reset. The existing generic CC0 model remains available as a
   fallback and can be restored without changing diagnostic behavior.
6. A simulator screenshot set includes default three-quarter, side, front, and
   rear views. Prototype labels make clear that this is a locally authored
   visual model and not a safety inspection or source of diagnostic evidence.
7. The project records source and usage notes for every modeling reference.
   No restricted reference image or source mesh is bundled in the app. Public
   distribution remains disabled pending rights review.
8. Product and independent QA review the blockout before high-detail work.
   Product review records whether the silhouette is worth refining; QA confirms
   dimensions, offline loading, fallback, rotation, and screenshot evidence.

## Out of scope

- Manufacturing-, repair-, or fitment-accurate CAD, collision geometry, or
  engineering tolerances.
- Verified Signature trim package, wheel option, regional differences, or
  Eminent White Pearl paint formula.
- Interior, engine, suspension, underbody, animated parts, or detachable
  diagnostic components.
- New OBD/TPMS readers, vehicle-health claims, or changes to diagnostic policy.
- Public, commercial, or App Store distribution of the model before source and
  derivative-work rights review.
- Replacing the generic CC0 fallback before product and QA acceptance.

## Risks and open decisions

- Official dimensions establish scale but not all exterior contours. Reference
  coverage and source rights determine how close the blockout can be. PM's
  first checkpoint found the candidate still reads as a generic angular
  crossover and does not meet the recognizable NX-generation criterion.
  The user selected a public multi-angle reference for one more local/private
  blockout pass. Its visual use does not grant redistribution rights; public
  release remains subject to separate rights review.
- Blender 3.4.1 is installed at `/Applications/Blender.app`; its bundled glTF
  exporter is the selected no-purchase workflow. No Autodesk Fusion or Alias
  app was found on the development Mac. A test GLB export still needs to be
  validated in the existing iOS loader.
- A locally authored derivative based on Lexus reference material may still
  require permission for public distribution. Obtain rights guidance before
  enabling public release or representing the model as an official Lexus NX.
- The model's mesh density and material complexity must remain suitable for the
  existing iOS rendering path. The blockout uses the preliminary export budget
  defined below; later detail work requires a new on-device review.
- Product must decide whether the next review should prioritize silhouette
  fidelity, visual finish, or interactive part separation. The blockout stage
  prioritizes silhouette and scale.

## Candidate milestone gates

1. Product approves this milestone definition and the private local prototype
   boundary.
2. Architect verifies Blender/export feasibility, asset budget, reference
   workflow, and the existing iOS import path; updates the implementation and
   black-box test plan.
3. Builder delivers the editable blockout source, GLB, metadata, and view set.
4. Independent QA verifies dimensions, loading, rotation/reset, fallback, and
   evidence.
5. Product reviews the blockout checkpoint and either approves detail work or
   retains the generic CC0 model.

## Architecture review

Architecture review confirms Blender 3.4.1 can author and export the GLB format
used by the current viewer and approves the bounded blockout plan in the
implementation and black-box test-plan documents. For this first blockout,
target at most **25,000 triangles**, **2 MB GLB**, and **12 named scene
objects**, with no image textures and only core glTF metallic-roughness
materials. These are prototype guardrails, not final release budgets; revise
only after an on-device performance and appearance review. Dimensional
tolerances are measurable. “Recognizably close to the NX generation” is a
product judgment and must be explicitly reviewed; it is not an objectively
testable geometry metric.

Model references must be inventoried in the artifact README with creator or
photographer, source/location, capture/retrieval date, permitted use, and
whether the reference may be redistributed. User-supplied or self-shot photos
may be used as private modeling references with permission to use the photos;
that does not grant rights to the underlying Lexus vehicle design. Do not
bundle reference photos, watermarks, dealer listing imagery, or source meshes in
the app. Keep the candidate model local and private until a separate rights
review approves broader distribution.
