# 2020 NX 300 • Astra study, 13 December 2026

Open NX300.blend and rotate Hood around local Y by +1.04 radians to inspect the bay. The saved model is closed. The corresponding glTF axis is −Z. To rebuild the scene, GLB and eight Cycles previews, run this from the project root on the authoring Mac.

```sh
/Applications/Blender.app/Contents/MacOS/Blender -b -t 6 --python-exit-code 1 -P artifacts/milestone11-nx300-modeling/astra/build.py
```

Explore Vehicle loads `CarPal/Resources/VehicleModels/nx300-astra.glb` by default in Debug and Release for the supported 2020 NX 300. No model launch argument is required. The eight PNGs are Blender renders. Use face.png for the front lighting, tail.png for the straight rear view, rear.png for the quarter panel transitions, side.png for the silhouette and wheel.png for the hub detail. The revised rear shell meets the rear glass directly. The grille, hatch and four wheel centers carry modeled Lexus emblems, with NX 300 lettering on the hatch. The earlier simulator and QA records apply only to the previous GLB.

## Second owner review

Open [the local comparison](comparison/index.html) and drag across any of six views to compare with the first accepted graphite study (GLB SHA-256 prefix `b247ee477af6`). The additional [front angle](owner-angle.png) follows the oblique reference IMG_9142. The image shows where the wipers park and how the hood meets the grille and lamps. IMG_9534 supplies the wheel and tyre reference. The previews contain rendered geometry only. Tyre details are illustrative and cannot identify a tyre specification.

## Owner photo revision

The front, driver side and rear photos supplied by the owner informed the single projector, thin lower light guide, graphite metallic finish, door relief, fuel door, glass rake, tailgate recess and bumper ledge. The private images and plate details are excluded. The paint and angles are visual estimates under garage lighting. The exported GLB uses core metallic and roughness values. The viewer uses its default lighting without a custom reflection panorama. Cycles lighting differs from SceneKit.

## Reference decisions

- [Lexus 2020 NX gallery](https://pressroom.lexus.com/vehicle/2020-lexus-nx/) identifies the model year. The two [front](https://commons.wikimedia.org/wiki/File:2020_Lexus_NX300_Luxury_in_Eminent_White_Pearl,_front_right.jpg) and [rear](https://commons.wikimedia.org/wiki/File:2020_Lexus_NX300_Luxury_in_Eminent_White_Pearl,_rear_right.jpg) three-quarter views show a Luxury trim vehicle. The reference informed the grille waist, detached running lights, tapering side glass, sill fold, arch bands, lamp returns, spoiler and exhaust surrounds. The opposite side is mirrored. Projector internals, wheel spokes and trim are illustrative.
- [North American NX 300 manual OM78528U](https://assets.sia.toyota.com/publications/en/om-s/OM78528U/pdf/OM78528U.pdf), printed p.408. Targets in metres are 4.640 × 1.845 × 1.645 excluding mirrors, axle spacing 2.660, track 1.580 with 225/60R18. Mirror span 2.144 is an artistic estimate. Matching envelope dimensions cannot establish local accuracy.
- Printed pp.333 and 335 distinguish the release and auxiliary catch and show the engine bay from the front. C_OilFiller, D_Dipstick and K_Washer correspond to diagram C, D and K. Cap positions are estimates from the diagram. The neck represents only the visible end. The engine cover, hoses, battery and supports are schematic. The single pivot is illustrative. The release hardware, safety catch, exact hinge linkage and underside service points have not been reconstructed. Verify against a matching real vehicle before authoring lessons. Oil top-up and a complete oil change require separate flows.

Photos by Mr.choppers, Wikimedia Commons, [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/). Changes include reconstructed geometry, independently modeled bay and studio renders. The same license applies to this model and renders. See the [notice](../../../CarPal/Resources/VehicleModels/NX300_MODEL_LICENSE.md) for attribution and private prototype scope.

### Reviewed export

The second pass reshaped the front overhang and rear quarter, realigned the door and pillar seams, spaced the fuel flap clear of the lamps and added parked blades and sculpted wheels. After UX requested further work on the nose and tail lamp returns, independent PM and UX reviewers accepted the revised renders for the local phone prototype. Runtime verification remains open.

Blender 3.4.1 exports a binary glTF 2.0 file before adding preview cameras or lights. The script disables animation and texture coordinates and writes the copyright notice into the asset. Remaining settings use the factory defaults. The final GLB has 59,720 triangles, 8 materials and 1,392,688 bytes. Measured dimensions are 4.640 × 1.872 × 1.645 m excluding mirrors, with a 2.660 m wheelbase. The previous wheel comparison uses the same camera distance as the new close-up.

SHA-256 `ce85d211de236b0119369cae69e823b9fce1aa345b89cd9f7dbbf8f137980006`.
