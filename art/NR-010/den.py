"""Blender 5.3, factory startup. Build Lounge.blend with lounge.py first.
Run blender -b --factory-startup -P art/NR-010/den.py -- python3.14
Local frame: X right, Y depth, Z up. The viewer faces the -Y side.
"""
from pathlib import Path
import shutil
base=Path(__file__).resolve().parents[1]
# Use the same exporter and material coordinates as the warehouse kits.
src=(base/'NR-009.5/build.py').read_text(encoding='utf8')
exec(src[:src.index('rng=')]+"""
im=bpy.data.images.load(str(out.parent/'NR-009.5/Depot.png'))
"""+src[src.index('mat=bpy.data'):src.index("(client/'EnvAtlas95")]+src[src.index('def start()'):src.index('for name,h in')])
shutil.copyfile(base/'NR-009.5/Depot.png',out/'Depot.png')
im.filepath=str(out/'Depot.png')
im.pack()
def pin(x,y,z,r,c):
    tube((x,y,z),(x,y-.08,z),r,c)
def screen(x,y,z,w,h,mode=0):
    box(x,y,z,w,.21,h,'rubber',.06)
    box(x,y-.11,z,w-.19,.05,h-.21,'blue' if mode else 'teal')
    for j in range(5):
        bar=(.16+.08*((j*3+mode)%5))*h
        box(x+w*(j-2)*.14,y-.15,z-h*.27+bar/2,w*.095,.04,bar,'steel' if j!=3 else 'lamp')
    box(x-w*.23,y-.16,z+h*.31,w*.29,.04,h*.032,'lamp')
    pin(x+w*.39,y-.12,z-h*.44,.065,'yellow')
def keyboard(x,y,z):
    box(x,y,z,2.52,.88,.13,'rubber',.05)
    for j in range(4):
        for k in range(3):box(x-.79+k*.79,y-.29+j*.19,z+.082,.72,.125,.055,'steel' if j else 'iron')
    box(x+1.68,y,z+.04,.43,.65,.24,'iron',.09)
def radio(x,y,z):
    box(x,y,z+.58,.69,.53,1.16,'rubber',.08)
    box(x,y-.25,z+.78,.5,.08,.28,'teal')
    for j in range(3):box(x,y-.27,z+.21+j*.12,.49,.055,.05,'steel')
    tube((x-.22,y,z+1),(x-.22,y,z+2),.083,'iron')
    tube((x+.2,y,z+1),(x+.2,y,z+1.3),.15,'orange')
def case(x,y,z,w,c):
    box(x,y,z+.43,w,1.27,.86,c,.11)
    box(x,y,z+.54,w+.03,1.29,.085,'rubber')
    for s in (-1,1):
        box(x+s*w*.31,y-.65,z+.49,.18,.11,.38,'steel')
        box(x+s*.36,y-.7,z+.37,.11,.25,.13,'rubber')
    box(x,y-.82,z+.37,.83,.11,.13,'iron')
def mug(x,y,z):
    tube((x,y,z),(x,y,z+.55),.46,'lamp')
    tube((x,y,z+.55),(x,y,z+.565),.36,'wood')
    box(x+.25,y,z+.28,.24,.14,.29,'lamp',.05)

# Bake the original sixteen bevelled lounge objects directly into one mesh.
with bpy.data.libraries.load(str(out/'Lounge.blend')) as (a,b):
    b.objects=sorted(a.objects)
assert len(b.objects)==16
start()
for obj in b.objects:
    key=obj.name.split('.')[0]
    tile={'Sofa':'rubber','Backrest':'teal','Cushion':'teal','Armrest':'rubber','Table':'iron',
          'TableTop':'pine','TableBand':'rubber','FieldRadio':'steel','Tuner':'teal','Antenna':'iron'}[key]
    verts=[bm.verts.new(obj.location+v.co) for v in obj.data.vertices]
    for f in obj.data.polygons:
        bm.faces.new([verts[i] for i in f.vertices]).material_index=names.index(tile)
for x0 in (-4.65,4.65):
    box(x0,0,5.57,.14,3.52,.075,'pine')
for i in range(4):box(-.48+i*.13,5.25,4.11+i*.055,1.44,.95,.05,'paper' if i%2 else 'blue')
mug(-1.63,4.68,4.07)
tube((-2.54,5.76,4.07),(-2.54,5.76,4.19),.72,'rubber')
tube((-2.54,5.76,4.19),(-2.54,5.76,5.42),.11,'steel')
tube((-2.54,5.76,5.27),(-2.54,5.76,5.49),.8,'lamp')
tube((-2.54,5.76,5.46),(-2.54,5.76,5.93),.94,'orange')
for x0 in (-3,0,3):
    for i in (-1,1):
        for j in (5.37,6.04):pin(x0+i*.68,-1.17,j,.1,'rubber')
for j in range(6):box(1.05+j*.09,4.93,4.37,.048,.045,.36,'rubber')
for j in range(2):pin(1.73+.37*j,4.92,4.35,.17,'iron')
# The lounge is on the raised wardrobe floor.
finish('DenLounge')

# Raised rail display, front faces local +Z in the game.
start()
box(0,0,2.47,7,.99,4.93,'rubber',.12)
for i in range(13):box(0,-.52,.32+i*.34,6.65,.09,.19,'iron')
for s in (-1,1):
    box(s*3.39,-.55,2.52,.19,.16,4.75,'orange')
    for j in range(3):pin(s*3.39,-.65,.54+j*1.98,.11,'steel')
box(0,-.22,1.95,7.5,1.44,.16,'steel')
box(0,-.61,4.81,6.24,.39,.19,'lamp')
for i in range(3):
    box(-2.27+i*2.28,-.54,.72,2.1,.19,1.08,'blue',.06)
    box(-2.27+i*2.28,-.65,.83,.68,.12,.14,'steel')
finish('DenRack')
for variant in range(2):
    start()
    for x0 in (-1.43,1.55):
        box(x0,.22,-.09,.16,.68,.17,'steel')
        box(x0,-.09,-.015,.15,.13,.28,'orange')
    box(-.18,0,.1,2.63,.43,.44,'iron',.08)
    box(.65,0,.09,1.21,.47,.32,'blue' if variant else 'pine',.06)
    for i in range(6):box(.22+.17*i,-.24,.12,.08,.045,.22,'rubber')
    tube((1.17,0,.15),(2.53,0,.15),.17,'steel')
    tube((2.29,0,.15),(2.66,0,.15),.27,'rubber')
    box(-1.97,0,.06,1.08,.32,.26,'steel',.06)
    box(-2.43,0,-.035,.41,.42,.49,'wood' if variant else 'rubber',.07)
    tube((-.8,0,0),(-1.03,0,-.54),.24,'rubber',False)
    box(-.06,0,-.29,.41,.29,.51,'blue' if variant else 'iron',.05)
    box(-.51,0,.36,1.13,.3,.11,'steel')
    if variant:tube((-.91,0,.49),(-.14,0,.49),.22,'rubber')
    pin(-.59,-.23,.12,.13,'orange')
    finish('DenScout' if variant else 'DenCarbine')

start()
box(0,0,1.6,8,2,3.2,'iron',.12)
for i in (-1,0,1):
    for j in range(3):
        box(2.57*i,-1,.59+j*.92,2.42,.09,.82,'blue',.025)
        box(2.57*i,-1.08,.78+j*.92,.93,.12,.12,'steel')
box(0,0,3.18,8.15,2.12,.15,'steel',.06)
case(-2.25,0,3.26,2.78,'rubber')
for j in range(2):
    carton(.36+1.21*j,.18,3.26,1.13,1.13,.64,'kraft')
for j in range(5):
    tube((2.56+j*.21,0,3.27),(2.56+j*.21,0,3.81),.17,'yellow')
    tube((2.56+j*.21,0,3.81),(2.56+j*.21,0,3.94),.13,'wood')
finish('DenAmmo')

start()
box(0,0,1.63,18,3,.27,'pine',.08)
box(0,0,1.37,17.92,2.84,.32,'iron')
for x0 in (-8,-3,3,8):
    box(x0,0,.69,1.16,2.74,1.38,'iron',.08)
    box(x0,-1.4,.74,.96,.08,.8,'blue')
for i in (-1,0,1):
    keyboard(6*i,-.42,1.85)
    tube((6*i,.96,1.77),(6*i,3.9,1.77),.15,'rubber')
radio(-7.74,.34,1.77)
mug(7.87,.76,1.77)
finish('DenDesk')
start()
screen(0,0,1.5,5,3,1)
box(0,0,-.49,.47,.22,1.03,'steel')
box(0,0,-.96,2.33,.81,.12,'iron')
finish('DenScreen')

start()
box(0,0,1.54,8,2,3.08,'iron',.11)
box(0,0,3.08,8.1,2.07,.2,'pine')
for s in (-1,1):
    box(3.41*s,-1,1.56,.81,.18,2.54,'steel')
    for j in range(6):box(3.41*s,-1.12,1.06+j*.24,.6,.095,.11,'rubber')
box(0,-1,1.54,5.55,.11,2.52,'teal')
for i in range(9):box(-2.4+i*.6,-1.09,1.55,.035,.04,2.18,'steel')
for j in range(4):box(0,-1.09,.71+j*.56,5.18,.04,.034,'steel')
for a,b in [((-2,-1.15,.85),(-.61,-1.15,2.14)),((-.61,-1.15,2.14),(.8,-1.15,1.1)),((.8,-1.15,1.1),(2.23,-1.15,2.02))]:
    tube(a,b,.055,'lamp',False)
    pin(*b,.19,'orange')
radio(2.86,0,3.18)
for i in range(3):box(-1.83+i*.28,0,3.22+i*.056,1.61,1.2,.05,'paper' if i%2 else 'blue')
finish('DenOps')

start()
box(0,0,3,4.8,2.4,6,'iron',.11)
for i in (-1,0,1):
    x0=i*1.53
    box(x0,-1.22,3,1.42,.09,5.62,'teal' if i==0 else 'blue',.04)
    for j in range(4):box(x0,-1.29,4.56+j*.19,1,.08,.08,'rubber')
    box(x0,-1.28,3.98,.65,.06,.31,'label')
    box(x0-.41,-1.32,2.76,.14,.15,.73,'steel')
    for j in range(2):box(x0+.67,-1.3,1.11+j*3.48,.08,.12,.32,'steel')
case(0,0,6,3,'rubber')
finish('DenLockers')
def packbag(x,y,z,c):
    box(x,y,z+1,1.52,1,1.97,c,.18)
    box(x,y-.55,z+.78,1.31,.38,1.08,'iron',.14)
    for i in (-1,1):
        box(x+i*.46,y-.76,z+.76,.16,.07,.94,'steel')
        box(x+i*.46,y-.81,z+.91,.21,.08,.23,'rubber')
    box(x,y-.52,z+1.6,1.24,.15,.32,'warning')
    box(x,y,z+2,.63,.24,.25,'rubber',.08)
start()
for i in (-1,0,1):box(0,i*.61,1.66,8,.57,.23,'pine',.05)
for x0 in (-3.46,0,3.46):
    box(x0,0,.8,.31,1.62,1.59,'iron')
    box(x0,0,.12,.67,1.89,.22,'rubber')
packbag(-2.41,0,1.78,'teal')
for i in range(3):box(1.93,0,1.94+i*.31,2,1.42,.32,'blue' if i==1 else 'steel',.12)
for i in range(2):
    box(.76+i*.83,0,.29,.69,1.46,.57,'rubber',.1)
    box(.76+i*.83,.34,.8,.67,.7,.73,'wood',.09)
finish('DenBench')
start()
box(0,0,1.5,8,2,3,'wood',.09)
for x0 in (-3.83,-1.3,1.3,3.83):box(x0,-1,1.5,.18,.19,2.87,'steel')
for x0 in (-2.56,0,2.56):
    box(x0,-1,1.47,2.3,.16,2.38,'iron')
    for i in range(3):box(x0,-1.11,.7+i*.76,2.14,.12,.1,'pine')
for i in range(4):carton(-3.34+i*.52,-1.17,.77,.49,.35,.55,'kraft')
case(0,-1.12,1,2.06,'teal')
box(0,0,3.04,8.27,2.11,.22,'pine',.075)
box(-1.89,0,3.38,1.88,1.56,.45,'iron',.07)
screen(-1.89,.37,4.15,1.85,1.15)
for i in range(6):
    for j in range(3):box(-2.51+.24*i,-.61+.23*j,3.63,.19,.17,.08,'orange' if i==5 else 'steel')
radio(.13,.21,3.16)
case(2.12,0,3.16,2.55,'blue')
finish('DenMarket')

start()
box(0,0,1.5,3,3,3,'iron',.14)
for z0 in (.66,2.44,2.96,5.53):box(0,0,z0,3.12,3.12,.16,'steel' if z0<2.9 else 'yellow',.055)
box(0,-1.53,1.61,2.25,.13,.84,'wood',.05)
box(0,-1.62,1.61,1.81,.06,.37,'label')
for s in (-1,1):
    for t in (-1,1):box(1.43*s,1.43*t,4.23,.11,.11,2.53,'iron')
tube((0,0,3),(0,0,3.19),2.16,'rubber')
tube((0,0,5.31),(0,0,5.49),1.46,'lamp')
finish('DenDisplay')

start()
for j in range(3):
    z0=j*.76
    tube((-11,0,z0),(11,0,z0),.48,'iron' if j else 'orange')
    for x0 in (-10,-5,0,5,10):tube((x0-.12,0,z0),(x0+.12,0,z0),.62,'steel')
for x0 in (-9,0,9):box(x0,.28,.76,.34,.69,2.77,'rubber')
finish('DenPipe')
start()
box(0,0,0,3.51,.64,4.9,'steel',.12)
box(0,-.34,0,3.24,.09,4.59,'iron')
box(0,-.4,1.52,2.86,.06,.68,'warning')
for j in range(3):
    for i in range(6):box(-1.06+i*.43,-.46,.61-j*.68,.27,.15,.42,'red' if i==0 else 'steel')
for i in (-1,1):
    tube((i,0,2.42),(i,0,5.73),.16,'iron')
    pin(i,-.45,-1.71,.22,'teal')
finish('DenPanel')
start()
for s in (-1,1):
    box(1.03*s,0,0,.14,22,.24,'iron')
    for j in range(3):box((.22+j*.24)*s,0,.07,.16,22,.14,'orange' if j==1 else 'rubber')
for j in range(14):box(0,-10.4+j*1.6,-.13,2.16,.19,.11,'steel')
finish('DenTray')
start()
for side in (-1,1):
    box(side*2.52,0,0,.12,19,.022,'steel')
    for j in range(9):box(side*2.26,-8+j*2,.011,.26,1.46,.025,'yellow')
for j in range(6):
    box(0,-8+j*3.2,0,4,.93,.018,'iron')
    for i in range(11):box(-1.79+i*.36,-8+j*3.2,.018,.17,.84,.025,'steel')
finish('DenWalk')
start()
for s in (-1,1):
    box(8*s,0,7.5,1.3,1.39,15,'iron',.12)
    box(8*s,-.69,3.35,.93,.12,5.81,'warning')
    for z0 in (1,6.6,13):box(8*s,0,z0,1.54,1.58,.35,'steel')
    box(8*s,-.74,9,.54,.13,2.14,'lamp')
box(0,0,15.9,17.42,1.36,1.9,'iron',.12)
box(0,-.69,15.9,12,.13,.71,'steel')
for side in (-1,1):
    for j in range(3):
        x0=side*(11.2+j*5.06)
        box(x0,0,15.88,5.03,.82,1.37,'iron')
        box(x0,-.46,15.88,4.76,.18,.89,'steel')
        for k in range(7):box(x0-1.81+k*.6,-.61,15.88,.37,.11,.73,'rubber')
    for z0 in (13.45,14):
        tube((side*8.46,0,z0),(side*29.84,0,z0),.38,'orange' if z0>13.5 else 'steel')
    for x0 in (10,16,22,28):
        box(side*x0,0,14.4,.21,.65,2.52,'iron')
finish('DenEntry')
start()
box(0,0,0,10.36,.63,2.51,'rubber',.12)
for s in (-1,1):
    box(s*4.86,-.36,0,.22,.11,1.86,'yellow')
    box(s*4.47,0,-2.66,.25,.3,3.6,'steel')
    box(s*4.47,0,-4.47,.65,.79,.18,'iron')
finish('DenHeader')
start()
tube((0,0,-.52),(0,0,-.19),1.26,'yellow')
tube((0,0,-.4),(0,0,-.3),1.31,'orange')
for j in range(8):
    a=j*pi/4
    x0,y0=.53*cos(a),.53*sin(a)
    tube((x0,y0,-.23),(x0*1.12,y0*1.12,.47 if j%2==0 else .19),.19,'yellow',False)
    tube((x0,y0,-.05),(x0*1.31,y0*1.31,-.05),.14,'red' if j%2==0 else 'teal')
finish('DenCrown')
im.filepath='//Depot.png'
bpy.ops.wm.save_as_mainfile(filepath=str(out/'Den.blend'),compress=True)
(out/'inventory.json').write_text(json.dumps(inventory,indent=2))
(client/'DenGeometry.luau').write_text('-- Generated by art/NR-010/den.py\nreturn {\n'+'\n'.join(entries)+'\n}\n')
print('DEN',len(entries),sum(v[0] for v in inventory.values()))
