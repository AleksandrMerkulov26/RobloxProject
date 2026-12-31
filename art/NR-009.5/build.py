"""Run Blender -b --factory-startup -P art/NR-009.5/build.py -- python3.14"""
import bpy,bmesh,numpy as np,sys,struct,base64,json,subprocess
from mathutils import Vector as V,Matrix
from math import sin,cos,pi
from pathlib import Path
out=Path(__file__).parent.resolve()
client=out.parents[1]/'NightRaid/src/client'
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
# Tiles shared across the full kit, ordered bottom to top.
names='iron steel orange blue wood pine kraft paper rubber yellow warning label teal red lamp wrap'.split()
colors='303948 93A2AA E26A20 30608C 965C34 C7955D B78151 D7AF7B 202533 F5AD27 202533 E6E2CD 318483 C83B27 FFEECA A6C9CE'.split()
rgb=np.array([list(bytes.fromhex(c)) for c in colors])
rng=np.random.default_rng(95)
atlas=np.zeros((512,512,3))
y,x=np.mgrid[:128,:128]
for i,name in enumerate(names):
    grain=rng.normal(0,3,x.shape)
    shade=grain+4*np.sin(.08*y)+2*np.sin(.27*x)
    if name in ['wood','pine']:
        shade+=12*np.sin(.42*y+np.sin(.08*x)+.7*np.sin(.25*y)) + 6*np.cos(1.7*y)
    if name in ['kraft','paper']:
        shade+=np.where(abs(x-64)<9,20,0)-np.where((x%37)<2,9,0)
    if name in ['iron','blue','steel','orange','teal','red']:
        shade+=np.where(grain>7,28,0)+rng.normal(0,2,(128,1))
    if name=='rubber':shade-=np.where(x%12<4,12,0)
    if name=='wrap':shade+=np.where(y%16<3,30,0)+np.sin(y*.18+x*.065)*14
    tile=rgb[i]+shade[:,:,None]
    if name=='warning':tile[(x+y)%48<24]=rgb[9]
    if name=='label':
        tile[(x>15)&(x<110)&(y>43)&(y<98)&((x%7<3)|(x%13<3))]=rgb[0]
        tile[(x>14)&(x<94)&(y<32)&(y>23)]=rgb[0]
    tile[(x<5)|(x>122)|(y<5)|(y>122)]*=.78
    atlas[i//4*128:i//4*128+128,i%4*128:i%4*128+128]=tile
rgba=np.dstack((np.clip(np.round(atlas/8)*8,0,255),np.full((512,512),255))).astype('uint8')
im=bpy.data.images.new('Depot',512,512,alpha=False)
im.pixels.foreach_set((rgba.astype('f')/255).ravel())
im.filepath_raw=str(out/'Depot.png')
im.file_format='PNG'
im.save()
mat=bpy.data.materials.new('Depot')
mat.use_nodes=True
tex=mat.node_tree.nodes.new('ShaderNodeTexImage')
tex.image=im
mat.node_tree.links.new(tex.outputs[0],mat.node_tree.nodes.get('Principled BSDF').inputs[0])
def pack(data):
    zipped=subprocess.run([sys.argv[-1],'-c','from compression import zstd; import sys; d=sys.stdin.buffer.read();p=zstd.compress(d,level=16);assert zstd.decompress(p)==d;sys.stdout.buffer.write(p)'],input=data,capture_output=True,check=True).stdout
    return base64.b64encode(zipped).decode()
(client/'EnvAtlas95.luau').write_text('return "'+pack(rgba[::-1].tobytes())+'"\n')
def start():
    global bm
    bm=bmesh.new()
def part(pos,size,c,r=0,rot=None,cylinder=False):
    m=Matrix.Translation(V(pos))@(rot or Matrix.Identity(4))@Matrix.Diagonal(V((*size,1)))
    if cylinder:
        vs=bmesh.ops.create_cone(bm,cap_ends=True,segments=12,radius1=.5,radius2=.5,depth=1,matrix=m)['verts']
    else:vs=bmesh.ops.create_cube(bm,size=1,matrix=m)['verts']
    edges=set(e for v in vs for e in v.link_edges)
    for f in {f for v in vs for f in v.link_faces}:f.material_index=names.index(c)
    if r:
        for f in bmesh.ops.bevel(bm,geom=list(edges),offset=r,segments=1,affect='EDGES',clamp_overlap=True)['faces']:f.material_index=names.index(c)
def box(x,y,z,w,d,h,c,r=0):part((x,y,z),(w,d,h),c,r)
def tube(a,b,w,c,round=True):
    delta=V(b)-V(a)
    part((V(a)+V(b))/2,(w,w,delta.length),c,0,delta.to_track_quat('Z','Y').to_matrix().to_4x4(),round)
def wheel(x,y,z,r):
    tube((x-.1,y,z),(x+.1,y,z),r*2,'rubber')
    tube((x-.12,y,z),(x+.12,y,z),r,'steel')
def pallet(c):
    for x in [-1.7,0,1.7]:
        box(x,0,.08,.44,3,.16,c)
        for y in [-1.25,0,1.25]:box(x,y,.28,.4,.42,.25,c)
    for i in range(7):box(0,i*.43-1.29,.48,4,.37,.15,c,.025)
def carton(x,y,z,w,d,h,c):
    box(x,y,z+h/2,w,d,h,c,.045)
    box(x,y,z+h,.19,d,.018,'paper')
    box(x,y-d/2,z+h*.56,w*.4,.04,h*.37,'label')
    box(x+w/2,y,z+h*.53,.04,d*.49,h*.38,'label')
inventory={}
entries=[]
def finish(name):
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    mesh=bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj=bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.objects.active=obj
    obj.select_set(True)
    uv=mesh.uv_layers.new()
    for f in mesh.polygons:
        u=f.normal.orthogonal().normalized()
        v=f.normal.cross(u)
        pts=np.array([(mesh.vertices[i].co.dot(u),mesh.vertices[i].co.dot(v)) for i in f.vertices])
        local=(pts-pts.min(0))/np.maximum(np.ptp(pts,axis=0),.0001)
        k=f.material_index
        for i,p in zip(f.loop_indices,local):uv.data[i].uv=(np.array([k%4,k//4])*128+3+121*p)/512
    tris=mesh.loop_triangles
    data=bytearray(struct.pack('<HHB',len(mesh.vertices),len(tris),len(names)))
    data.extend(rgb.astype('uint8').tobytes())
    for p in mesh.vertices:
        x,y,z=p.co
        data.extend(struct.pack('<hhh',round(256*x),round(256*z),round(-256*y)))
    for f in tris:
        assert f.area>0
        data.extend(struct.pack('<HHHBBBB',*f.vertices,f.material_index,14,14,14))
    for f in tris:
        for i in f.loops:
            u,v=uv.data[i].uv
            data.extend(struct.pack('<HH',round(u*65535),round((1-v)*65535)))
    inventory[name]=[len(tris),[round(a,3) for a in obj.dimensions]]
    entries.append('    '+name+'={"SmoothPlastic","'+pack(data)+'"},')
    for f in mesh.polygons:f.material_index=0
    mesh.materials.append(mat)
    bpy.ops.export_scene.fbx(filepath=str(out/(name+'.fbx')),use_selection=True,path_mode='STRIP',bake_anim=False,axis_forward='-Z',axis_up='Y')
    obj.select_set(False)
    obj.location=((len(entries)-1)%6*14,(len(entries)-1)//6*16,0)
for name,h in [('RackLow',12),('RackMedium',15),('RackTall',18),('RackPartial',18),('RackEmpty',15),('RackWorn',12)]:
    start()
    for s in [-1,1]:
        for y0 in [-5.64,5.64]:
            box(s*3.59,y0,h/2,.72,.72,h,'blue',.07)
            box(s*3.59,y0,.75,.82,.82,1.5,'warning',.06)
            box(s*3.59,y0,.09,.92,.92,.18,'iron')
            for j in range(1,4):
                box(s*3.98,y0,j*h/3-.54,.08,.43,.33,'steel')
        for j in range(3):
            z=h*j/3
            tube((s*3.6,-5.5,z+.4),(s*3.6,5.5,z+h/3-.4),.15,'steel',False)
            box(s*3.74,0,z+h/3-.08,.45,11.3,.52,'orange',.035)
            box(s*3.99,0,z+h/3-.08,.08,1.77,.42,'label')
            box(0,s*5.61,z+h/3-.08,7.05,.44,.51,'orange')
    for j in range(1,4):
        for x0 in [-2,0,2]:box(x0,0,j*h/3,1.9,10.96,.21,'steel')
    if name=='RackPartial':carton(0,0,6.12,4,5,2.4,'kraft')
    if name=='RackWorn':tube((4,-5.5,1.4),(4,.4,.45),.23,'orange',False)
    finish(name)
for name,c in [('PalletWood','pine'),('PalletPlastic','blue')]:
    start()
    pallet(c)
    finish(name)
for name,w,d,h in [('BoxSmall',1.8,1.4,1.3),('BoxMedium',2.4,1.7,2),('BoxLarge',3.3,2.2,2.6)]:
    start()
    carton(0,0,0,w,d,h,'kraft')
    finish(name)
for name,c in [('Crate','wood'),('Reinforced','pine'),('Wrapped','wrap'),('Case','teal')]:
    start()
    box(0,0,1.52,4,3,3,c,.12)
    for s in [-1,1]:
        for x0 in [-1.73,1.73]:
            box(x0,s*1.5,1.52,.32,.16,3,'pine' if name=='Crate' else 'iron')
        for z in [.21,2.82]:box(0,s*1.5,z,4.1,.19,.3,'steel' if name!='Crate' else 'pine')
        if name in ['Crate','Reinforced']:tube((-1.5,s*1.56,.36),(1.5,s*1.56,2.68),.2,'pine',False)
        if name=='Case':box(0,s*1.62,2.1,1.28,.22,.21,'rubber')
        for z in [.21,2.82]:box(s*2,0,z,.18,3,.29,'iron' if name=='Case' else 'wood')
    box(.82,-1.62,1.5,.9,.09,.67,'label')
    finish(name)
start()
tube((0,0,.04),(0,0,3),2,'blue')
for z in [.09,.82,2.18,2.96]:tube((0,0,z-.06),(0,0,z+.06),2.1,'iron')
box(0,-1,1.53,.81,.05,.69,'warning')
tube((.54,0,3),(.54,0,3.13),.24,'steel')
finish('Drum')
start()
for s in [-1,1]:
    box(s*.87,0,.32,.6,5.7,.35,'yellow',.08)
    wheel(s*.87,-2.33,.24,.24)
    wheel(s*.45,2.4,.4,.4)
    tube((0,2.52,3.22),(s*.62,2.67,3.87),.14,'rubber')
box(0,2.15,.85,2.64,.77,1.14,'orange',.1)
tube((0,2.22,1.18),(0,2.52,3.22),.18,'steel')
tube((-.66,2.67,3.87),(.66,2.67,3.87),.18,'rubber')
finish('Jack')
start()
box(0,0,3,4,1.3,6,'steel',.1)
for s in [-1,1]:
    box(s*.96,-.66,3,1.84,.12,5.7,'blue',.055)
    box(s*.18,-.79,3,.12,.19,.76,'iron')
    for j in range(5):box(s*.96,-.76,.7+j*.19,1.25,.1,.085,'iron')
box(-.99,-.75,4.52,1.21,.12,.76,'warning')
finish('Panel')
start()
box(0,0,.29,8,4,.58,'iron',.08)
box(.6,0,2.35,6.49,3.6,3.6,'teal',.16)
for j in range(9):box(2.4,-1.84,1.07+j*.3,2.1,.19,.12,'iron')
for x0 in [-3.6,-1.4,.95,3.66]:box(x0,0,2.4,.18,3.88,3.8,'iron')
tube((-3.25,0,.56),(-3.25,0,4.91),.54,'steel')
box(-.1,-1.88,2.6,1.63,.19,1.58,'iron')
for x0 in [-.46,.21]:box(x0,-2.03,2.95,.49,.12,.41,'lamp')
box(0,-2.04,1.1,1.72,.13,.43,'warning')
finish('Generator')
start()
tube((-2.42,0,1.34),(2.42,0,1.34),2.22,'red')
for s in [-1,1]:
    tube((s*2.35,0,1.34),(s*2.58,0,1.34),1.83,'iron')
    wheel(s*1.94,0,.47,.47)
box(0,0,2.88,2.83,1.5,1.02,'iron',.14)
for i in range(6):box(i*.27-.75,0,3.48,.13,1.4,.43,'steel')
tube((1,-.77,3),(1,-1,3),.65,'lamp')
finish('Compressor')
for name in ['Cart','Repair']:
    start()
    w=4 if name=='Cart' else 8
    for s in [-1,1]:
        for y0 in [-1.22,1.22]:
            box(s*(w/2-.23),y0,1.82,.33,.31,3,'iron')
            if name=='Cart':wheel(s*1.8,y0,.31,.31)
        box(0,0,1.9+s*1.46,w,3,.26,'pine' if name=='Repair' else 'steel',.07)
    for j in range(4):
        box(-w/2+2,0,.93+j*.64,3.47,2.73,.58,'red',.055)
        box(-w/2+2,-1.43,1+j*.64,2.45,.16,.11,'steel')
    if name=='Repair':
        box(0,1.45,5.08,8,.21,3.55,'blue')
        for i in range(8):
            box(i*.84-3,1.25,5.55,.18,.18,.98+i%3*.45,'steel')
            box(i*.84-3,1.25,4.78,.26,.23,.47,'orange')
        box(0,1,6.8,8,1,.21,'lamp')
    finish(name)
start()
tube((0,0,.06),(0,0,2.26),1,'red')
tube((0,0,2.26),(0,0,2.48),.73,'red')
tube((0,0,2.48),(0,0,2.8),.22,'steel')
box(.13,0,2.83,.93,.27,.15,'iron')
tube((0,0,2.7),(-.56,0,2.5),.11,'rubber')
tube((-.56,0,2.5),(-.56,0,.98),.13,'rubber')
box(0,-.5,1.42,.52,.06,.86,'label')
finish('Canister')
start()
for j in range(14):
    y0=j*24/14
    z=(j+1)*12.5/14
    box(0,y0,z,7,1.71,.16,'steel')
    box(0,y0-.83,z,.07+6.9,.13,.2,'yellow')
for s in [-1,1]:
    tube((s*3.35,-.84,0),(s*3.35,23.2,12.5),.32,'iron',False)
finish('Stairs')
start()
for x0 in [-5,0,5]:box(x0,0,1.65,.21,.23,3.3,'iron')
for z in [1.32,3.2]:tube((-5,0,z),(5,0,z),.22,'yellow')
box(0,0,.22,10,.16,.44,'warning')
finish('Rail')
start()
for s in [-1,1]:box(0,s*.71,9,1.61,.21,18,'blue')
box(0,0,9,.31,1.43,18,'steel')
box(0,0,1.5,1.85,1.85,3,'warning',.14)
box(0,0,.15,2,2,.29,'iron')
finish('Pylon')
for name in ['Duct','Cable']:
    start()
    if name=='Duct':box(0,0,0,12,2,2,'steel',.21)
    else:
        for i in range(5):tube((-6,i*.32-.64,0),(6,i*.32-.64,0),.26,'orange' if i==0 else 'rubber')
    for x0 in [-5.8,-2,2,5.8]:
        box(x0,0,0,.18,2.09,2.09 if name=='Duct' else .42,'iron')
        for s in [-1,1]:box(x0,s*.91,1.77,.12,.11,3.5,'steel')
    finish(name)
start()
box(0,0,.38,5,2,.52,'iron',.11)
for y0 in [-.53,0,.53]:box(0,y0,.09,4.54,.36,.15,'lamp')
for s in [-1,1]:tube((s*2,0,.55),(0,0,3.84),.11,'steel')
finish('Pendant')
start()
for i in range(9):
    box(0,0,i*1.43+.75,18,.48,1.39,'blue',.07)
    for x0 in [-6,-2,2,6]:box(x0,-.26,i*1.43+.75,3.56,.14,.83,'steel' if i==5 else 'iron')
for s in [-1,1]:box(s*9,0,6.5,.4,.79,13,'steel')
box(0,-.46,.27,18,.45,.54,'warning')
finish('Gate')
start()
for x0 in [-3,3]:
    box(x0,0,1.12,.62,.75,2.24,'yellow',.12)
    box(x0,0,.14,1.09,1,.26,'iron')
box(0,0,1.4,7,.55,.68,'warning',.12)
finish('Barrier')
im.pack()
bpy.ops.wm.save_as_mainfile(filepath=str(out/'Depot.blend'),compress=True)
(out/'inventory.json').write_text(json.dumps(dict(tiles=names,models=inventory),indent=2))
(client/'Env95.luau').write_text('-- Generated by art/NR-009.5/build.py\nreturn {\n'+'\n'.join(entries)+'\n}\n')
print('KIT',len(inventory),sum(v[0] for v in inventory.values()))
