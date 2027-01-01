"""Blender background build. Coordinates below are in Roblox studs (+Y up, +Z toward viewer)."""
from pathlib import Path
import math, struct, base64, random, sys
import bpy, bmesh
from mathutils import Vector


base = Path(__file__).resolve().parent
output = base.parents[1] / "NightRaid/src/client/SliceGeometry.luau"
random.seed(409)
bpy.ops.wm.read_factory_settings(use_empty=True)
V = Vector
pi = math.pi
black, dark, iron, steel, silver = "111720", "202734", "394557", "718199", "C4CDCF"
blue, navy, orange, gold, red = "31598C", "203656", "ED721C", "FFBB43", "B53124"
wood, tan, kraft, ivory = "915833", "D39453", "B27849", "E7D5B4"
palette = {}
b = bmesh.new()
def mat(c):
    if c not in palette:
        m=bpy.data.materials.get(c) or bpy.data.materials.new(c)
        m.diffuse_color=tuple((x/255)**2.2 for x in bytes.fromhex(c))+(1,)
        palette[c]=m
    return list(palette).index(c)

def shape(points,faces,c,bevel=0):
    verts=[b.verts.new((x,-z,y)) for x,y,z in points]
    idx=mat(c)
    for indices in faces:
        f=b.faces.new([verts[j] for j in indices])
        f.material_index=idx
    if bevel:
        b.edges.index_update()
        edges=sorted({e for v in verts for e in v.link_edges},key=lambda edge:edge.index)
        bmesh.ops.bevel(b,geom=verts+edges,offset=bevel,segments=1,affect='EDGES',material=idx)

def box(x,y,z,w,h,d,c,r=0,angle=0):
    pts=[]
    for i in range(8):
        u=(i%2-.5)*w
        v=((i//2)%2-.5)*h
        pts.append((x+u*math.cos(angle)-v*math.sin(angle),y+u*math.sin(angle)+v*math.cos(angle),z+(i//4-.5)*d))
    shape(pts,[(0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)],c,r)

def rod(start,end,r,c,n=10,r2=None):
    a,d=V(start),V(end)
    axis=(d-a).normalized()
    u=axis.orthogonal().normalized()
    v=axis.cross(u)
    rings=[a+(u*math.cos(i*2*pi/n)+v*math.sin(i*2*pi/n))*r for i in range(n)]
    points=rings+[d+(p-a)*((r2 if r2 is not None else r)/r) for p in rings]
    shape(points,[list(range(n)),list(range(n,2*n))]+[(i,(i+1)%n,n+(i+1)%n,n+i) for i in range(n)],c)
def pipe(points,r,c,n=8):
    for a,d in zip(points,points[1:]): rod(a,d,r,c,n)
def disc(x,y,z,r,d,c,n=12):
    rod((x,y,z),(x,y,z+d),r,c,n)
def ring(x,y,z,r,t,c,axis='y',n=24,m=6):
    pts=[]
    for i in range(n):
        a=i*2*pi/n
        for j in range(m):
            h=j*2*pi/m
            u,v,w=(r+t*math.cos(h))*math.cos(a),(r+t*math.cos(h))*math.sin(a),t*math.sin(h)
            pts.append((x+u,y+w,z+v) if axis=='y' else ((x+w,y+u,z+v) if axis=='x' else (x+u,y+v,z+w)))
    def k(i,j):return (i%n)*m+(j%m)
    shape(pts,[(k(i,j),k(i+1,j),k(i+1,j+1),k(i,j+1)) for i in range(n) for j in range(m)],c)
def profile(x,y,z,poly,d,c,r=0):
    n=len(poly)
    pts=[(x+u,y+v,z+h) for h in (0,d) for u,v in poly]
    shape(pts,[list(range(n)),list(range(n,2*n))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)],c,r)
def bolt(x,y,z,r=.06):disc(x,y,z,r,.038,steel,6)
def line(a,d,w,c):
    x,y,z=a
    dx,dy,dz=V(d)-V(a)
    box(x+dx/2,y+dy/2,z+dz/2,math.hypot(dx,dy),w,w,c,0,math.atan2(dy,dx))

previous=output.read_text(encoding="utf-8") if output.exists() else ""
files=[]
def finish(name,material="Metal"):
    global b
    bmesh.ops.recalc_face_normals(b,faces=list(b.faces))
    bmesh.ops.triangulate(b,faces=list(b.faces))
    mesh=bpy.data.meshes.new(name)
    b.to_mesh(mesh)
    b.free()
    b=bmesh.new()
    for m in palette.values():mesh.materials.append(m)
    obj=bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.objects.active=obj
    obj.select_set(True)
    zone=base/name.split('_')[0]
    zone.mkdir(exist_ok=True)
    path=zone/(name+".fbx")
    data=bytearray(struct.pack('<HHB',len(mesh.vertices),len(mesh.polygons),len(palette)))
    assert len(mesh.polygons)<20000 and len(mesh.vertices)<60000
    for c in palette:data.extend(bytes.fromhex(c))
    for v in mesh.vertices:
        x,y,z=v.co
        data.extend(struct.pack('<hhh',round(256*x),round(256*z),round(-256*y)))
    # Self occlusion baked into corner colours, with a broad overhead key.
    from mathutils.bvhtree import BVHTree
    vtx=[v.co.copy() for v in mesh.vertices]
    tree=BVHTree.FromPolygons(vtx,[tuple(f.vertices) for f in mesh.polygons],all_triangles=True)
    key=V((-.44,-.38,.8)).normalized()
    for f in mesh.polygons:
        n=f.normal
        direct=max(-.55,n.dot(key))
        shade=.56+.38*direct
        u=n.orthogonal().normalized()
        v=n.cross(u)
        rays=[n,(n*.56+u).normalized(),(n*.56-u).normalized(),(n*.56+v).normalized(),(n*.56-v).normalized()]
        corners=[]
        for index in f.vertices:
            p=vtx[index].lerp(f.center,.06)+n*.009
            hits=sum(tree.ray_cast(p,ray,.72)[0] is not None for ray in rays)
            factor=shade*(1-.147*hits)
            if name.startswith('Workshop_') and name not in ("Workshop_Conduit_A","Workshop_Locker_A"):
                factor*=1.08-.38*min(1,abs(p.x)/5.5)
            corners.append(max(1,min(15,round(16*factor))))
        data.extend(struct.pack('<HHHBBBB',*f.vertices,f.material_index,*corners))
    files.append((name,len(mesh.polygons),material,base64.b64encode(data).decode()))
    # FBX embeds a timestamp. Preserve existing identical exports across rebuilds.
    if not path.exists() or files[-1][-1] not in previous or "--force-export" in sys.argv:
        bpy.ops.export_scene.fbx(filepath=str(path),use_selection=True,apply_unit_scale=True,axis_forward='-Z',axis_up='Y',bake_anim=False)
    obj.select_set(False)
    print("SLICE",name,len(mesh.polygons),tuple(round(v,2) for v in obj.dimensions))
    obj.hide_set(True)
    # The client shades each swatch 15 ways; keep each mesh palette local.
    palette.clear()

# Workshop local origin at top centre of the original work surface.
box(0,-.17,0,12.12,.34,3.1,"AB7447",.07)
box(0,-.36,0,12,.13,3,wood,.025)
for x in (-5.77,-2.83,2.83,5.77):
    box(x,-1.18,0,.32,1.56,2.96,navy,.045)
for x in (-4.3,4.3):
    box(x,-1.14,0,2.7,1.5,2.76,black)
    for j in range(3):
        y=-.69-.46*j
        box(x,y,1.39,2.55,.427,.17,blue,.03)
        box(x,y+.045,1.53,1.02,.105,.15,silver,.025)
box(0,-1.77,0,5.55,.14,2.8,blue)
for x,c in [(-1.25,navy),(1.2,kraft)]:
    box(x,-1.25,.25,2.03,.82,1.96,c,.06)
    box(x,-.86,.25,2.1,.14,2.03,iron,.025)
    for u in (-.66,.66):box(x+u,-.97,1.3,.19,.3,.08,steel,.02)
for i in range(65):
    box(random.uniform(-5.95,5.95),random.uniform(-.26,-.09),1.552,random.uniform(.025,.19),.018,.006,wood)
box(0,.024,.02,8.35,.04,2.43,"1E437E",.015)
for j in range(3):box(0,.046,-.9+j*.88,8.2,.004,.014,blue)
for j in range(35):box(-4+j*.235,.047,1.06,.014,.006,.11 if j%5==0 else .055,steel)
# Steel backboard, pressed holes, hanging rail
box(0,1.95,-1.36,9.7,3.9,.26,dark,.08)
box(0,1.94,-1.205,9.38,3.55,.07,"846047")
for i in range(32):
    for j in range(12):
        x,y=-4.49+i*.29,.37+j*.285
        shape([(x+u,y+v,-1.149) for u,v in [(-.03,-.03),(.03,-.03),(.03,.03),(-.03,.03)]],[(0,1,2,3)],"482F27")
for x in (-4.74,4.74):
    for y in (.16,3.74):bolt(x,y,-1.25)
box(0,4.47,-1.46,9.6,1.08,.22,navy,.07)
for x in (-4.35,4.35):box(x,4.42,-1.53,.1,1.25,.12,black)
finish("Workshop_Bench_A")

# Five silhouettes: forged spanner, engineer hammer, bow saw, pliers and tape.
def wrench(x,y,z,s,c):
    poly=[(-.13,-.7),(-.13,.37),(-.32,.56),(-.32,.84),(-.18,1.02),(-.16,.65),(.16,.65),(.18,1.02),(.32,.84),(.32,.56),(.13,.37),(.13,-.7)]
    profile(x,y,z,[(a*s,h*s) for a,h in poly],s*.18,c,.025*s)
    ring(x,y-.8*s,z+.095*s,.147*s,.055*s,c,'z',12)
    box(x,y-.14*s,z+.19*s,.07*s,.76*s,.025*s,steel)
wrench(-3.76,2.04,-.99,1.14,silver)
box(-2.04,1.98,-.91,.175,1.98,.2,orange,.03)
box(-2.04,1.45,-.91,.26,1.09,.26,dark,.035)
profile(-2.04,2.92,-1.05,[(-.54,-.22),(.26,-.22),(.67,-.39),(.49,.04),(.22,.2),(-.54,.2)],.36,iron,.035)
box(-2.57,2.92,-.88,.18,.48,.44,silver,.025)
pipe([(-.94,1.94,-.92),(-.75,2.73,-.92),(-.58,2.84,-.92),(.89,2.84,-.92),(1.07,2.67,-.92),(1.18,1.94,-.92)],.1,orange)
box(.11,1.95,-.91,2.2,.125,.09,silver,.02)
for i in range(22):box(-.88+.09*i,1.872,-.91,.063,.063,.07,steel,0,.7)
box(1.08,2.22,-.91,.24,.63,.24,black,.03,.13)
for sign in (-1,1):
    x=2.28
    profile(x,2.3,-1+sign*.055,[(sign*u,v) for u,v in [(-.09,-.18),(.18,.48),(.18,.98),(.35,.72),(.33,.31),(.09,-.19)]],.12,silver,.018)
    pipe([(x,2.25,-.9),(x+sign*.32,1.66,-.9),(x+sign*.39,1.02,-.9)],.115,navy)
disc(2.28,2.25,-.81,.22,.11,steel)
bolt(2.28,2.25,-.7,.1)
box(3.84,2.12,-.92,.94,.98,.44,gold,.14)
disc(3.84,2.17,-.66,.315,.044,black,20)
box(4.21,1.64,-.85,.14,.42,.18,gold)
for x in [-3.76,-2.04,.04,2.28,3.84]:
    for u in [-.24,.24]:disc(x+u,2.34,-1.14,.043,.19,dark)
finish("Workshop_Tools_A")

# Prototype grapple with three swept forged claws, orange cartridge and pivot.
for x,d,r,c in [(-2.87,.35,.19,steel),(-2.54,1.52,.245,orange),(-2.51,.1,.27,dark),(-2.15,.06,.26,dark),(-1.1,.12,.26,dark),(-.98,.16,.135,silver)]:
    rod((x,.39,.45),(x+d,.39,.45),r,c,12)
box(-1.46,.42,.685,.34,.14,.05,iron,.015)
for j in range(3):
    a=pi*.52+2*pi*j/3
    coords=[(.02,-.1),(-.66,.25),(-1.09,.24),(-1.34,.08),(-1.07,.52),(-.58,.59),(.08,.09)]
    pts=[(-2.74+u,.39+.26+v*math.sin(a)+h*math.cos(a),.45+v*math.cos(a)-h*math.sin(a)) for h in (-.08,.08) for u,v in coords]
    shape(pts,[list(range(7)),list(range(7,14))]+[(i,(i+1)%7,7+(i+1)%7,7+i) for i in range(7)],silver,.024)
disc(-2.73,.54,.24,.24,.45,iron)
bolt(-2.73,.54,.69,.14)
for i in range(4):ring(.18,.13+i*.128,.16,.667,.076,dark,'y',19,5)
for i in range(3):ring(.17,.14+i*.128,.16,.51,.069,iron,'y',16,5)
pipe([(.83,.46,.17),(1.2,.23,.55),(1.64,.31,.52)],.066,dark)
# Winch
box(2.42,.14,.18,2.14,.18,1.36,iron,.035)
for x in [1.73,3.11]:
    box(x,.49,.18,.22,.71,1.04,orange,.075)
    rod((x-.12,.68,.18),(x+.12,.68,.18),.48,orange,16)
    box(x,.26,.7,.33,.15,.4,black,.03)
    rod((x,.33,.77),(x,.39,.77),.08,silver,6)
rod((1.36,.68,.18),(3.45,.68,.18),.22,iron,14)
for i in range(11):ring(1.91+i*.103,.68,.18,.294,.063,steel if i%2 else iron,'x',12,4)
pipe([(1.83,.9,.18),(1.83,1.45,.18),(3,1.45,.18),(3,.9,.18)],.073,black)
# Cast vise and sliding handle
box(5.04,.12,.68,1.46,.21,1.53,navy,.04)
box(5.04,.43,.69,1.18,.56,1,blue,.11)
for z in [.26,1.17]:
    box(5.04,.73,z,1.15,.68,.4,blue,.065)
    box(5.04,1.06,z,1.16,.14,.4,steel,.025)
disc(5.04,.6,1.3,.14,.42,silver)
rod((4.94,-.31,1.67),(5.09,.97,1.67),.046,silver)
for x,y in [(4.94,-.31),(5.09,.97)]:disc(x,y,1.58,.084,.17,iron)
# Brass cap, safety catch, stamped seam and twinned wire leads on the launcher.
box(-1.28,.33,.713,.25,.082,.054,gold)
for q in range(4):box(-1.97+q*.087,.45,.68,.038,.193,.031,dark)
pipe([(-2.51,.515,.469),(-2.25,.78,.47),(-1.37,.78,.47),(-1.18,.54,.43)],.039,black,6)
pipe([(-2.38,.47,.498),(-2.21,.69,.58),(-1.46,.69,.58),(-1.27,.49,.51)],.026,red,6)
for u in (1.72,3.11):bolt(u,.67,.67,.074)
finish("Workshop_Grapple_A")

# Bell shade, braided pendant, terminal and adjacent locker
rod((0,5.55,.18),(0,15,.18),.041,black)
rod((0,5.41,.18),(0,5.94,.18),.19,dark)
rod((0,5.48,.18),(0,4.96,.18),.29,dark,24,1.02)
ring(0,4.97,.18,.99,.049,iron)
ring(0,4.77,.18,.83,.03,black)
for i in range(4):
    a=pi*.5*i
    rod((math.cos(a),4.97,.18+math.sin(a)),(.8*math.cos(a),4.75,.18+.8*math.sin(a)),.024,dark)
box(-5.11,.16,.12,1.78,.27,1.33,iron,.06)
box(-5.11,.85,-.27,1.7,1.3,.73,dark,.119)
box(-5.11,.86,.12,1.46,1.09,.09,steel,.04)
box(-5.11,.86,.18,1.35,.96,.08,"122531")
for i in range(6):box(-5.71+.228*i,.32,.52,.172,.06,.24,steel if i<5 else gold,.014)
finish("Workshop_Lamp_A")
box(0,0,0,3.06,5.05,3.04,navy,.12)
box(0,0,1.54,2.8,4.71,.1,black,.045)
box(0,0,1.59,2.67,4.59,.13,blue,.06)
for i in range(5):box(0,1.82-.21*i,1.69,1.55,.114,.18,navy,.03)
box(-.94,.09,1.7,.3,.85,.14,iron,.03)
box(-.94,.09,1.82,.106,.61,.17,silver,.025)
for y in (-1.9,1.9):box(1.32,y,1.67,.16,.48,.16,steel)
finish("Workshop_Locker_A")

# Blow-moulded transport case, brass flip locks and articulated carry handle.
box(0,.52,0,2.56,1,1.65,dark,.13)
box(0,1.16,0,2.61,.39,1.7,iron,.12)
box(0,.96,0,2.68,.125,1.74,black,.044)
for x in (-1.14,1.14):
    for z in (-.705,.705):
        for y in (.16,1.21):box(x,y,z,.344,.32,.34,gold,.075)
for x in (-.83,.83):
    box(x,.63,0,.115,1.43,1.747,black,.038)
    for z in (-.89,.89):
        box(x,.856,z,.26,.43,.121,gold,.032)
        box(x,.944,z*1.07,.292,.112,.105,"D48A23",.021)
for side in (-1,1):
    pipe([(-.36,.62,.825*side),(-.36,.45,side),( .36,.45,side),(.36,.62,.825*side)],.066,iron)
    box(0,.45,side,.53,.17,.16,black,.035)
    box(0,.82,.836*side,.29,.097,.034,"32FFEC")
box(0,1.369,0,.78,.024,.4,navy)
for x in (-.225,0,.225):box(x,1.391,0,.12,.02,.26,gold)
finish("Shared_LootCase_A")

# One panel repeated along a 36-stud rack; preserve the open lower aisle.
for col,suffix in [("BD6741","Orange"),("486888","Blue")]:
    for x in (-3.81,3.81):
        box(x,9,-5.7,.45,18,.54,col,.045)
        box(x,1.06,-5.7,.62,2.12,.72,iron,.045)
        for y in (5.92,11.92,17.92):
            box(x,y,0,.46,.54,12,col,.045)
            box(x,y,-5.7,.57,.97,.73,col,.065)
            for h in (-.28,.28):
                rod((x-.36,y+h,-5.7),(x+.36,y+h,-5.7),.095,dark,6)
        for j in range(4):
            box(x, .35+j*.43,-6.075,.55,.215,.056,gold,0,.42)
    for y in (6,12):
        line((-3.55,y+.42,-5.7),(3.55,y+5.52,-5.7),.197,col)
        box(0,y+5.95,-5.72,7.3,.42,.28,col)
    finish("Warehouse_Rack_"+suffix)

# pallet + cartons, tape, adhesive logistics labels
for i in range(9):box(0,.11,i*.98-3.92,5.92,.17,.83,tan,.024)
for x in [-2.64,0,2.64]:box(x,.32,0,.44,.28,8.7,wood)
for j in range(3):
    for i in range(2):
        x,z=(i-.5)*2.8,(j-1)*3
        h=1.54
        box(x,.46+h/2,z,2.76,h,2.94,random.choice([kraft,"BF8756","A46942"]),.045)
        box(x,.46+h/2,z,.33,h+.01,2.955,tan)
        box(x,.46+h/2,z,2.78,h+.01,.33,tan)
        side=1 if i else -1
        box(side*2.801,1.24,z+.77,.022,.49,.78,ivory)
        for n in range(5):box(side*2.82,1.24,z+.54+n*.076,.02,.29,.038,iron)
        box(x+.64,1.3,z+1.482,.64,.41,.018,ivory)
for y in (.65,.72,1.61,1.88):box(0,y,0,5.7,.044,9.026,"BCABA1")
finish("Warehouse_Freight_A","Wood")
# Returnable grey-green shipping chests with recessed seams and numbered seals
for i in range(7):box(0,.15,i*1.28-3.84,5.92,.28,1.17,wood,.025)
for z in (-2.23,2.23):
    box(0,1,z,5.53,1.4,4.35,"687973",.12)
    box(0,1.81,z,5.64,.35,4.4,"96A39B",.05)
    for side in (-1,1):
        for dz in (-1.62,1.62):
            box(side*2.77,1.14,z+dz,.13,1.69,.2,dark)
            box(side*2.85,1.44,z+dz,.08,.32,.28,gold)
        box(side*2.78,1.07,z,.08,.52,1.04,ivory)
        for t in range(4):box(side*2.83,1.07,z-.29+.19*t,.03,.35,.08,iron)
finish("Warehouse_Freight_B","Metal")

# B-04 sectional shutter and clerestory behind the existing catwalk
for x in (-9.34,9.34):
    box(x,6.6,.38,.76,13.2,.84,iron,.065)
    box(x,2,.81,.65,4,.26,gold)
    for i in range(5):box(x,.32+i*.77,.958,.78,.28,.05,dark,0,.4)
for i in range(24):
    box(0,.27+i*.51,.21,17.92,.493,.26,"546075" if i%2 else "505D6E",.05)
box(0,12.88,.5,20,1.3,1.3,dark,.15)
for x in range(-19,25,5):
    box(x,21,0,.15,18,.28,iron)
for i in range(8):
    x=-16.4+5*i
    box(x,23,.25,4.7,6,.45,black)
    for j in range(2):
        for k in range(2):
            box(x-1.15+2.3*j,21.6+2.8*k,.5,2.18,2.6,.06,random.choice(["264574","41628B","233F66"]))
for i in range(8):box(11.25+i*1.35,3.8,.18,.7,1.61,.14,gold,0,-.52)
for x in range(-22,30,4):box(x,16.45,17,.19,3.53,.2,gold)
finish("Warehouse_Bay_A")
for y in (0,3.45):box(0,y,0,49,.33,.41,dark)
for x in range(-24,24,4):line((x,0,0),(x+4,3.45,0),.24,iron)
for x in range(-24,25,8):box(x,1.72,0,.22,3.4,.3,iron)
for x in (-6,6):
    box(x,-.29,0,7,.35,1.83,iron,.08)
finish("Warehouse_Truss_A")
# Upward-only paint quads. No thickness, side walls or bottom faces.
def paint(x,y,z,w,_,d,c):
    shape([(x-w/2,y,z-d/2),(x-w/2,y,z+d/2),(x+w/2,y,z+d/2),(x+w/2,y,z-d/2)],[(0,1,2,3)],c)
# broken lane paint and double tire traces
for side in [-1,1]:
    for j in range(19):
        z=7-j*3.1
        paint(side*7.77,.018,z,.42,.022,2.65,"F9AB34")
        for i in range(3):paint(side*7.77+random.uniform(-.13,.13),.033,z+random.uniform(-1.3,1.3),random.uniform(.045,.15),.012,.11,"695C4E")
    for j in range(77):
        z=7-j*.52
        x=side*3.29+.0019*(z+6)**2
        for u in (-.13,.13):paint(x+u,.014,z,.21,.016,.32,"272933")
for z in [-9,-33]:paint(0,.019,z,15.5,.018,.22,"C59134")
finish("Warehouse_Treads_A","Concrete")
# Battery counterweight truck in the side bay
box(.9,1.51,0,6.24,1.79,4.32,"D98719",.32)
box(2.94,2.74,0,2.12,1.72,4.25,gold,.31)
box(.83,2.38,0,2.06,1.18,3.91,dark,.15)
box(1.05,3.76,0,.58,2,2.5,black,.17)
box(.31,3.02,0,1.9,.45,2.55,iron,.12)
for side in (-1,1):
    for x in (-1.88,2.59):
        z=side*1.95
        disc(x,1.16,z-side*.49,1.15,side*1.07,black,20)
        disc(x,1.16,z+side*.6,.72,side*.091,steel,16)
        disc(x,1.16,z+side*.7,.46,side*.07,iron,14)
        for i in range(6):bolt(x+.3*math.sin(i*pi/3),1.16+.3*math.cos(i*pi/3),z+side*.8,.065)
    z=side*1.92
    line((1.85,2,z),(1.85,6.62,z),.22,dark)
    line((-2.26,2,z),(-1.51,6.62,z),.22,dark)
    box(-3,4,side*1.35,.31,8,.35,iron)
    box(-3.45,1.93,side*1.16,.33,3.2,.39,black)
    box(-5.41,.4,side*1.16,4.23,.19,.4,iron,.055)
    rod((-3.05,.64,side*.9),(-3.05,7.7,side*.9),.116,silver)
box(-3,7.86,0,.46,.38,3.34,dark)
box(-3.25,3,0,.35,.32,3.17,dark)
box(.17,6.61,0,4.1,.29,4.28,gold,.095)
rod((1.37,6.76,0),(1.37,7.22,0),.27,orange)
rod((-1.87,2.4,0),(-1.32,4.28,0),.13,steel)
ring(-1.32,4.28,0,.68,.093,black)
finish("Warehouse_Lift_A")

# Steel services chase at back wall; exposed wiring and stamped access panel.
for j in range(6):
    x=-11.25+4.5*j
    box(x,7,0,4.465,13.93,.16,"544F4E",.034)
    box(x,5.51,.1,4.465,.96,.08,navy)
    for y in [2,8.8]:
        for dx in [-2,2]:bolt(x+dx,y,.09,.09)
for x in [-12,-6.8,6.8,12]:
    box(x,7,.35,.52,14,.77,iron,.09)
    box(x,5.51,.75,.53,.96,.04,blue)
    box(x,.66,.47,.86,1.3,1.16,dark,.11)
    line((x,8.6,.57),(x+(1.5 if x<0 else -1.5),10.55,.57),.47,iron)
for y in [8,8.23,8.46]:
    rod((-13,y,.95),(13,y,.95),.092,dark)
for x in range(-12,13,3):
    box(x,8.21,1,.22,.96,.33,steel,.052)
for x in [-10,-5,0,5,10]:
    box(x,10.65,1.4,4.97,1.31,1.92,iron,.084)
    box(x-2.42,10.65,1.4,.15,1.49,2.1,steel,.041)
    for j in range(4):box(x,10.28+j*.23,2.38,3.8,.115,.08,dark)
finish("Workshop_Conduit_A")

# Lamp cages and wall plates.
box(0,0,-.27,.92,1.69,.24,dark,.1)
for y in [-.63,.63,0]:
    ring(0,y,0,.415,.049,iron,'y',14,5)
for i in range(6):
    a=pi*i/3
    x,z=.406*math.sin(a),.406*math.cos(a)
    rod((x,-.68,z),(x,.68,z),.036,dark,6)
finish("Shared_Cage_A")

# Uniform, peaked cap, shoulder patches and flashlight. Local front is +Z.
box(0,.35,0,1.94,1.93,1.13,navy,.17)
box(0,-.35,0,2.05,.37,1.19,black,.07)
box(0,-.34,.6,.35,.23,.09,steel,.03)
for i in [-1,1]:
    box(.94*i,-.37,.32,.32,.48,.54,iron,.035)
    box(.59*i,.52,.62,.48,1.45,.12,iron,.05)
    box(.56*i,.26,.72,.56,.52,.19,dark,.036)
    box(.56*i,.4,.83,.57,.17,.07,steel)
    box(1.19*i,.76,0,.56,.98,.84,navy,.11,.21*i)
    box(1.2*i,1.12,.4,.46,.115,.08,gold)
    box(i*.24,1.97,.628,.088,.192,.05,black,.014)
    box(i*.24,2.13,.628,.238,.063,.05,dark,0,i*.16)
box(-1.34,.08,.28,.56,.84,.69,navy,.09)
box(-1.34,-.4,.33,.51,.51,.55,tan,.07)
box(1.26,.4,.56,.61,.58,1.34,navy,.11)
box(1.26,.41,1.22,.55,.57,.53,tan,.06)
disc(1.26,.43,1.44,.15,.46,iron)
disc(1.26,.43,1.85,.236,.3,black)
disc(1.26,.43,2.16,.19,.02,ivory)
box(0,1.94,0,1.28,1.29,1.25,tan,.21)
box(0,1.66,.645,.194,.04,.03,dark)
rod((0,2.32,0),(0,2.66,0),.88,navy,14,1.01)
rod((0,2.295,0),(0,2.405,0),.895,black,14)
box(0,2.3,.74,1.44,.113,.84,black,.047)
disc(0,2.53,.975,.132,.066,gold,6)
disc(-.57,.96,.714,.16,.066,gold,6)
# Shoulder radio, aerial, coiled lead and plate carrier
box(-1.25,1.14,.42,.49,.59,.32,black,.046)
rod((-1.37,1.38,.42),(-1.48,1.96,.42),.038,dark,6)
for i in range(3): box(-1.25,1.05+i*.075,.59,.32,.034,.023,steel)
box(-1.12,1.32,.594,.074,.054,.03,"7AF19B")
pipe([(-1.04,1.31,.45),(-.98,1.47,.05),(-.71,1.4,-.54)],.036,black,6)
box(0,.8,-.589,1.68,.73,.11,iron)
for i in range(3):box(0,.59+i*.19,-.66,1.44,.085,.068,black)
for side in [-1,1]:
    box(.48*side,-.41,.63,.37,.45,.2,navy)
    box(.48*side,-.31,.75,.32,.05,.035,steel)
    box(.61*side,1.91,.04,.18,.33,.23,tan,.043)
finish("Warehouse_Patrol_A")
box(0,-.94,0,.846,1.87,.88,navy,.13)
box(0,-1.84,.15,.92,.49,1.2,black,.11)
box(0,-2.066,.15,.94,.06,1.21,iron)
for y in (-1.88,-1.76):box(0,y,.76,.53,.042,.04,steel)
finish("Warehouse_Boot_A","Rubber")

# Warehouse extension. Local +Z faces the aisle. Most props have a floor origin;
# mounted items use their rear surface as the wall contact when snapped by bounds.
sea="399E9E"
ice="91ECF2"
painted="417080"
carmine="BF3835"
amber="FA9835"
fog="A4B6BF"
sand="D5AC74"
coal="161E29"
sides=(-1,1)

def fan(x,y,z,r):
    disc(x,y,z,r,.07,black,12)
    for i in range(6):
        a=pi*i/3
        box(x+.49*r*math.cos(a),y+.49*r*math.sin(a),z+.08,.79*r,.28*r,.06,steel,0,a+.3)
    disc(x,y,z+.09,r*.24,.12,dark,8)
    for i in (-2,-1,0,1,2):
        box(x,y+i*r*.31,z+.19,r*1.94,.035,.04,iron)

def monitor(x,y,z,w,h,mode):
    box(x,y,z,w,h,.25,coal,.075)
    box(x,y,z+.136,w*.908,h*.824,.035,"12354C")
    if mode==0:  # block diagram with scan lines
        for i in range(4):
            box(x-w*.16,y+h*(.25-i*.132),z+.17,w*(.45 if i!=2 else .31),h*.052,.02,ice if i==0 else sea)
        box(x+w*.28,y+h*.06,z+.17,w*.19,h*.46,.02,painted)
    else:
        for i in range(4):
            box(x+w*(-.33+i*.22),y+h*(-.16+(i%3)*.06),z+.17,w*.14,h*(.28+(i%3)*.12),.02,sea if i!=mode else gold)
        box(x,y+h*.26,z+.17,w*.74,h*.06,.02,ice)
    box(x+w*.34,y-h*.45,z+.14,.105,.04,.025,ice)

def vent(x,y,z,w,gap,rows):
    for i in range(rows):
        box(x,y+i*gap,z,w,.38*gap,.065,coal)

def hazard(x,y,z,w,h,n):
    box(x,y,z,w,h,.055,black)
    for i in range(n):
        box(x-w*.5+w*(i+.5)/n,y,z+.036,w/n*.45,h*.95,.034,gold,0,-.43)

def frame(w,h,d,c):
    for x in sides:
        for z in sides:
            box(x*(w-.2)/2,h/2,z*(d-.2)/2,.2,h,.2,c)
    for y in (.11,h-.11):
        box(0,y,0,w,.22,d,c)

# Refrigerated delivery truck. Split glazing, under-run bars and dual rear axles.
box(0,2.1,0,6.6,.89,21,iron,.12)
box(0,6.24,-3.45,8.52,7.52,15.1,fog,.14)
for side in sides:
    x=side*4.25
    box(x,5.3,-3.5,.1,1.93,14.86,painted)
    box(x,4.35,-3.5,.12,.17,14.84,ice)
    for i in range(8):
        box(x,6.28,-10.65+i*2.045,.23,7.22,.11,steel)
    for z in (-8.2,-4.95,7.5):
        rod((side*2.97,1.5,z),(side*4.34,1.5,z),1.5,black,14)
        rod((side*4.34,1.5,z),(side*4.41,1.5,z),.94,steel,10)
        rod((side*4.41,1.5,z),(side*4.48,1.5,z),.51,dark,8)
    box(side*3.86,1.54,1,.48,.85,5.5,dark)
    box(side*3.88,1.6,1,.52,.19,5.45,ivory)
    box(side*4.17,6.1,9.3,.62,1.31,.45,dark,.08)
    box(side*4.01,6.5,8.97,.16,.13,.8,iron)
    box(side*3.8,4.25,7.26,.24,.14,.94,silver)
    box(side*3.18,2.89,10.64,1.05,.51,.27,ivory)
    box(side*2.03,6.3,-10.91,3.98,7,.25,steel)
    box(side*1.46,6.26,-11.08,.12,6.31,.13,iron)
    box(side*3.38,2,-10.46,.65,.36,.19,red)
box(0,3.71,7.52,7.86,2.61,6.1,orange,.21)
box(0,6.31,7.4,7.69,2.86,5.63,"1D3748",.27)
for x in (-3.63,0,3.63):
    box(x,6.31,10.08,.22,2.7,.32,orange)
    box(x,6.32,4.78,.23,2.69,.36,orange)
box(0,7.96,7.56,7.91,.73,6.12,orange,.18)
box(0,8.46,6.32,6.98,1.22,3.48,orange,.34)
box(0,1.83,10.33,8.04,.81,1.32,dark,.11)
box(0,3.31,10.59,4.67,1.82,.22,black,.07)
for j in range(4):box(0,2.75+j*.39,10.73,4.41,.095,.15,steel)
box(0,3.34,10.84,1.15,.42,.19,gold)
hazard(0,1.86,11.02,4.17,.44,8)
finish("Warehouse_Truck_A")

# Pallet jack, twin downhill forks and tiller
for i in sides:
    box(i*1.04,.37,-.67,.88,.36,4.65,orange,.11)
    rod((i*1.04-.37,.21,-2.36),(i*1.04+.37,.21,-2.36),.21,black,8)
    rod((i*.48,.4,2.29),(i*.91,.4,2.29),.4,black,10)
    line((i*1.11,.48,1.36),(i*.4,1.26,1.36),.46,gold)
box(0,.95,1.63,2.3,.61,.89,gold,.12)
rod((0,.49,2.3),(0,1.41,2.3),.34,iron)
rod((0,1.36,2.3),(0,3.22,2.79),.13,steel)
pipe([(-.84,3.87,2.82),(-.58,3.17,2.82),(.58,3.17,2.82),(.84,3.87,2.82),(-.84,3.87,2.82)],.12,black)
finish("Warehouse_Jack_A")

# Power and cooling plant
frame(8,5,4,iron)
box(0,2.5,0,7.47,4.53,3.64,"CF8034",.14)
fan(-1.6,2.63,1.83,1.56)
box(1.97,2.6,1.83,2.57,3.54,.12,iron,.055)
monitor(1.97,3.31,1.91,2.1,1.24,2)
vent(1.97,1.27,1.96,1.9,.215,4)
for i,c in enumerate([ice,gold,red]):disc(1.3+i*.63,2.31,1.93,.164,.1,c,8)
hazard(-1.64,.58,1.85,3.52,.47,7)
finish("Warehouse_Generator_A")

frame(8,6,3,painted)
box(0,3,0,7.67,5.67,2.41,fog,.085)
for x in (-1.9,1.9):
    fan(x,3.73,1.21,1.61)
    vent(x,.72,1.26,3.25,.25,5)
box(0,2.04,1.27,7.62,.11,.08,ice)
finish("Warehouse_Chiller_A")

for x in (-1.92,1.92):
    box(x,.34,0,.53,.68,2.28,iron)
rod((-2.39,1.45,0),(2.39,1.45,0),1.13,carmine,14)
for i in sides:
    rod((2.39*i,1.45,0),(2.85*i,1.45,0),1.13,carmine,14,.62)
    rod((1.79*i,1.45,0),(1.98*i,1.45,0),1.156,steel,14)
rod((-2.11,3.23,0),(.1,3.23,0),.75,iron)
for i in range(4):
    box(-1.81+i*.38,3.23,0,.105,1.59,1.57,steel)
pipe([(-1.5,1.66,1.05),(-1.5,2.3,1.36),(1.61,2.3,1.36),(1.61,3.33,1.36)],.097,tan)
disc(1.61,3.38,.73,.507,.55,black)
disc(1.61,3.38,1.28,.428,.035,ivory)
box(1.61,3.45,1.32,.08,.56,.05,red,0,-.77)
finish("Warehouse_Compressor_A")

# Low voltage distribution board, lock-out lever and breaker bank.
box(0,3,0,4,6,.83,iron,.09)
box(0,3,.43,3.71,5.67,.09,fog)
for row in range(3):
    y=1.04+row*.91
    box(0,y,.5,2.97,.63,.1,dark)
    for i in range(5):box(-1.13+i*.564,y+.046,.56,.32,.37,.11,red if i==4 else steel)
profile(0,4.56,.5,[(-.86,-.72),(.86,-.72),(0,.86)],.053,gold)
profile(0,4.4,.554,[(0,.63),(-.26,.01),(-.04,.01),(-.16,-.4),(.28,.11),(.091,.11),(.26,.63)],.026,black)
finish("Warehouse_Panel_A")

# Workshop tool cart, peg rail, coiled supply and pressure tank
frame(9,2.84,4,iron)
for i in sides:
    box(i*2.15,1.42,0,4.14,2.56,3.8,red)
    for j in range(3):
        box(i*2.15,.66+j*.75,1.94,3.83,.69,.1,carmine)
        box(i*2.15,.77+j*.75,2.03,1.95,.11,.08,silver)
box(0,2.89,0,9,.29,4,wood)
box(0,4.94,-1.69,8.94,3.86,.34,painted)
box(0,6.83,-1.53,9,.32,.94,dark)
box(0,6.65,-1.32,8.31,.114,.45,ivory)
for j in range(4):
    x=-3.48+j*.91
    box(x,4.78,-1.29,.21,1.88-.18*j,.16,gold)
    box(x,5.67-.09*j,-1.27,.64,.34,.47,steel)
    box(x,4.27+.09*j,-1.28,.25,.82,.22,black)
for y in (4.42,5.58):
    box(2.41,y,-1.16,3.48,.15,.98,iron)
    for j in range(3):
        box(1.34+j*1.04,y+.36,-1.16,.93,.6,.87,orange if j==2 else blue)
        box(1.34+j*1.04,y+.36,-.72,.47,.21,.03,ivory)
box(-2.87,3.32,.42,1.91,.54,1.02,iron,.072)
box(-2.87,3.69,.42,1.67,.24,.68,red)
finish("Warehouse_Repair_A")

# Operator consoles, fabric task chair and angled keyboards
def desk(w):
    box(0,2.71,-.51,w,.28,2.97,"936440",.08)
    for i in sides:
        x=i*(w/2-.84)
        box(x,1.29,-.58,1.41,2.58,2.27,navy)
        for j in range(3):
            box(x,.49+j*.78,.56,1.35,.73,.11,iron)
            box(x,.54+j*.78,.63,.61,.082,.062,silver)
    box(0,2.92,-.04,2.28,.12,.77,coal)
    for i in range(3):box(0,2.994,-.24+.19*i,2,.016,.096,steel)
    rod((0,.24,1.12),(0,1.61,1.12),.19,steel)
    for i in range(5):
        a=i*pi*2/5
        rod((0,.27,1.12),(.85*math.cos(a),.105,1.12+.85*math.sin(a)),.11,iron,6)
    box(0,1.71,1.12,1.91,.37,1.63,dark,.124)
    box(0,2.49,1.82,.38,1.67,.16,iron)
    box(0,3.07,1.8,1.85,1.57,.35,blue,.12)

desk(7)
box(0,3.41,-1.36,.41,1.26,.32,iron)
box(0,2.92,-1.36,1.56,.14,.98,iron)
monitor(0,4.13,-1.17,2.96,1.74,0)
box(2.49,3.84,-1.1,.89,1.96,1.56,dark,.094)
vent(2.49,3.25,-.28,.64,.14,4)
disc(2.49,4.26,-.32,.11,.11,ice)
finish("Warehouse_Desk_A")

desk(9)
box(0,5.43,-1.76,8.97,5.14,.36,iron)
for row in range(2):
    for col in range(3):monitor(2.9*(col-1),4.21+row*2.45,-1.47,2.76,2.28,(row*3+col)%4)
for i in range(6):box(1.73+i*.4,2.962,-.2,.3,.22,.33,[sea,gold,carmine][i%3])
finish("Warehouse_Security_A")

# Wall-mounted optical head
box(0,.39,-1.11,.75,.78,.18,steel)
box(0,.19,-.37,.32,.38,1.46,iron)
rod((0,.22,.24),(0,.86,.24),.22,iron)
box(0,1.19,.25,1.22,1.02,1.63,fog,.14)
box(0,1.71,.265,1.39,.18,1.87,silver)
disc(0,1.15,.96,.43,.22,coal)
disc(0,1.15,1.18,.261,.05,sea)
disc(.44,.91,1.07,.073,.04,red,8)
finish("Warehouse_Camera_A")

# Armoured door with flywheel, radial locking bolts and reader
box(0,6,-.24,18,12,1.02,iron,.22)
for x in sides:
    box(x*8.46,6,.29,.88,11.67,.32,steel)
    for y in (1.84,6,10.16):
        box(x*7.9,y,.43,1.87,.71,.34,black)
        rod((x*8.08,y-.61,.52),(x*8.08,y+.61,.52),.26,steel)
for y in (1,11):hazard(0,y,.31,14.4,.77,15)
for i in range(8):
    a=pi*i/4
    line((0,6,.47),(3.8*math.cos(a),6+3.8*math.sin(a),.47),.39,dark)
disc(0,6,.27,3.13,.28,steel,24)
disc(0,6,.55,2.73,.058,navy,24)
ring(0,6,.69,1.78,.14,orange,'z',16,5)
for i in range(3):
    a=pi*2*i/3
    line((0,6,.7),(1.72*math.cos(a),6+1.72*math.sin(a),.7),.21,orange)
disc(0,6,.65,.52,.18,steel,10)
box(5.71,5.46,.44,1.49,2.51,.35,dark,.14)
box(5.71,6.09,.63,1.12,.71,.05,sea)
for i in range(3):box(5.71,4.8+i*.27,.64,.91,.14,.073,silver)
finish("Warehouse_Door_A")

# Bin, fire suppression, steel I-sections, work lights
box(0,1.92,0,4.64,3.17,3.64,"326960",.15)
for x in sides:
    for z in sides:disc(x*1.91,.42,z*1.52,.42,.29,black,8)
    box(x*1.24,3.75,0,2.45,.49,4,coal,.09)
    box(x*1.24,2,1.87,.23,2.6,.15,painted)
box(0,2.2,1.86,1.42,.89,.059,ivory)
finish("Warehouse_Bin_A")
rod((0,0,0),(0,2.15,0),.469,carmine,12)
rod((0,2.15,0),(0,2.5,0),.469,carmine,12,.19)
rod((0,2.46,0),(0,2.86,0),.15,iron)
box(.06,2.88,0,.98,.17,.22,black,0,.18)
disc(0,2.61,.14,.16,.17,ivory,8)
box(0,1.39,.45,.56,.94,.045,ivory)
pipe([(-.09,2.71,.035),(-.54,2.49,0),(-.6,.84,0)],.083,black)
finish("Warehouse_Canister_A")
box(0,9,0,.33,18,1.69,iron)
for i in sides:
    box(0,9,.875*i,1.73,18,.25,steel)
    for y in (.16,17.84):box(0,y,0,2,.32,2,dark)
    for j in range(4):box(0,1.05+j*.78,i*1.015,1.46,.37,.056,gold,0,-.34)
finish("Warehouse_Pylon_A")
for x in sides:rod((x*1.83,.69,0),(x*1.83,4,0),.058,black,6)
box(0,.59,0,5,.47,2,iron,.11)
for z in (-.55,.55):box(0,.18,z,4.65,.36,.53,"FCE7BA",.12)
finish("Warehouse_Pendant_A")

# Cargo restraint net stretched over canvas-wrapped crates and pallet skids
for i in range(5):box(0,.37,i-2,6,.19,.91,tan)
for x in (-2.67,0,2.67):box(x,.145,0,.54,.29,4.89,wood)
box(0,2.19,0,5.77,3.43,4.79,"887748",.19)
for z in sides:
    for j in range(5):
        x=-2.51+j*1.03
        line((x,.54,2.44*z),(x+1,3.78,2.44*z),.084,dark)
        line((x+1,.54,2.44*z),(x,3.78,2.44*z),.084,dark)
    for i in (0,1):
        box(z*2.91,2.19,-1.58+3.16*i,.09,3.54,.18,coal)
    box(z*2.91,2.17,0,.1,3.61,.26,orange)
    box(0,3.945,z*1.57,5.87,.087,.19,black)
    box(z*1.86,2.19,0,.22,3.59,4.98,orange)
box(0,2.22,2.48,1.23,.86,.08,ivory)
finish("Warehouse_Storage_A","Fabric")
box(0,3.5,0,5,7,1.84,iron,.093)
for i in range(3):
    x=1.6*(i-1)
    box(x,3.5,.939,1.56,6.74,.116,painted)
    vent(x,5.75,1,1.01,.209,4)
    box(x-.49,3.21,1.05,.12,.72,.125,silver)
    box(x,4.86,1.02,.75,.34,.05,ivory)
finish("Warehouse_Locker_A")

# Existing economy IDs only. Jewellery is presented on velvet for contrast.
box(0,.15,0,1.79,.3,1.32,navy,.073)
box(0,.31,0,1.67,.08,1.23,coal)
for i in sides:
    for j in range(3):box(i*(.51+.132*j),.421,0,.117,.144,.42,gold)
rod((0,.35,0),(0,.55,0),.492,gold,16)
rod((0,.552,0),(0,.56,0),.412,navy,16)
for j in range(8):
    a=j*pi/4
    box(.343*math.cos(a),.58,.343*math.sin(a),.06,.02,.061,ivory)
box(.11,.59,0,.23,.031,.044,ivory)
box(0,.59,.131,.035,.034,.29,ivory)
finish("Shared_Watch_A")
box(0,.12,0,1.78,.24,1.27,painted,.074)
box(-.16,.29,0,.93,.25,.93,black)
box(-.16,.431,0,.66,.054,.66,ice)
for i in sides:
    for j in range(5):box(-.49+j*.165,.284,.53*i,.082,.084,.162,gold)
box(.562,.348,0,.28,.21,.97,sea)
finish("Shared_Chip_A")
box(0,.27,0,1.57,.54,1.06,coal,.14)
box(-.13,.53,0,1.04,.082,.79,steel)
for j in range(4):box(.56,.51,-.31+.2*j,.135,.064,.117,ice)
box(.71,.228,0,.44,.227,.54,silver)
box(-.24,.583,0,.33,.041,.37,"0BA9C4")
finish("Shared_EncryptedDrive_A")
for h,y,r,t,c in [(0,.14,.29,.31,gold),(.14,.48,.31,.52,ivory),(.48,.71,.52,.53,blue),
                 (.71,.81,.53,.49,gold),(.81,1.13,.49,.21,ivory),(1.13,1.31,.21,.19,blue),
                 (1.31,1.42,.19,.29,gold)]:
    rod((0,h,0),(0,y,0),r,c,12,t)
rod((0,1.422,0),(0,1.426,0),.208,navy,12)
for side in sides:ring(side*.37,1.026,0,.164,.035,gold,'z',8,4)
finish("Shared_Vase_A","SmoothPlastic")
for item,c,edge in [("Platinum",silver,fog),("GoldBar","F2A22B","FFE288")]:
    for z in (-.335,.335):
        profile(0,0,z-.316,[(-.86,0),(.86,0),(.71,.41),(-.71,.41)],.63,c,.041)
    profile(0,.41,-.315,[(-.86,0),(.86,0),(.71,.41),(-.71,.41)],.63,edge,.035)
    for i in range(4):box(-.19+.13*i,.826,0,.073,.018,.22,c if item=="Platinum" else kraft)
    finish("Shared_"+item+"_A")
box(0,.16,0,1.74,.32,1.31,"5C243D",.082)
box(0,.34,0,1.59,.08,1.17,"36182F")
for i in range(13):
    a=pi*.05+pi*.9*i/12
    rod((.639*math.cos(a),.38,-.401+.69*math.sin(a)),(.639*math.cos(a),.51,-.401+.69*math.sin(a)),.09,ivory,6,.053)
rod((0,.385,.335),(0,.65,.335),.226,ice,6,.113)
finish("Shared_DiamondNecklace_A")
box(0,.675,0,1.65,1.35,1.271,black,.115)
box(0,.675,.624,1.38,1.11,.087,steel)
disc(-.19,.67,.67,.389,.137,dark)
disc(-.19,.67,.81,.192,.066,gold)
box(.43,.64,.74,.1,.59,.12,ivory)
finish("Shared_Safe_A")
box(0,.165,0,1.72,.33,.99,navy,.086)
for x in (-.55,.47):box(x,.52,0,.19,.45,.87,iron)
for x,w,r,c in [(-.89,.36,.33,black),(-.53,.81,.244,carmine),(.28,.136,.286,silver),(.42,.38,.356,black),(.8,.07,.224,"FF427E")]:
    rod((x,.754,0),(x+w,.754,0),r,c,10)
box(-.09,.764,.247,.51,.08,.048,"FF427E")
finish("Shared_PrototypeLaser_A")

output.write_text('-- Generated by art/NR-009/build.py. Do not edit by hand.\nreturn {\n'+''.join('    '+name+' = {"'+material+'", "'+data+'"},\n' for name,count,material,data in files)+'}\n')
(base/"ASSETS.md").write_text("# NR-009 · Original model inventory\n\nNightRaid / Codex, generated from project-owned concepts with build.py and Blender. Original geometry, no third-party content or external attribution. Project use, no separate third-party license. No texture maps or uploaded asset IDs. Vertex palette and procedural surfaces.\n\n| FBX export relative to this directory | Triangles | Material |\n|---|---:|---|\n"+''.join(f"| {name.split('_')[0]}/{name}.fbx | {count} | {mat} |\n" for name,count,mat,data in files)+"\nRun Blender with --background --factory-startup --python art/NR-009/build.py from the repository root to regenerate FBX and the packed client module. FBX files are local build outputs. Append -- --force-export to refresh every FBX even when packed geometry is unchanged. One coordinate unit equals one stud.\n",encoding="utf8")
