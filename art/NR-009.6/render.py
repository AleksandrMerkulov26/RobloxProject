"""Blender -b art/NR-009.6/Shift.blend -P art/NR-009.6/render.py"""
import bpy
from pathlib import Path
from mathutils import Vector
from math import radians
out=Path(__file__).parent/'renders'
out.mkdir(exist_ok=True)
scene=bpy.context.scene
scene.render.engine='CYCLES'
scene.cycles.samples=6
scene.cycles.use_denoising=True
scene.render.resolution_x=1280
scene.render.resolution_y=800
scene.render.resolution_percentage=100
scene.world=bpy.data.worlds.new('Studio')
scene.world.color=(.42,.51,.68)
scene.view_settings.view_transform='AgX'
objects=list(scene.objects)
bpy.ops.object.camera_add()
cam=scene.camera=bpy.context.object
cam.data.type='ORTHO'
bpy.ops.mesh.primitive_plane_add(size=200)
ground=bpy.context.object
mat=bpy.data.materials.new('Background')
mat.diffuse_color=(.21,.29,.43,1)
ground.data.materials.append(mat)
def aim(o,target):
    o.rotation_euler=(Vector(target)-o.location).to_track_quat('-Z','Y').to_euler()
for pos,power,size in [((5,-7,11),1700,7),((-4,4,8),2100,6),((-7,-3,6),900,6)]:
    bpy.ops.object.light_add(type='AREA',location=pos)
    lamp=bpy.context.object
    lamp.data.energy=power
    lamp.data.shape='DISK'
    lamp.data.size=size
    aim(lamp,(0,0,1))
def render(name,layout,eye,target,width):
    for o in objects:
        o.hide_render=o.name not in layout
        if not o.hide_render:
            x,y,z,yaw=layout[o.name]
            o.location=(x,y,z)
            o.rotation_euler.z=radians(yaw)
    cam.location=eye
    aim(cam,target)
    cam.data.ortho_scale=width
    scene.render.filepath=str(out/(name+'.png'))
    bpy.ops.render.render(write_still=True)
render('Fork',{'Fork96':(0,0,0,0)},(12,-14,10),(0,-1.3,3.55),18)
render('Kit',{'Taser96':(-1.77,0,.57,-66),'Launcher96':(.07,0,.53,-66),
    'Hook96':(.88,.36,.53,-66),'Smoke96':(1.82,0,.45,10)},(1,-8,3.2),(0,0,.55),5.65)
