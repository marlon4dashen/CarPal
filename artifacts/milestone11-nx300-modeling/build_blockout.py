"""Build a locally authored, dimensioned NX-generation exterior blockout.

Coordinate convention in Blender: X length (nose toward -X), Y width,
Z height. The glTF exporter converts Blender's Z-up scene to glTF Y-up.
No source photos, trademarks, or source meshes are embedded.
"""
import bpy
import math
from mathutils import Vector


OUT = '/Users/marlonliu/Desktop/Personal/CarPal/artifacts/milestone11-nx300-modeling/'
bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete(use_global=False)
for collection in list(bpy.data.collections):
    if collection.name != 'Collection':
        bpy.data.collections.remove(collection)

root = bpy.data.collections.get('Collection')
root.name = 'NX300_VehicleRoot'
scene = bpy.context.scene
scene.unit_settings.system = 'METRIC'
scene.unit_settings.scale_length = 1.0


def material(name, color, metallic=0.0, roughness=0.35):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*color, 1.0)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get('Principled BSDF')
    bsdf.inputs['Base Color'].default_value = (*color, 1.0)
    bsdf.inputs['Metallic'].default_value = metallic
    bsdf.inputs['Roughness'].default_value = roughness
    return mat


BODY = material('Eminent White Pearl approximation', (0.78, 0.81, 0.84), 0.48, 0.24)
GLASS = material('Smoked blue glass', (0.035, 0.075, 0.105), 0.18, 0.18)
GLASS.use_backface_culling = False
DARK = material('Graphite trim', (0.025, 0.032, 0.04), 0.12, 0.3)
LAMP = material('Clear lamp lens', (0.76, 0.86, 0.95), 0.25, 0.16)
RED = material('Tail lamp red', (0.58, 0.025, 0.035), 0.15, 0.2)
ALLOY = material('Wheel alloy', (0.42, 0.47, 0.51), 0.82, 0.22)


def mesh_object(name, verts, faces, mat, collection=root):
    mesh = bpy.data.meshes.new(name + 'Mesh')
    mesh.from_pydata(verts, [], faces)
    mesh.materials.append(mat)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode='OBJECT')
    obj.select_set(False)
    return obj


def add_box(verts, faces, center, size):
    x, y, z = center
    sx, sy, sz = [s / 2 for s in size]
    base = len(verts)
    verts.extend([
        (x-sx,y-sy,z-sz),(x+sx,y-sy,z-sz),(x+sx,y+sy,z-sz),(x-sx,y+sy,z-sz),
        (x-sx,y-sy,z+sz),(x+sx,y-sy,z+sz),(x+sx,y+sy,z+sz),(x-sx,y+sy,z+sz),
    ])
    faces.extend([tuple(base+i for i in f) for f in (
        (0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)
    )])


# Lofted body panels: each station stores x, lower/shoulder/roof widths,
# shoulder height, and roof height. The stations create the hood, cabin and
# rear hatch as one readable silhouette.
stations = [
    (-2.320, .56, .69, .59, .68, .82),
    (-2.180, .67, .80, .67, .82, .94),
    (-1.850, .72, .88, .74, .91, .99),
    (-1.400, .74, .9225, .77, .96, 1.02),
    (-.980, .75, .9225, .78, 1.00, 1.06),
    (-.680, .77, .9225, .77, 1.16, 1.43),
    (-.360, .78, .9225, .77, 1.27, 1.645),
    (.520, .78, .9225, .76, 1.25, 1.645),
    (.900, .77, .89, .75, 1.12, 1.49),
    (1.250, .75, .86, .74, 1.05, 1.33),
    (1.650, .72, .83, .71, 1.00, 1.12),
    (2.050, .68, .79, .67, .91, 1.00),
    (2.250, .62, .73, .61, .80, .91),
    (2.320, .50, .61, .50, .66, .78),
]
verts, faces = [], []
for x, lower, shoulder, roof, shoulder_z, roof_z in stations:
    # A chamfered six-point cross-section, symmetric about the vehicle center.
    ring = [
        (x, -lower, .22), (x, -shoulder, shoulder_z),
        (x, -roof, roof_z), (x, roof, roof_z),
        (x, shoulder, shoulder_z), (x, lower, .22),
    ]
    verts.extend(ring)
for i in range(len(stations)-1):
    for j in range(6):
        a = i*6+j; b = i*6+(j+1)%6
        faces.append((a,b,b+6,a+6))
faces.append(tuple(range(5,-1,-1)))
faces.append(tuple((len(stations)-1)*6+j for j in range(6)))
body = mesh_object('NX300_Body', verts, faces, BODY)
for poly in body.data.polygons:
    poly.use_smooth = True
bev = body.modifiers.new('Soft blockout edges', 'BEVEL')
bev.width = .025
bev.segments = 2
bev.limit_method = 'ANGLE'


# Dark side glazing and front/rear windshields are all one named object. Keep
# the side panes just outside the body loft so they read as glass in close views.
gverts, gfaces = [], []
def glass_quad(points):
    base = len(gverts)
    gverts.extend(points)
    gfaces.append(tuple(base+i for i in range(len(points))))

# Larger, clearly separated front and rear side panes. The raised rear beltline
# and sloping quarter glass help establish the 2015-2021 NX-generation cabin.
side_windows = [
    # Follow the sloped cabin flanks: the lower edge sits near the shoulder
    # width while the roof edge narrows to the roof half-width.
    [(-.73,1.18,.895),(-.43,1.47,.785),(.10,1.47,.785),(.12,1.28,.875)],
    [(.15,1.28,.875),(.13,1.47,.785),(.78,1.43,.765),(1.16,1.17,.855)],
    [(.98,1.40,.775),(1.30,1.32,.755),(1.64,1.04,.805),(1.18,1.17,.855)],
]
for points in side_windows:
    # Reference tuples are (longitudinal X, vertical Z, lateral Y).
    # The positive-side order points outward (+Y); reverse it on the
    # negative side so each pane has an outward-facing normal after export.
    glass_quad([(x, -width, height) for x,height,width in reversed(points)])
    glass_quad([(x, width, height) for x,height,width in points])
# Windshields sit over the lofted front/rear cabin slopes, leaving the roofline
# and hatch silhouette visible in profile.
glass_quad([(-1.00,-.77,1.08),(-.67,-.80,1.40),(-.67,.80,1.40),(-1.00,.77,1.08)])
glass_quad([(.88,-.81,1.48),(1.48,-.70,1.10),(1.48,.70,1.10),(.88,.81,1.48)])
glass = mesh_object('NX300_Glass', gverts, gfaces, GLASS)
solid = glass.modifiers.new('Glass thickness', 'SOLIDIFY'); solid.thickness = .008


# Spindle-like front grille, inset at nose; deliberately no logo or emblem.
grille_verts = [(-2.326, -.45, .72),(-2.326, .45, .72),(-2.326,.32,.34),
                (-2.326,-.32,.34),(-2.30,0,.52)]
grille_faces = [(0,1,4),(1,2,4),(2,3,4),(3,0,4)]
grille = mesh_object('NX300_Grille', grille_verts, grille_faces, DARK)


# Head and tail lamps, left/right shapes batched per axle group.
fverts, ffaces = [], []
rverts, rfaces = [], []
for side in (-1,1):
    # Lamps sit on the end planes of the nose and tail, integrated into the
    # front/rear silhouette rather than hovering above the body shell.
    add_box(fverts, ffaces, (-2.275, side*.54, .775), (.085,.29,.105))
    add_box(rverts, rfaces, (2.275, side*.55, .835), (.085,.28,.105))
front_lights = mesh_object('NX300_Lights_Front', fverts, ffaces, LAMP)
rear_lights = mesh_object('NX300_Lights_Rear', rverts, rfaces, RED)


# Lower side cladding and simple wheel-arch outlines. A consolidated object
# keeps the blockout under the agreed object budget. Roof rails are omitted in
# this pass because their previous placement read as detached bars.
wheelbase_half = 2.660/2
tverts, tfaces = [], []
for side in (-1,1):
    add_box(tverts,tfaces,(0.05,side*.86,.30),(3.25,.045,.12))
    # Arc bands emphasize the four wheel openings while remaining simple
    # silhouette geometry rather than detailed body surfacing.
    for wheel_x in (-wheelbase_half, wheelbase_half):
        outer_radius, inner_radius = .49, .43
        steps = 16
        arc_points = []
        for radius in (outer_radius, inner_radius):
            ring = []
            for index in range(steps + 1):
                angle = math.pi * index / steps
                ring.append((wheel_x + radius * math.cos(angle),
                             side * .935,
                             .365 + radius * math.sin(angle)))
            arc_points.append(ring)
        outer, inner = arc_points
        base = len(tverts)
        tverts.extend(outer + inner)
        for index in range(steps):
            tfaces.append((base + index, base + index + 1,
                           base + steps + 2 + index, base + steps + 1 + index))
trim = mesh_object('NX300_Trim', tverts, tfaces, DARK)


# Four separate wheel/tire objects, centers exactly 2.660 m apart.
def make_wheel(name, x, side):
    y = side*.785
    z = .365
    # Torus axis is local Z; rotate 90 degrees about X so axle points across Y.
    bpy.ops.mesh.primitive_torus_add(major_segments=32, minor_segments=10,
                                    location=(x,y,z), major_radius=.265,
                                    minor_radius=.095)
    tire = bpy.context.object
    tire.name = name
    tire.rotation_euler[0] = math.pi/2
    tire.data.materials.append(DARK)
    # Low-poly alloy center, oriented with the wheel face toward each side.
    bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=.225, depth=.025,
                                       location=(x, side*.887, z),
                                       rotation=(math.pi/2,0,0))
    hub = bpy.context.object
    hub.name = name + '_hub_temp'
    hub.data.materials.append(ALLOY)
    bpy.ops.object.select_all(action='DESELECT')
    tire.select_set(True); hub.select_set(True)
    bpy.context.view_layer.objects.active = tire
    bpy.ops.object.join()
    tire.name = name
    # Tread segmentation is represented with shallow rings, no texture maps.
    for poly in tire.data.polygons:
        poly.use_smooth = True
    return tire

for x, axle in ((-wheelbase_half,'F'),(wheelbase_half,'R')):
    for side, label in ((-1,'L'),(1,'R')):
        make_wheel('NX300_Wheel_'+axle+label, x, side)


# Flat ground not exported. Set useful viewport framing for Blender inspection.
for obj in scene.objects:
    obj.select_set(False)
scene.render.engine = 'BLENDER_EEVEE'
scene.render.resolution_x = 1100
scene.render.resolution_y = 720
scene.render.resolution_percentage = 100
scene.world.color = (0.12,0.12,0.12)

# Ensure the scene uses only the vehicle collection for export.
bpy.ops.object.select_all(action='DESELECT')
for obj in root.objects:
    obj.select_set(True)
bpy.context.view_layer.objects.active = body
bpy.ops.wm.save_as_mainfile(filepath=OUT + 'NX300_Blockout.blend')
bpy.ops.export_scene.gltf(filepath=OUT + 'nx300-blockout.glb', export_format='GLB',
                          use_selection=True, export_apply=True,
                          export_materials='EXPORT', export_image_format='AUTO',
                          export_cameras=False, export_lights=False)
