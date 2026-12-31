"""Blender 5.3.1 -b --factory-startup -P art/NR-009.6/build.py -- python3.14
Reuse the 009.5 atlas and the same UV/FBX serializer. No writes to 009.5."""
from pathlib import Path
src=(Path(__file__).resolve().parents[1]/'NR-009.5/build.py').read_text(encoding='utf8')
exec(src[:src.index('rng=')]+"""
im=bpy.data.images.load(str(out.parent/'NR-009.5/Depot.png'))
"""+src[src.index('mat=bpy.data'):src.index("(client/'EnvAtlas95")]+src[src.index('def start()'):src.index('for name,h in')])
import shutil
shutil.copyfile(out.parent/'NR-009.5/Depot.png',out/'Depot.png')
im.filepath=str(out/'Depot.png')
# Coordinates are x, depth, height. Front is -Y in Blender.
def screen(x,y,z,w,h,kind=0):
    box(x,y,z,w,.18,h,'iron',.05)
    box(x,y-.103,z,w*.90,.04,h*.82,'teal' if kind else 'blue')
    for j in range(3):
        box(x-w*.2+j*w*.21,y-.14,z-h*.12+j*h*.06,w*.16,.04,h*(.18+j*.08),'steel')
    box(x-w*.26,y-.15,z+h*.26,w*.24,.03,h*.06,'lamp')
def pages(x,y,z):
    for i,c in enumerate(['blue','paper','label']):
        box(x+i*.09,y+i*.07,z+i*.07,1.02,1.26,.066,c)
def chair(x,y,z=0):
    for i in range(5):
        a=i*pi*.4
        tube((x,y,z+.25),(x+cos(a),y+sin(a),z+.11),.14,'iron',False)
    tube((x,y,z+.16),(x,y,z+1.6),.26,'steel')
    box(x,y,z+1.65,1.94,1.78,.44,'blue',.2)
    box(x,y-.83,z+2.7,1.8,.4,2.24,'blue',.16)
    for s in [-1,1]:box(x+s*.94,y,z+2.15,.18,1.26,.19,'iron')
def mug(x,y,z):
    tube((x,y,z),(x,y,z+.52),.45,'lamp')
    tube((x,y,z+.52),(x,y,z+.54),.35,'wood')
    box(x+.25,y,z+.28,.24,.14,.29,'lamp')
def station(office):
    start()
    box(0,0,3.04,7,3.8,.24,'pine' if office else 'steel',.09)
    for x0 in [-2.7,2.7]:
        box(x0,0,1.5,1.15,3.55,3,'iron',.07)
        for z in [.72,1.56,2.4]:
            box(x0,-1.81,z,.98,.12,.78,'blue')
            box(x0,-1.92,z,.42,.12,.1,'steel')
    screen(-.28,.75,4.52,2.9,1.73,1)
    box(-.28,.78,3.48,.22,.21,.76,'iron')
    box(-.28,-.48,3.22,2.12,.78,.1,'rubber')
    for i in range(4):box(-.28,-.77+i*.17,3.285,1.86,.07,.032,'steel')
    pages(2,-.91,3.24)
    if office:
        mug(1.48,.38,3.17)
        box(-2.51,-.24,3.34,1.15,1.1,.36,'rubber',.08)
        box(-2.8,-.25,3.61,.26,1.26,.22,'iron',.07)
        chair(.34,-2.49)
    else:
        box(2.48,.75,3.72,1.48,1.24,1.1,'iron',.1)
        box(2.48,.1,3.78,.99,.14,.42,'label')
        tube((-2.46,0,3.16),(-2.14,-.38,4.12),.23,'iron')
        box(-2.14,-.39,4.15,.68,.68,.43,'yellow',.1)
        box(-2.14,-.74,4.15,.44,.08,.19,'rubber')
    finish('Office96' if office else 'Receiving96')
station(True)
station(False)
start()
box(0,0,.13,6,5,.26,'steel',.08)
for s in [-1,1]:box(s*2.7,0,.27,.54,4.9,.05,'warning')
box(0,2.3,1.9,.2,.26,3.6,'iron')
screen(0,2.3,3.76,1.62,.75,1)
finish('Scale96')
start()
for s in [-1,1]:
    box(s*2.4,0,2.42,.24,1.7,4.84,'blue')
for z in [.19,2.42,4.78]:box(0,0,z,5,1.8,.2,'iron')
for j in range(4):
    for z in [.31,2.53]:
        x0=-1.68+j*1.12
        tube((x0,0,z),(x0,0,z+1.86),.92,'wrap' if z<1 else 'paper')
        tube((x0,0,z+1.86),(x0,0,z+2),.34,'wood')
finish('Film96')
start()
for i in range(3):
    for j in range(2):carton(i*1.3-1.3,j*1.36-.68,0,1.26,1.32,2.4,'kraft')
for x0 in [-1.18,1.18]:
    for s in [-1,1]:box(x0,s*1.37,1.21,.17,.08,2.45,'blue')
    box(x0,0,2.43,.17,2.8,.08,'blue')
finish('Bundle96')
start()
box(0,0,1.2,4.06,2.84,2.56,'wrap',.1)
finish('Wrap96')
start()
box(0,.35,1.58,4.2,5.55,1.82,'yellow',.21)
box(0,2.47,2.68,4.1,1.51,1.45,'orange',.2)
box(0,3.26,2.63,2.63,.18,.78,'warning')
for s in [-1,1]:
    for y0 in [-1.63,2.14]:
        tube((s*1.68,y0,1),(s*2.48,y0,1),2,'rubber')
        tube((s*2.45,y0,1),(s*2.56,y0,1),1.09,'steel')
        tube((s*2.56,y0,1),(s*2.62,y0,1),.52,'iron')
    for y0 in [-1.39,1.98]:box(s*1.76,y0,4.44,.22,.28,4.57,'iron')
    box(s*1.58,-2.6,3.82,.38,.45,7.36,'iron')
    box(s*1.48,-2.91,3.82,.13,.18,7.2,'steel')
    box(s*1.17,-3.18,1.57,.42,.34,2.7,'steel')
    box(s*1.17,-5.17,.23,.5,4.24,.26,'iron',.07)
    box(s*2.13,.37,1.92,.1,1.76,.66,'label')
for z in [1.32,2.68,7.23]:box(0,-2.98,z,3.65,.24,.31,'iron')
box(0,.27,6.85,4.16,4.18,.27,'yellow',.09)
for y0 in [-1.44,.32,1.84]:box(0,y0,7.02,3.81,.16,.13,'iron')
box(0,.68,2.86,2.26,1.89,.53,'rubber',.19)
box(0,1.49,3.74,2.24,.42,2.13,'rubber',.16)
tube((0,-1.14,2.4),(0,-.8,4.06),.2,'iron')
for i in range(10):
    a=i*pi/5
    b=a+pi/5
    tube((.67*cos(a),-.8+.56*sin(a),4+.22*sin(a)),(.67*cos(b),-.8+.56*sin(b),4+.22*sin(b)),.11,'rubber',False)
tube((-1.4,1.6,6.9),(-1.4,1.6,7.56),.48,'orange')
finish('Fork96')
start()
box(0,0,2.54,3.4,1.54,5.08,'blue',.13)
screen(0,-.87,3.86,2.34,1.26,1)
box(0,-.81,1.88,2.4,.15,.78,'warning')
for i in range(4):box(0,-.82,.46+i*.19,2.36,.1,.085,'iron')
for a,b in [((1.33,-.86,3),(2.21,-.95,.58)),((2.21,-.95,.58),(2.86,-.99,1.12)),((2.86,-.99,1.12),(2,-.94,3.4))]:tube(a,b,.15,'rubber')
finish('Charge96')
start()
box(0,0,3.8,11,.48,7.6,'steel',.14)
for x0 in [-2.7,2.7]:
    tube((x0,-.18,4.32),(x0,-.48,4.32),4.3,'iron')
    for j in range(6):
        a=j*pi/3
        tube((x0,-.53,4.32),(x0+1.83*cos(a),-.53,4.32+1.83*sin(a)),.52,'steel',False)
    tube((x0,-.53,4.32),(x0,-.82,4.32),.86,'blue')
    for j in range(-2,3):box(x0+j*.64,-.91,4.32,.08,.08,3.7,'iron')
for z in [.45,1.05,7.12]:tube((-5.46,-.56,z),(5.46,-.56,z),.38,'wrap')
box(0,-.52,1.82,2.42,.24,.63,'warning')
finish('Cold96')
start()
for i in [-1,0,1]:
    tube((i*1.52,0,.7),(i*1.52,-.65,.7),1.42,'rubber')
    tube((i*1.52,-.65,.7),(i*1.52,-.72,.7),.76,'steel')
box(0,0,1.9,4.8,1.8,.18,'steel')
for i in [-1,1]:
    box(i*1.66,0,2.81,.94,1.04,1.72,'red',.12)
    box(i*1.66,0,3.68,.64,.19,.21,'iron')
    box(i*1.66,-.55,2.87,.63,.1,.51,'warning')
box(0,0,2.25,1.98,1.36,.51,'blue')
box(0,.64,2.88,1.98,.14,1.2,'blue')
for i in range(5):box(-.77+i*.38,0,2.56,.21,1,.19,'steel')
for s in [-1,1]:box(s*2.35,0,2.06,.16,1.72,4.1,'iron')
finish('Spares96')
start()
box(0,0,0,8,.28,4.56,'pine')
box(0,-.16,0,7.6,.09,4.18,'wood')
for i in range(3):box(-3+i*1.05,-.25,.42,.9,.09,2.41,'label' if i!=1 else 'paper')
box(1.63,-.26,0,3.77,.08,3.53,'lamp')
for x0,y0,w,d in [(1.35,0,.21,3),(2.44,-.89,1.83,.14),(.59,.87,1.33,.16),(2.76,.86,.21,1.37),(.32,-.94,.84,.27)]:
    box(x0,-.33,y0,w,.09,d,'blue')
finish('Plan96')
start()
tube((0,.14,0),(0,-.15,0),2.6,'iron')
tube((0,-.14,0),(0,-.19,0),2.28,'lamp')
tube((0,-.22,0),(.38,-.22,.84),.1,'iron',False)
tube((0,-.22,0),(-.56,-.22,.16),.14,'iron',False)
finish('Clock96')
start()
box(0,0,3,4,1.62,6,'blue',.06)
for j in range(3):
    for i in range(6):
        x0=-1.52+i*.59
        box(x0,-.9,1.04+j*1.94,.5,.5,1.58,'teal' if (i+j)%3 else 'paper')
        box(x0,-1.16,1.11+j*1.94,.34,.05,.43,'label')
tube((2.83,0,0),(2.83,0,1.4),1.21,'wood')
for i in range(7):tube((2.83,0,1.11),(2.83+.73*sin(i),.66*cos(i),3.22+i%3*.45),.34,'teal',False)
tube((-2.83,0,0),(-2.83,0,1.52),1.26,'steel')
tube((-2.83,0,1.52),(-2.83,0,1.55),1.04,'rubber')
finish('Files96')
start()
for i in range(7):box(0,0,i*.32,15.7,.3,.16,'steel')
finish('Blinds96')
start()
box(0,0,5.51,13,1.18,8.15,'iron')
for j in range(2):
    for i in range(3):
        x0=(i-1)*4.12
        z=4.96+j*2.71
        screen(x0,-.71,z,4,2.55,(i+j)%2)
        box(x0+(.8-i*.8),-.94,z,.52,.11,.73,'iron')
        box(x0+1.38,-.94,z+.83,.2,.11,.15,'red')
box(0,-1.85,3.06,13,2.88,.32,'steel')
for x0 in [-5.64,5.64,0]:
    box(x0,-1.88,1.44,1.4,2.55,2.92,'iron')
    box(x0,-2.14,3.55,.62,.65,.88,'rubber')
    tube((x0,-2,3.77),(x0,-2,4.63),.07,'iron')
for x0 in [-3.02,3.02]:
    box(x0,-2.38,3.3,2.34,.94,.18,'rubber')
    for i in range(4):box(x0,-2.69+i*.19,3.41,2.16,.11,.06,'steel')
    chair(x0,-4.23)
finish('CCTV96')
for name in ['Server96','Lockers96','Vent96']:
    start()
    box(0,0,4,4,1.92,8,'iron',.11)
    for i in range(8):
        if name=='Lockers96':
            for j in range(3):
                x0=j*1.28-1.28
                box(x0,-1,i*.95+.65,1.19,.14,.88,'steel')
                box(x0,-1.11,i*.95+.65,.33,.13,.16,'iron')
        else:
            box(0,-1,i*.91+.81,3.68,.19,.54,'blue' if name=='Server96' else 'steel')
            if name=='Server96':
                for j in range(3):box(-1.5+j*.41,-1.15,i*.91+.82,.2,.14,.19,'teal' if j else 'lamp')
    finish(name)
start()
for x0 in [-3.51,3.51]:
    box(x0,0,2.64,.69,.65,5.28,'rubber')
    box(x0,-.36,2.64,.4,.15,4.48,'warning')
    for z,c in [(5.75,'red'),(6.31,'teal')]:tube((x0,0,z),(x0,-.33,z),.5,c)
finish('Bump96')
start()
box(0,0,0,12,2.3,.04,'iron')
for i in range(17):box(i*.69-5.52,0,.04,.32,2.19,.06,'steel')
finish('Drain96')
start()
for s in [-1,1]:
    box(s*3,0,0,.16,23,.026,'yellow')
    for j in range(8):box(s*1.8,-10+j*2.8,.01,.46,2,.022,'iron')
for j in range(5):box(0,8+j*.66,.02,5.66,.31,.024,'warning')
finish('BayMark96')
start()
box(0,0,0,15,.34,4,'steel')
for i in range(6):box(i*2.5-6.25,-.2,0,2.37,.11,3.58,'blue')
for z in [-1.76,1.76]:box(0,-.31,z,15,.17,.14,'iron')
finish('Skirt96')
start()
tube((0,0,0),(0,-.21,0),2.42,'yellow')
tube((0,-.21,0),(0,-.32,0),2.13,'steel')
tube((-.73,-.34,.07),(.02,-.34,.82),.19,'lamp',False)
finish('Mirror96')
# Gadget silhouettes. The origin is at the grip and forward is Blender +Y.
start()
box(0,.11,.18,.38,1.18,.43,'yellow',.083)
box(0,.11,.37,.31,.91,.12,'iron',.036)
tube((0,-.31,.13),(0,-.49,-.55),.32,'rubber',False)
box(0,-.46,-.5,.36,.33,.14,'yellow',.037)
box(0,.64,.18,.397,.24,.34,'iron',.034)
for s in [-1,1]:
    box(s*.105,.78,.2,.068,.14,.091,'steel')
    box(s*.195,.08,.18,.022,.39,.17,'label')
box(0,-.49,.25,.19,.04,.09,'teal')
box(0,-.02,-.14,.11,.46,.046,'iron')
box(0,.21,-.08,.12,.064,.17,'iron')
finish('Taser96')
start()
box(0,.1,0,.43,1.09,.39,'iron',.068)
box(0,-.21,-.28,.29,.32,.49,'rubber',.04)
tube((-.33,-.12,.1),(.33,-.12,.1),.47,'rubber')
for s in [-1,1]:
    tube((s*.27,-.12,.1),(s*.36,-.12,.1),.54,'orange')
    tube((s*.36,-.12,.1),(s*.39,-.12,.1),.29,'steel')
for i in range(5):tube((i*.075-.2,-.12,.1),(i*.075-.164,-.12,.1),.49,'steel')
tube((0,.41,0),(0,.7,0),.39,'orange')
tube((0,.67,0),(0,.756,0),.29,'rubber')
finish('Launcher96')
start()
tube((0,-.18,0),(0,.2,0),.19,'steel')
for i in range(3):
    a=2*pi*i/3
    pt=(.32*cos(a),.18,.32*sin(a))
    tube((0,-.1,0),pt,.09,'steel',False)
    tube(pt,(.32*cos(a),-.08,.32*sin(a)),.089,'orange',False)
finish('Hook96')
start()
tube((0,0,-.45),(0,0,.34),.5,'teal')
for z in [-.45,-.29,.21,.33]:tube((0,0,z),(0,0,z+.065),.53,'iron' if z!=.21 else 'orange')
tube((0,0,.38),(0,0,.56),.27,'steel')
box(0,0,.57,.13,.5,.12,'rubber')
box(0,-.25,0,.32,.044,.27,'label')
finish('Smoke96')
im.pack()
bpy.ops.wm.save_as_mainfile(filepath=str(out/'Shift.blend'),compress=True)
(out/'inventory.json').write_text(json.dumps(inventory,indent=2))
(client/'Shift96.luau').write_text('-- Generated by art/NR-009.6/build.py\nreturn {\n'+'\n'.join(entries)+'\n}\n')
print('KIT',len(inventory),sum(v[0] for v in inventory.values()))
