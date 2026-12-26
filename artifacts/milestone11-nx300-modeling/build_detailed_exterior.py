"""Build a locally authored, dimensioned, detailed NX-generation exterior prototype.

Coordinate convention in Blender: X length (nose toward -X), Y width,
Z height. The glTF exporter converts Blender's Z-up scene to glTF Y-up.
No source photos, trademarks, or source meshes are embedded.
"""
import bpy
import math
from mathutils import Vector
from mathutils.bvhtree import BVHTree


OUT = '/Users/marlonliu/Desktop/Personal/CarPal/artifacts/milestone11-nx300-modeling/'
BLEND_NAME = 'NX300_Detailed_Exterior.blend'
GLB_NAME = 'nx300-detailed-exterior.glb'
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
RED = material('Tail lamp red', (0.95, 0.012, 0.022), 0.05, 0.18)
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
key_stations = [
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
stations = []
subdivisions = 4
for segment in range(len(key_stations)-1):
    p0 = key_stations[max(0, segment-1)]
    p1 = key_stations[segment]
    p2 = key_stations[segment+1]
    p3 = key_stations[min(len(key_stations)-1, segment+2)]
    for step in range(subdivisions):
        t = step / subdivisions
        row = [p1[0] + (p2[0]-p1[0])*t]
        for column in range(1, len(p1)):
            t2, t3 = t*t, t*t*t
            value = .5*((2*p1[column]) + (-p0[column]+p2[column])*t
                + (2*p0[column]-5*p1[column]+4*p2[column]-p3[column])*t2
                + (-p0[column]+3*p1[column]-3*p2[column]+p3[column])*t3)
            row.append(value)
        stations.append(tuple(row))
stations.append(key_stations[-1])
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
subsurf = body.modifiers.new('Smooth sculpted station transitions', 'SUBSURF')
subsurf.subdivision_type = 'CATMULL_CLARK'
subsurf.levels = 1
subsurf.render_levels = 1


# Fitted side glazing. Evaluate the loft cross-section at each window vertex so
# the glass follows the cabin face rather than floating away from the shell.
gverts, gfaces = [], []
def glass_quad(points):
    base = len(gverts)
    side_sign = 1 if sum(p[1] for p in points) > 0 else -1
    if len(points) == 4 and all(p[1]*side_sign > 0 for p in points):
        # Subdivide side panes and project every sample onto the lofted cabin
        # face. A single planar quad intersects the curved shell and creates
        # visible white wedges through the glass at phone scale.
        steps = 10
        for row in range(steps+1):
            v = row/steps
            for column in range(steps+1):
                u = column/steps
                weights = ((1-u)*(1-v), u*(1-v), u*v, (1-u)*v)
                x = sum(points[i][0]*weights[i] for i in range(4))
                z = sum(points[i][2]*weights[i] for i in range(4))
                width = body_side_width(x,z,side_sign,offset=.018)
                gverts.append((x,side_sign*width,z))
        for row in range(steps):
            for column in range(steps):
                a=base+row*(steps+1)+column
                gfaces.append((a,a+1,a+steps+2,a+steps+1))
    else:
        gverts.extend(points)
        gfaces.append(tuple(base+i for i in range(len(points))))

def cabin_side_width(x, z):
    # Match the body shell's station interpolation and shoulder-to-roof slope.
    pair = next((i for i in range(len(stations)-1)
                 if stations[i][0] <= x <= stations[i+1][0]), None)
    if pair is None:
        return .70
    a, b = stations[pair], stations[pair+1]
    t = (x-a[0])/(b[0]-a[0])
    shoulder = a[2]*(1-t)+b[2]*t
    roof = a[3]*(1-t)+b[3]*t
    shoulder_z = a[4]*(1-t)+b[4]*t
    roof_z = a[5]*(1-t)+b[5]*t
    lower = a[1]*(1-t)+b[1]*t
    if z <= shoulder_z:
        return lower + (shoulder-lower)*max(0.0, min(1.0, (z-.22)/max(.001, shoulder_z-.22)))
    return shoulder + (roof-shoulder)*max(0.0, min(1.0, (z-shoulder_z)/max(.001, roof_z-shoulder_z)))

def roof_height(x):
    pair = next((i for i in range(len(stations)-1)
                 if stations[i][0] <= x <= stations[i+1][0]), None)
    if pair is None: return 1.0
    a,b = stations[pair],stations[pair+1]
    t=(x-a[0])/(b[0]-a[0])
    return a[5]*(1-t)+b[5]*t

_side_surface_cache = {}
_top_surface_cache = {}
_body_bvh = None
def body_bvh():
    global _body_bvh
    if _body_bvh is None:
        depsgraph=bpy.context.evaluated_depsgraph_get()
        _body_bvh=BVHTree.FromObject(body,depsgraph)
    return _body_bvh

def body_side_width(x,z,side,offset=.012):
    key=(round(x,4),round(z,4),side,round(offset,4))
    if key in _side_surface_cache: return _side_surface_cache[key]
    location,normal,index,distance=body_bvh().ray_cast(
        Vector((x,side*2.5,z)),Vector((0,-side,0)),5.0)
    if location is not None:
        value=abs(location.y)+offset
    else:
        value=cabin_side_width(x,z)+offset
    _side_surface_cache[key]=value
    return value

def body_top_height(x,y,offset=.008):
    key=(round(x,4),round(y,4),round(offset,4))
    if key in _top_surface_cache: return _top_surface_cache[key]
    location,normal,index,distance=body_bvh().ray_cast(
        Vector((x,y,3.0)),Vector((0,0,-1)),4.0)
    value=location.z+offset if location is not None else roof_height(x)+offset
    _top_surface_cache[key]=value
    return value

_end_surface_cache={}
def body_end_x(y,z,end,offset=.008):
    key=(round(y,4),round(z,4),end,round(offset,4))
    if key in _end_surface_cache:return _end_surface_cache[key]
    direction=Vector((1,0,0)) if end=='front' else Vector((-1,0,0))
    origin=Vector((-3.0,y,z)) if end=='front' else Vector((3.0,y,z))
    location,normal,index,distance=body_bvh().ray_cast(origin,direction,6.0)
    if location is None:value=-2.32 if end=='front' else 2.32
    else:value=location.x+(-offset if end=='front' else offset)
    _end_surface_cache[key]=value
    return value

# Three convex side panes per side: front door, rear door and rear quarter.
side_windows = [
    [(-.79,1.12),(-.48,1.53),(.11,1.53),(.20,1.16)],
    [(.27,1.16),(.20,1.52),(.75,1.48),(1.03,1.13)],
    [(1.08,1.12),(.91,1.43),(1.20,1.30),(1.58,1.02)],
]
for points in side_windows:
    fitted = [(x, height, cabin_side_width(x,height)+.015) for x,height in points]
    glass_quad([(x, -width, height) for x,height,width in reversed(fitted)])
    glass_quad([(x, width, height) for x,height,width in fitted])
# Windshields sit over the lofted front/rear cabin slopes, leaving the roofline
# and hatch silhouette visible in profile.
glass_quad([(-1.00,-.765,1.08),(-.67,-.775,1.40),(-.67,.775,1.40),(-1.00,.765,1.08)])
glass_quad([(.88,-.755,1.48),(1.62,-.70,1.14),(1.62,.70,1.14),(.88,.755,1.48)])
glass = mesh_object('NX300_Glass', gverts, gfaces, GLASS)
for polygon in glass.data.polygons:
    polygon.use_smooth = True
solid = glass.modifiers.new('Glass thickness', 'SOLIDIFY'); solid.thickness = .008


# Badge-free spindle grille: tapered dark opening with slats following its ends.
grille_verts = [(-2.356,-.43,.78),(-2.356,.43,.78),(-2.356,.34,.34),
                (-2.356,-.34,.34),(-2.362,0,.56)]
grille_faces = [(0,1,4),(1,2,4),(2,3,4),(3,0,4)]
mesh_object('NX300_Grille', grille_verts, grille_faces, DARK)
slat_verts,slat_faces=[],[]
for index in range(6):
    z0=.385+index*.061
    z1=z0+.020
    def grille_half_width(z):
        return .34+.09*math.sin(math.pi*(z-.34)/.44)
    half0,half1=grille_half_width(z0),grille_half_width(z1)
    base=len(slat_verts)
    slat_verts.extend([(-2.369,-half0,z0),(-2.369,half0,z0),
                       (-2.369,half1,z1),(-2.369,-half1,z1)])
    slat_faces.append((base,base+1,base+2,base+3))
mesh_object('NX300_GrilleSlats',slat_verts,slat_faces,ALLOY)


# Lower side cladding and simple wheel-arch outlines. A consolidated object
# keeps the blockout under the agreed object budget. Roof rails are omitted in
# this pass because their previous placement read as detached bars.
wheelbase_half = 2.660/2
tverts, tfaces = [], []
for side in (-1,1):
    add_box(tverts,tfaces,(0.05,side*.80,.30),(3.25,.035,.12))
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
                px = wheel_x + radius * math.cos(angle)
                pz = .365 + radius * math.sin(angle)
                ring.append((px, side * (cabin_side_width(px,pz)+.018), pz))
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
    for spoke_index in range(10):
        angle = 2 * math.pi * spoke_index / 10
        bpy.ops.mesh.primitive_cube_add(size=1, location=(
            x + math.cos(angle)*.102, side*.906, z + math.sin(angle)*.102))
        spoke = bpy.context.object
        spoke.name = name + '_spoke_temp'
        spoke.dimensions = (.184, .018, .027)
        spoke.rotation_euler[1] = -angle
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        spoke.data.materials.append(ALLOY)
    bpy.ops.object.select_all(action='DESELECT')
    joined = [tire, hub] + [obj for obj in bpy.context.scene.objects
                            if obj.name.startswith(name + '_spoke_temp')]
    for obj in joined:
        obj.select_set(True)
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
### Exterior details: sculpted visual cues grouped into semantic meshes.
def add_curve_object(name, paths, bevel_depth, mat):
    data = bpy.data.curves.new(name + 'Curve', 'CURVE')
    data.dimensions = '3D'
    data.resolution_u = 2
    data.bevel_depth = bevel_depth
    data.bevel_resolution = 2
    for path in paths:
        spline = data.splines.new('POLY')
        spline.points.add(len(path)-1)
        for point, co in zip(spline.points, path):
            point.co = (*co, 1)
    obj = bpy.data.objects.new(name, data)
    root.objects.link(obj)
    data.materials.append(mat)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.convert(target='MESH')
    obj = bpy.context.object
    obj.select_set(False)
    return obj

def side_curve_path(points, side, lift=.012):
    dense=[]
    for i,(x,z) in enumerate(points[:-1]):
        x2,z2=points[i+1]
        for j in range(8):
            t=j/8
            px=x+(x2-x)*t; pz=z+(z2-z)*t
            dense.append((px,side*body_side_width(px,pz,side,lift),pz))
    x,z=points[-1]
    dense.append((x,side*body_side_width(x,z,side,lift),z))
    return dense

def add_bevel_box(name, center, size, mat, bevel=.025):
    bpy.ops.mesh.primitive_cube_add(size=1, location=center)
    obj = bpy.context.object
    obj.name = name
    obj.dimensions = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.data.materials.append(mat)
    mod = obj.modifiers.new('Soft formed edges', 'BEVEL')
    mod.width = bevel
    mod.segments = 3
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.modifier_apply(modifier=mod.name)
    obj.select_set(False)
    return obj

# Hood creases, door breaks, rising shoulder and lower door sculpture.
for side in (-1, 1):
    add_curve_object('NX300_DoorSeams_' + ('L' if side < 0 else 'R'), [
        side_curve_path([(-.45,.52),(-.38,.92),(-.28,1.12)],side,.002),
        side_curve_path([(.82,.48),(.85,.88),(.78,1.19)],side,.002),
    ], .006, DARK)
    add_curve_object('NX300_SideCharacter_' + ('L' if side < 0 else 'R'), [
        side_curve_path([(-1.85,.86),(-1.30,.99),(-.65,1.08),(.05,1.09),(.70,1.04),(1.28,.96),(1.83,.85)],side,.002),
        side_curve_path([(-1.45,.48),(-.70,.53),(.02,.55),(.75,.52),(1.52,.47)],side,.002),
    ], .008, BODY)
    edge_paths=[side_curve_path(points+[points[0]],side,.019) for points in side_windows]
    add_curve_object('NX300_GlassSurround_' + ('L' if side < 0 else 'R'),edge_paths,.005,DARK)

# Hood edge creases visible in the forward three-quarter view.
hood_profiles=[(-2.18,.40),(-1.86,.38),(-1.48,.33),(-1.08,.28)]
hood_paths=[]
for side in (-1,1):
    path=[]
    for x,lateral in hood_profiles:
        y=side*lateral
        path.append((x,y,body_top_height(x,y,.009)))
    hood_paths.append(path)
add_curve_object('NX300_HoodCreases',hood_paths,.008,BODY)

# No-badge spindle grille frame and layered lower openings, oriented to the nose.
g2v = [(-2.337,-.51,.81),(-2.337,.51,.81),(-2.337,.37,.31),(-2.337,-.37,.31),
       (-2.345,-.44,.76),(-2.345,.44,.76),(-2.345,.31,.37),(-2.345,-.31,.37)]
g2f = [(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]
mesh_object('NX300_GrilleFrame',g2v,g2f,ALLOY)
for side in (-1,1):
    intake_x=body_end_x(side*.76,.52,'front',.006)
    add_bevel_box('NX300_CornerIntake_'+str(side),(intake_x,side*.76,.52),(.03,.08,.22),DARK,.025)
    fog_x=body_end_x(side*.72,.38,'front',.008)
    add_bevel_box('NX300_FogLamp_'+str(side),(fog_x,side*.72,.38),(.025,.06,.05),LAMP,.018)

# Swept front lamp and DRL faces follow the evaluated nose surface.
front_lamp_verts,front_lamp_faces=[],[]
for side in (-1,1):
    for outline in (
        [(side*.50,.905),(side*.77,.940),(side*.82,.900),(side*.59,.855)],
        [(side*.53,.825),(side*.77,.840),(side*.79,.823),(side*.55,.808)],
    ):
        base=len(front_lamp_verts)
        front_lamp_verts.extend([(body_end_x(y,z,'front',.012),y,z) for y,z in outline])
        front_lamp_faces.append(tuple(base+i for i in range(4)))
mesh_object('NX300_Lights_Front',front_lamp_verts,front_lamp_faces,LAMP)

# Mirrors, handles and rear-view trim; no identifying marks or badges.
for side in (-1,1):
    add_bevel_box('NX300_MirrorBase_'+str(side),(-.93,side*.79,1.12),(.19,.10,.105),DARK,.035)
    add_bevel_box('NX300_MirrorHousing_'+str(side),(-.99,side*.84,1.19),(.27,.18,.14),BODY,.055)
    add_bevel_box('NX300_DoorHandles_'+str(side),(-.16,side*.79,1.00),(.23,.035,.055),ALLOY,.02)
    add_bevel_box('NX300_DoorHandlesRear_'+str(side),(.98,side*.77,.98),(.22,.035,.052),ALLOY,.02)
    add_bevel_box('NX300_CladdingFront_'+str(side),(-1.00,side*(cabin_side_width(-1.00,.30)+.012),.30),(1.10,.035,.16),DARK,.045)
    add_bevel_box('NX300_CladdingRear_'+str(side),(1.00,side*(cabin_side_width(1.00,.30)+.012),.30),(1.15,.035,.16),DARK,.045)

# Roof rails sampled densely against the curved roof shell to avoid detached
# fragments. A slim lip spoiler follows the rear roof surface.
for side in (-1,1):
    rail_path=[]
    samples=[-.55+(.12+.55)*i/10 for i in range(11)] + [.12+(.66-.12)*i/10 for i in range(1,11)]
    for x in samples:
        y=side*.62
        rail_path.append((x,y,body_top_height(x,y,.008)))
    add_curve_object('NX300_RoofRail_'+str(side), [rail_path], .006, ALLOY)
    add_bevel_box('NX300_ExhaustTip_'+str(side),(2.26,side*.60,.235),(.13,.18,.075),ALLOY,.028)
spoiler_path=[(1.67,y,body_top_height(1.67,y,.009)) for y in (-.60,-.40,-.20,0,.20,.40,.60)]
add_curve_object('NX300_RearSpoiler',[spoiler_path],.032,DARK)

# Wraparound rear lamp faces and a clear accent follow the evaluated tail.
rear_lamp_verts,rear_lamp_faces=[],[]
rear_clear_verts,rear_clear_faces=[],[]
for side in (-1,1):
    outline=[(side*.34,.78),(side*.72,1.00),(side*.84,.96),(side*.62,.76)]
    base=len(rear_lamp_verts)
    rear_lamp_verts.extend([(body_end_x(y,z,'rear',.012),y,z) for y,z in outline])
    rear_lamp_faces.append(tuple(base+i for i in range(4)))
    clear_outline=[(side*.39,.965),(side*.70,1.015),(side*.80,.985),(side*.51,.925)]
    base=len(rear_clear_verts)
    rear_clear_verts.extend([(body_end_x(y,z,'rear',.010),y,z) for y,z in clear_outline])
    rear_clear_faces.append(tuple(base+i for i in range(4)))
mesh_object('NX300_Lights_Rear',rear_lamp_verts,rear_lamp_faces,RED)
mesh_object('NX300_TailLampClear',rear_clear_verts,rear_clear_faces,LAMP)

hatch_path=[]
for y in (-.50,-.25,0,.25,.50):
    hatch_path.append((body_end_x(y,.99,'rear',.009),y,.99))
add_curve_object('NX300_HatchSeam',[hatch_path],.006,DARK)

# Keep meaningful part groups under the approved 40-object budget by joining
# left/right counterparts into one semantic mesh object each.
paired_prefixes = [
    'NX300_DoorSeams_', 'NX300_SideCharacter_', 'NX300_GlassSurround_',
    'NX300_LowerIntake_', 'NX300_CornerIntake_', 'NX300_FogLamp_',
    'NX300_Headlamp_', 'NX300_DRL_', 'NX300_MirrorBase_',
    'NX300_MirrorHousing_', 'NX300_DoorHandles_', 'NX300_DoorHandlesRear_',
    'NX300_CladdingFront_', 'NX300_CladdingRear_', 'NX300_RoofRail_',
    'NX300_TailLamp_', 'NX300_TailLampClear_', 'NX300_ExhaustTip_',
]
for prefix in paired_prefixes:
    group = [obj for obj in root.objects if obj.name.startswith(prefix)]
    if len(group) > 1:
        bpy.ops.object.select_all(action='DESELECT')
        for obj in group:
            obj.select_set(True)
        bpy.context.view_layer.objects.active = group[0]
        bpy.ops.object.join()
        group[0].name = prefix.rstrip('_')

# Selection/export includes all named model parts only; keep lights/render setup out.
bpy.ops.object.select_all(action='DESELECT')
for obj in root.objects:
    obj.select_set(True)
bpy.context.view_layer.objects.active = body
bpy.ops.wm.save_as_mainfile(filepath=OUT + BLEND_NAME)
bpy.ops.export_scene.gltf(filepath=OUT + GLB_NAME, export_format='GLB',
                          use_selection=True, export_apply=True,
                          export_materials='EXPORT', export_image_format='AUTO',
                          export_cameras=False, export_lights=False)
