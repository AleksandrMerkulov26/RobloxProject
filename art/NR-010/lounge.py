"""Build the NR-010 lounge in an empty Blender scene. Pass -- /path/to/output.blend."""
import sys
import bpy

if not bpy.app.background or bpy.data.filepath or "--" not in sys.argv:
    raise RuntimeError("Run blender -b --factory-startup -P lounge.py -- lounge.blend")
bpy.ops.wm.read_factory_settings(use_empty=True)
palette = {}

def block(name, pos, size, rgb, radius=.04):
    x, y, z = pos
    w, h, d = size
    bpy.ops.mesh.primitive_cube_add(size=1, location=(x, -z, y))
    obj = bpy.context.object
    obj.name = name
    obj.dimensions = (w, d, h)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if rgb not in palette:
        mat = bpy.data.materials.new(name)
        mat.diffuse_color = tuple((v / 255)**2.2 for v in rgb) + (1,)
        palette[rgb] = mat
    obj.data.materials.append(palette[rgb])
    bevel = obj.modifiers.new("Edge", "BEVEL")
    bevel.width = radius
    bevel.segments = 2
    bpy.ops.object.modifier_apply(modifier=bevel.name)
    assert not obj.data.validate()

hide = (102, 65, 48)
iron = (25, 29, 36)
block("Sofa", (0, 3.2, 0), (10, 2.5, 4), (45, 30, 25))
block("Table", (0, 2.9, -5), (6, 1.8, 3), (60, 45, 35))
for x in (-3, 0, 3):
    block("Cushion", (x, 4.65, -.4), (2.92, .42, 3.1), hide, .14)
    block("Backrest", (x, 5.52, 1.58), (2.92, 2.25, .8), hide, .14)
for side in (-1, 1):
    block("Armrest", (side*4.75, 4.99, 0), (.52, 1.15, 3.95), hide, .1)
    block("TableBand", (side*2.55, 3.3, -5), (.28, 1.15, 3.08), iron)
block("TableTop", (0, 3.97, -5), (6.18, .2, 3.18), (137, 95, 62))
block("FieldRadio", (1.6, 4.51, -4.55), (1.6, .88, .7), (83, 94, 108))
block("Tuner", (1.86, 4.63, -4.92), (.65, .12, .06), (100, 205, 145), .01)
block("Antenna", (1, 5.5, -4.5), (.06, 1.1, .06), iron, .01)
assert len(bpy.context.scene.objects) == 16
bpy.ops.wm.save_as_mainfile(filepath=sys.argv[sys.argv.index("--")+1])
