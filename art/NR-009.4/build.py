"""Blender 5.3, from repo root. Coordinates in studs, nose +Z in game."""
import bpy, bmesh, numpy as np, math, struct, base64, json
from pathlib import Path
from mathutils import Vector as V
from math import sin,cos,pi
out=Path(__file__).resolve().parent
bpy.ops.wm.read_factory_settings(use_empty=True)
colors=dict(paint='FC7017',van='E5E5EC',trim='363C50',steel='A4ABBC',black='151C2B',
            rubber='242432',glass='196598',lamp='FFF5D9',amber='FFB21B',red='DC2537',logo='192B49',rim='CAD0DA')
names=list(colors)
rgb=np.array([list(bytes.fromhex(c)) for c in colors.values()])
bm=bmesh.new()
def solid(points,faces,c,r=0):
    vs=[bm.verts.new(p) for p in points]
    for f in faces:
        bm.faces.new([vs[i] for i in f]).material_index=names.index(c)
    if r:
        result=bmesh.ops.bevel(bm,geom=list({e for v in vs for e in v.link_edges}),offset=r,segments=1,affect='EDGES',clamp_overlap=True)
        for face in result['faces']: face.material_index=names.index(c)
def prism(poly,a,b,c,axis=0,r=0):
    n=len(poly)
    def pt(x,y,z):
        return [(z,x,y),(x,z,y),(x,y,z)][axis]
    solid([pt(x,y,z) for z in (a,b) for x,y in poly],
          [list(range(n)),list(range(n,2*n))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)],c,r)
def box(x,y,z,w,d,h,c,r=0):
    prism([(y+i*d/2,z+j*h/2) for i,j in [(-1,-1),(1,-1),(1,1),(-1,1)]],x-w/2,x+w/2,c,r=r)
def disk(x,y,z,d,r,c,n=12):
    prism([(y+r*sin(2*pi*i/n),z+r*cos(2*pi*i/n)) for i in range(n)],x-d/2,x+d/2,c)
def bar(x,a,b,t,c):
    y,z=a
    v,w=b
    k=t/2/math.hypot(v-y,w-z)
    dy,dz=(z-w)*k,(v-y)*k
    prism([(y+dy,z+dz),(v+dy,w+dz),(v-dy,w-dz),(y-dy,z-dz)],x-t/2,x+t/2,c)
# Ladder frame and insulated box
box(0,0,2.1,5.75,21,1.05,'black')
box(0,3.2,6.32,8.15,15.2,7.1,'van',.1)
for z in [2.83,9.84]:
    box(0,3.2,z,8.34,15.45,.24,'steel',.045)
for y in [-3.6,0,3.6,7.2,10.05]:
    box(0,y,9.924,7.94,.11,.132,'rim')
box(0,-5.45,9.05,5.2,2.32,1.63,'van',.22)
box(0,-6.62,9.05,4.27,.1,.96,'black')
for z in [8.78,9.05,9.32]:
    box(0,-6.7,z,4.24,.09,.08,'steel')
for x in [-1,1]:
    box(x,-6.7,9.05,.08,.08,.96,'trim')
# Bonnet, raked screen, split grille
box(0,-6.24,3.64,7.48,3.45,2.16,'paint',.13)
prism([(-10.68,2.58),(-10.68,4.56),(-7.74,5.08),(-7.74,2.58)],-3.59,3.59,'paint',r=.12)
cab=[(-8.18,4.44),(-7.46,7.88),(-4.58,7.88),(-4.58,4.44)]
prism(cab,-3.71,3.71,'paint',r=.12)
box(0,-6.08,7.96,7.55,3.22,.37,'paint',.13)
for x in [-2.25,-.75,.75,2.25]:
    box(x,-7.31,8.25,.62,.47,.25,'amber',.055)
for w,y,c in [(2.25,-10.73,'steel'),(2.04,-10.85,'black')]:
    prism([(-w,4.32),(w,4.32),(w*.8,2.55),(-w*.8,2.55)],y,y+.15,c,1)
for i in range(3):
    box(0,-10.91,2.79+i*.49,3.46+i*.21,.13,.14,'steel')
box(0,-10.59,1.89,7.84,.96,1.32,'trim',.14)
prism([(-1.59,2.24),(1.59,2.24),(1.34,1.61),(-1.34,1.61)],-11.11,-11.08,'black',1)
for s in [-1,1]:
    X=lambda a:s*a
    def side(x,y,z,w,d,h,c,r=0): box(s*x,y,z,w,d,h,c,r)
    for x,w,c in [(1.74,3.38,'black'),(1.74,3.06,'glass')]:
        u=.06 if c=='glass' else 0
        prism([(-8.12-u,5.02+u),(-7.58-u,7.63-u),(-7.4,7.63-u),(-7.94,5.02+u)],X(x-w/2),X(x+w/2),c)
    side(1.8,-8.22,5.11,2.18,.13,.12,'black')
    prism([(s*.81,4.66),(s*.98,4.66),(s*1.72,5.09),(s*1.51,5.09)],-8.36,-8.22,'trim',1)
    for x,u,c in [(3.72,0,'black'),(3.76,.14,'glass')]:
        prism([(-7.89+u,5.05+u),(-7.36+u,7.56-u),(-4.91-u,7.56-u),(-4.91-u,5.05+u)],s*(x-.08),s*x,c)
    side(3.77,-4.88,3.85,.09,.07,2.41,'trim')
    side(3.82,-5.27,4.56,.18,.55,.16,'black')
    for z in [5.51,7.34]:
        side(3.97,-7.66,z,.66,.17,.14,'trim')
    side(4.21,-7.66,6.43,.54,.67,1.88,'black',.1)
    side(4.21,-7.31,6.43,.4,.06,1.55,'steel')
    for y,z,d,h in [(-6.9,4.08,.12,.68),(-6.36,4.08,.12,.68),(-6.63,4.48,.66,.12),(-6.63,3.68,.66,.12),(-5.89,4.48,.63,.12)]:
        side(3.765,y if s==1 else -12.45-y,z,.07,d,h,'lamp')
    bar(X(3.78),(-5.6 if s==1 else -6.85,4.48),(-5.99 if s==1 else -6.46,3.64),.106,'lamp')
    for x,y,z,w,h,c in [(2.9,-10.68,3.43,1.27,1.26,'trim'),(2.71,-10.81,3.39,.7,.81,'lamp'),(3.28,-10.81,3.63,.32,.41,'amber'),(3.28,-10.81,3.14,.32,.42,'amber'),(2.79,-11.025,1.91,1.16,.65,'black'),(2.79,-11.04,1.91,.86,.37,'lamp')]:
        side(x,y,z,w,.14,h,c)
    for z in [1.32,1.94]:
        side(3.43,-5.53,z,1.29,1.62,.21,'steel')
    side(3.4,-1.89,1.75,1.28,4.4,1.76,'trim',.16)
    for y in [-3.35,-.43]:
        side(3.43,y,1.75,1.34,.19,1.81,'steel')
    for y in [-8.35,4.02,7.83]:
        disk(X(3.55),y,1.5,1.19,1.5,'rubber',16)
        disk(X(4.14),y,1.5,.15,.94,'steel')
        disk(X(4.22),y,1.5,.09,.69,'trim')
        disk(X(4.29),y,1.5,.14,.42,'steel',8)
        for i in range(6):
            a=i*pi/3
            disk(X(4.29),y+.56*sin(a),1.5+.56*cos(a),.09,.098,'rim',5)
        arch=[(-1.85,1.69),(-1.56,2.67),(-.95,3.32),(.95,3.32),(1.56,2.67),(1.85,1.69)]
        prism([(y+a,b) for a,b in arch]+[(y+a*.91,b-.21) for a,b in reversed(arch)],X(3.79),X(4.36),'trim')
        side(3.59,y+1.79,1.17,1.32,.13,1.41,'black')

    for y in [-4.33,10.73]:
        side(4.09,y,6.35,.17,.23,7.02,'steel')
        for z in [3.28,9.49]:
            side(4.2,y,z,.11,.44,.28,'amber')
    for y in [-1,2.1,5.2,8.3]:
        side(4.078,y,6.32,.014,.025,6.72,'steel')
    for z in [4.16,4.87]:
        prism([(-3.85,z),(-3.48,z+.53),(10.42,z+.53),(10.42,z)],X(4.09),X(4.118),'paint')
    logo=[(-.9,5.81),(1.88,8.35),(2.76,7.49),(4.43,8.99),(6.86,5.81),(2.84,5.81),(4.38,7.38),(5.38,6.91),(4.39,8.1),(2.75,6.43),(1.91,7.22)]
    prism(logo,X(4.09),X(4.12),'logo')
    for i in range(10):
        side(4.18,-3.72+i*1.52,2.84,.045,.78,.19,'red' if i%2 else 'lamp')
    side(2.01,10.91,6.34,3.94,.18,6.72,'van')
    side(.047,11,6.34,.08,.08,6.68,'black')
    for z in [3.86,6.38,8.94]:
        side(3.63,11.02,z,.82,.16,.24,'trim')
        side(3.91,11.03,z,.19,.16,.41,'steel')
        side(1.37,11.018,z,.34,.15,.22,'trim')
    side(1.37,11.05,6.35,.122,.12,6.51,'steel')
    side(1.83,11.045,4.21,1.04,.13,.18,'black')
    side(3.15,10.55,2.17,1.82,.76,.76,'trim')
    for x,c in [(2.63,'lamp'),(3.14,'red'),(3.65,'amber')]:
        side(x,10.99,2.17,.44,.14,.45,c)
    side(2.65,10.28,1.54,.21,.23,1.48,'trim')
box(0,10.34,.86,7.84,.44,.34,'steel')
assert all(e.is_manifold for e in bm.edges)
bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
name='Warehouse_Truck_A'
mesh=bpy.data.meshes.new(name)
bm.to_mesh(mesh)
bm.free()
obj=bpy.data.objects.new(name,mesh)
bpy.context.collection.objects.link(obj)
obj.select_set(True)
bpy.context.view_layer.objects.active=obj
assert max(abs(i-j) for i,j in zip(obj.dimensions,(8.96,22.22,9.99)))<.001
# Each face gets an independent planar chart. Two pixels of bleed on each edge.
charts=[]
for p in mesh.polygons:
    pts=np.array([mesh.vertices[v].co[:] for v in p.vertices])
    axis=np.eye(3)[np.argmin(np.abs(p.normal))]
    u=np.cross(axis,p.normal[:])
    u/=np.linalg.norm(u)
    uv=pts@np.stack([u,np.cross(p.normal[:],u)]).T
    if np.ptp(uv[:,0])<np.ptp(uv[:,1]): uv=uv[:,::-1]*[1,-1]
    charts.append((p,uv-uv.min(0),pts))
charts.sort(key=lambda t:-t[1][:,1].max())
for density in range(32,0,-1):
    x=y=row=0
    slots=[]
    for p,uv,pts in charts:
        w,h=np.ceil(uv.max(0)*density).astype(int)+6
        if x+w>1024: x,y,row=0,y+row,0
        slots.append((x,y,w,h))
        row=max(row,h)
        x+=w
    if y+row<=1024: break
atlas=np.zeros((1024,1024,3))
guide=np.zeros_like(atlas)
layer=mesh.uv_layers.new(name='Atlas')
rng=np.random.default_rng(94)
for (p,uv,pts),(x,y,w,h) in zip(charts,slots):
    coords=uv*density+2.5
    for i,q,r in zip(p.loop_indices,coords,np.roll(coords,1,axis=0)):
        layer.data[i].uv=(q+[x,y])/1024
        a,b=np.linspace(q,r,2+int(np.linalg.norm(q-r)*2)).astype(int).T
        guide[y+b,x+a]=[244,155,60]
    yy,xx=np.mgrid[:h,:w]
    z=pts[0,2]+(xx-coords[0,0])*np.linalg.lstsq(coords-coords[0],pts[:,2]-pts[0,2],rcond=None)[0][0]+(yy-coords[0,1])*np.linalg.lstsq(coords-coords[0],pts[:,2]-pts[0,2],rcond=None)[0][1]
    edge=np.minimum.reduce([xx,yy,w-1-xx,h-1-yy])
    grain=rng.normal(0,1.9,(h,w))
    dirt=np.clip((3.9-z)/3,0,1)*(12+6*np.sin(xx*.31)+grain*3)
    tint=grain+4*np.sin(xx*.052+yy*.013)+np.where(edge<4,-13,0)-dirt
    c=names[p.material_index]
    if c=='glass':
        tint+=np.where(((xx+yy*.72)%52)<15,53,0)+yy/h*23
    if c=='rubber':
        tint+=np.where(xx%6<2,-8,0)
    tile=rgb[p.material_index]+tint[:,:,None]
    if c in ['paint','trim','van']:
        tile[(edge<=4)&(grain>4.6)]=[146,147,153]
    atlas[y:y+h,x:x+w]=tile
def image(title,arr):
    im=bpy.data.images.new(title,1024,1024,alpha=False)
    col=np.clip(arr/255,0,1)
    im.pixels.foreach_set(np.dstack((col,np.ones((1024,1024)))).astype('f').ravel())
    im.filepath_raw=str(out/(title+'.png'))
    im.file_format='PNG'
    im.save()
    return im
# Quantize the runtime tint to keep compressed Luau source small.
import subprocess,sys
rgba=np.dstack((np.clip(np.round(atlas/12)*12,0,255),np.full((1024,1024),255))).astype('uint8')
packed=subprocess.run([sys.argv[sys.argv.index('--')+1],'-c',
    'import sys;from compression import zstd;d=sys.stdin.buffer.read();p=zstd.compress(d,level=17);assert zstd.decompress(p)==d;sys.stdout.buffer.write(p)'],
    input=rgba[::-1].tobytes(),capture_output=True,check=True).stdout
print('ZSTD',len(packed))
(out.parents[1]/'NightRaid/src/client/TruckAtlas.luau').write_text('return "'+base64.b64encode(packed).decode()+'"\n')
image('UV',guide)
tex=image('Color',atlas)
# Portable client stream. Blender (x,y,z) -> Roblox (x,z,-y).
mesh.calc_loop_triangles()
faces=mesh.loop_triangles
data=bytearray(struct.pack('<HHB',len(mesh.vertices),len(faces),len(names)))
data.extend(rgb.astype('uint8').tobytes())
for v in mesh.vertices:
    x,y,z=v.co
    data.extend(struct.pack('<hhh',round(x*256),round(z*256),round(-y*256)))
for f in faces:
    assert f.area>1e-7
    data.extend(struct.pack('<HHHBBBB',*f.vertices,f.material_index,15,15,15))
for f in faces:
    for i in f.loops:
        u,v=layer.data[i].uv
        data.extend(struct.pack('<HH',round(u*65535),round((1-v)*65535)))
target=out.parents[1]/'NightRaid/src/client/Truck94.luau'
target.write_text('-- Generated by art/NR-009.4/build.py\nreturn {"SmoothPlastic","'+base64.b64encode(data).decode()+'"}\n')
print('TRUCK',len(faces),density,len(data))
(out/'materials.json').write_text(json.dumps(dict(colors=colors,triangles=len(faces),pixelsPerStud=density,charts=len(charts)),indent=2))
for p in mesh.polygons: p.material_index=0
mat=bpy.data.materials.new('Frostline')
mat.use_nodes=True
mesh.materials.append(mat)
nodes=mat.node_tree.nodes
node=nodes.new('ShaderNodeTexImage')
node.image=tex
shader=nodes.get('Principled BSDF')
mat.node_tree.links.new(node.outputs[0],shader.inputs[0])
shader.inputs['Roughness'].default_value=.51
bpy.ops.export_scene.fbx(filepath=str(out/(name+'.fbx')),use_selection=True,axis_forward='-Z',axis_up='Y',path_mode='STRIP',bake_anim=False)
tex.pack()
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(out/(name+'.blend')),compress=True)

scene=bpy.context.scene
scene.render.engine='CYCLES'
scene.cycles.samples=6
scene.cycles.use_denoising=True
scene.render.resolution_x=830
scene.render.resolution_y=550
scene.render.resolution_percentage=100
scene.world=bpy.data.worlds.new('Overcast')
scene.world.use_nodes=True
scene.world.node_tree.nodes['Background'].inputs[0].default_value=(.82,.9,1,1)
scene.view_settings.view_transform='Khronos PBR Neutral'
bpy.ops.mesh.primitive_plane_add(size=300,location=(0,0,-.01))
floor=bpy.data.materials.new('Slate')
floor.diffuse_color=(.37,.46,.63,1)
bpy.context.object.data.materials.append(floor)
for pos,power in [((6,-14,23),3200),((-9,9,16),2200)]:
    bpy.ops.object.light_add(type='AREA',location=pos)
    lamp=bpy.context.object
    lamp.data.energy=power
    lamp.data.size=12
    lamp.rotation_euler=(V((0,0,4))-lamp.location).to_track_quat('-Z','Y').to_euler()
bpy.ops.object.camera_add()
cam=scene.camera=bpy.context.object
cam.data.lens=53
for title,pos in [('Front',(23,-31,11)),('Rear',(-25,30,14)),('Deck',(17,17,34))]:
    cam.location=pos
    cam.data.lens=44 if title=='Deck' else 53
    cam.rotation_euler=(V((0,0,4.7))-cam.location).to_track_quat('-Z','Y').to_euler()
    scene.render.filepath=str(out/(title+'.png'))
    bpy.ops.render.render(write_still=True)
