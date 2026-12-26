import bpy
from mathutils import Vector

path = '/Users/marlonliu/Desktop/Personal/CarPal/artifacts/milestone11-nx300-modeling/'
scene = bpy.context.scene
scene.render.engine = 'BLENDER_WORKBENCH'
scene.render.resolution_x = 1200
scene.render.resolution_y = 800
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = 'PNG'
scene.render.film_transparent = False
scene.display.shading.light = 'STUDIO'
scene.display.shading.color_type = 'MATERIAL'
scene.display.shading.show_shadows = True
scene.display.shading.show_cavity = True

def aim(obj, target):
    obj.rotation_euler = (Vector(target) - obj.location).to_track_quat('-Z','Y').to_euler()

bpy.ops.object.camera_add(location=(-5.2,-6.8,3.0))
camera = bpy.context.object
camera.name = 'PreviewCamera'
aim(camera, (0,0,.78))
camera.data.type='ORTHO'; camera.data.ortho_scale=6.6
scene.camera=camera

bpy.ops.mesh.primitive_plane_add(size=200, location=(0,0,-.015))
ground=bpy.context.object; ground.name='PreviewGround'
mat=bpy.data.materials.new('Preview floor'); mat.diffuse_color=(.025,.035,.05,1); mat.use_nodes=True
mat.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=(.025,.035,.05,1)
mat.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value=.75
ground.data.materials.append(mat)

scene.render.filepath=path+'blockout-front-three-quarter.png'
bpy.ops.render.render(write_still=True)
