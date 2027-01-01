"""Round trip the FBX and check the exact wire format consumed by Slice."""
from pathlib import Path
import bpy, base64, struct, bmesh
from mathutils import Vector
out=Path(__file__).resolve().parent
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=str(out/'Warehouse_Truck_A.fbx'))
obj,=[o for o in bpy.context.scene.objects if o.type=='MESH']
mesh=obj.data
print('FBX',obj.dimensions[:],len(mesh.loop_triangles))
assert max(abs(i-j) for i,j in zip(obj.dimensions,(8.96,22.22,9.99)))<.001
assert all(0<=c<=1 for q in mesh.uv_layers.active.data for c in q.uv)
bm=bmesh.new()
bm.from_mesh(mesh)
assert all(e.is_manifold and e.is_contiguous for e in bm.edges)
assert bm.calc_volume(signed=True)>0
stream=(out.parents[1]/'NightRaid/src/client/Truck94.luau').read_text()
raw=base64.b64decode(stream.split('"')[3],validate=True)
n,t,k=struct.unpack_from('<HHB',raw)
start=5+3*k
points=[Vector(p)/256 for p in struct.iter_unpack('<hhh',raw[start:start+6*n])]
first=start+6*n
assert len(raw)==first+t*22 and t==len(mesh.loop_triangles) and 3000<=t<=6000
for i in range(t):
    a,b,c,m,*shades=struct.unpack_from('<HHHBBBB',raw,first+i*10)
    assert m<k and all(0<s<=15 for s in shades)
    assert (points[b]-points[a]).cross(points[c]-points[a]).length>0
    u,v,x,y,r,s=struct.unpack_from('<6H',raw,first+10*t+12*i)
    assert (x-u)*(s-v)!=(y-v)*(r-u)
print('Verified',n,'vertices,',t,'triangles, closed components, quantized UV and position areas')
