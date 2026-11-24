"""A 1:40 harbour launch with six keyed assemblies and a fitted shipwright's bench."""
from pathlib import Path
from math import pi,sin,cos,exp
import bpy,sys,math
from mathutils import Vector
root=Path(__file__).resolve().parents[1];sys.path.insert(0,str(root/'tools'))
from blender_parts import material,box,cylinder,rod,path,mesh,rings,rounded_ring,label,group
art=root/'artwork/boatyard';out=root/'native/boatyard';out.mkdir(exist_ok=True,parents=True)
bpy.ops.wm.read_factory_settings(use_empty=True);bpy.context.preferences.filepaths.save_version=0
def m(n,c,r=.48,metal=0):return material(n,c,r,metal)
green=m('AoiHullEnamel',(.045,.19,.156),.31,.20)
red=m('Iron oxide undercoat',(.30,.065,.039),.66)
bone=m('Aoi warm ivory',(.80,.72,.51),.56)
paint=m('AoiRoofTrim',(.14,.30,.25),.38,.12)
dark=m('Pitch and dark window reveal',(.027,.046,.042),.5)
copper=m('Aged metal',(.47,.28,.10),.35,.82)
nickel=m('Nickel rail',(.58,.60,.50),.24,.85)
deck=m('Oiled teak strips',(.39,.245,.12),.60)
cream=m('Beeswax polished boxwood',(.66,.45,.22),.47)
wood=m('American walnut',(.29,.16,.065),.45)
oak=m('Laminated edge grain',(.42,.30,.16),.59)
pane=m('Smoked wheelhouse glazing',(.077,.166,.16),.19,.48)
orange=m('Lifebuoy vermilion',(.76,.13,.043),.44)
canvas=m('AoiPennant',(.81,.37,.094),.83)
plan=material('Cyanotype rigging plan',(1,1,1),.85,0,art/'rigging-plan.jpg')
sticker=material('Lithographic label',(1,1,1),.78,0,art/'kit-label.jpg')
parts=[]
def start():return set(bpy.context.scene.objects)
def finish(name,old,at):
    obj=group(name,[o for o in bpy.context.scene.objects if o not in old],at);parts.append(obj);return obj
def rect(n,x,y,z,w,d,h,mat,r=.0007):return box(n,(x,y,z),(w,d,h),mat,r)
def peg(n,x,y,z,r,h,mat):return cylinder(n,(x,y,z),r,h,mat,be=min(r*.14,.0005),verts=24)
def curve(n,pts,r,mat):return path(n,pts,r,mat)
# The model bow is -X. Measured station halfbreadths give the actual deck its outline.
stations=[(-.176,.00075),(-.164,.012),(-.143,.025),(-.109,.039),(-.068,.047),(-.018,.050),(.044,.0505),(.099,.0475),(.136,.040),(.157,.031),(.171,.019),(.176,.008)]
def sheer(x):return .010*(abs(x)/.176)**2+.003*max(0,-x/.176)
def span(x):
    for (a,u),(b,v) in zip(stations,stations[1:]):
        if a<=x<=b:return u+(v-u)*(x-a)/(b-a)
    return .001
def hull_band(name,profile,mat):
    vv=[];ff=[]
    for sx,br in stations:
        for y,z,tip in profile:vv.append((sx*(1-tip),br*y,z+sheer(sx)*(1-tip)))
    n=len(profile)
    for i in range(len(stations)-1):
        for j in range(n-1):
            a=i*n+j;ff.append((a,a+1,a+n+1,a+n))
    obj=mesh(name,vv,ff,mat)
    for f in obj.data.polygons:f.use_smooth=True
    return obj
b=start()
hull_band('Coppered bottom skin',[(.917,.026,0),(.79,.015,.012),(.51,.007,.039),(0,.005,.061),(-.51,.007,.039),(-.79,.015,.012),(-.917,.026,0)],red)
hull_band('Launch green topsides',[(1,.046,0),(.988,.038,0),(.917,.026,0)],green)
hull_band('Port topsides',[(-.917,.026,0),(-.988,.038,0),(-1,.046,0)],green)
for side in [-1,1]:
    curve('Sheer brass rubbing strip',[(x,side*w,.043+sheer(x)) for x,w in stations],.00125,copper)
    curve('Ivory boot stripe',[(x,side*w*.926,.0268+sheer(x)) for x,w in stations],.00072,bone)
for idx in [0,-1]:
    x,w=stations[idx]
    rect('Transom end',x,0,.035+sheer(x),.0016,2*w,.022,green)
rod('Copper prop shaft',(.117,0,.009),(.159,0,.004),.0018,copper)
for j in range(3):
    a=j*2*pi/3
    blade=rect('Screw blade',.159,.003*cos(a),.004+.003*sin(a),.0014,.010,.0034,copper)
    blade.rotation_euler.x=a
rect('Rudder blade',.166,0,.011,.012,.002,.021,red,.0017)
for x in [-.072,.072]:peg('Deck locating dowel',x,0,.046,.0026,.014,copper)
finish('Hull',b,(0,0,0))
b=start()
vv=[];faces=[]
for x,w in stations:
    for y in [-.99*w,.99*w]:vv.append((x,y,.0468+sheer(x)))
for j in range(len(stations)-1):faces.append((2*j,2*j+2,2*j+3,2*j+1))
mesh('Deck camber',vv,faces,deck)
for i in range(-9,10):
    y=i*.0049
    if i==0:continue
    seq=[]
    for j in range(120):
        x=-.174+.348*j/119
        if abs(y)<span(x)-.001:seq.append((x,y,.0472+sheer(x)))
    if len(seq)>1:curve('Deck caulking',seq[::max(1,len(seq)//19)]+[seq[-1]],.00023,dark)
for x in [-.123,.131]:
    for s in [-1,1]:
        peg('Bollard shaft',x,s*span(x)*.75,.053+sheer(x),.002,.009,copper)
        peg('Bollard crown',x,s*span(x)*.75,.058+sheer(x),.003,.0017,nickel)
for s in [-1,1]:
    for j in range(7):
        x=.090+j*.0115;w=span(x)*.83
        rod('Stern rail upright',(x,s*w,.048+sheer(x)),(x,s*w,.061+sheer(x)),.0008,bone)
    curve('Stern rail',[(x,s*span(x)*.83,.061+sheer(x)) for x in [.09,.108,.127,.145,.158]],.00105,nickel)
rect('Deck hatch',-.116,0,.054,.028,.028,.004,cream)
finish('Deck',b,(0,0,.047))
b=start()
rect('Cabin sole',-.008,0,.051,.191,.075,.006,cream)
for s in [-1,1]:
    rect('Saloon waist',-.006,.035*s,.061,.191,.004,.019,bone)
    rect('Drip rail',-.006,.0377*s,.066,.194,.002,.0021,paint)
    rect('Top beam',-.006,.035*s,.091,.19,.0035,.004,bone)
    for j in range(9):
        x=-.097+j*.0225
        rect('Window mullion',x,.035*s,.080,.0035,.0038,.021,bone)
    for j in range(8):
        x=-.086+j*.0225
        if j not in [1,5]:rect('Saloon window',x,.0335*s,.080,.0188,.00075,.0182,pane,.0003)
    rect('Long bench',-.002,.025*s,.062,.151,.014,.0046,wood)
    rect('Bench back',-.002,.032*s,.068,.151,.003,.013,deck)
for x in [-.103,.091]:
    rect('Cabin bulkhead',x,0,.071,.003,.069,.041,bone)
    rect('Bulkhead door',x+(.0018 if x>0 else -.0018),0,.070,.001,.024,.035,deck)
    rect('Port window',x+(.0025 if x>0 else -.0025),0,.077,.001,.015,.012,pane)
finish('Cabin',b,(-.006,0,.051))
b=start()
rect('Bridge deck',-.061,0,.095,.069,.066,.004,deck)
for s in [-1,1]:
    rect('Wheelhouse side',-.060,.026*s,.107,.052,.003,.023,bone)
    rect('Wheelhouse window',-.060,.0278*s,.111,.038,.001,.012,pane)
    for j in [-1,1]:rect('Quarter post',-.060+j*.014,.0285*s,.111,.002,.001,.015,cream)
for x in [-.088,-.034]:
    rect('Wheelhouse face',x,0,.107,.003,.055,.025,bone)
    for j in [-1,0,1]:rect('Bridge light',x+(-.0017 if x<-.08 else .0017),j*.017,.110,.001,.014,.012,pane)
rect('Bridge visor',-.061,0,.122,.061,.061,.004,paint,.0017)
finish('Bridge',b,(-.061,0,.095))
b=start()
rect('Saloon roof',.024,0,.094,.146,.088,.005,paint,.002)
rect('Canvas top',.024,0,.0972,.142,.083,.0019,bone,.0015)
rect('Runner ridge',.03,0,.099,.12,.0028,.0017,cream)
for x in [.033,.058,.080]:
    peg('Ventilator',x,-.017,.101,.0047,.005,copper)
    peg('Spun hood',x,-.017,.104,.0062,.0015,nickel)
bpy.ops.mesh.primitive_torus_add(location=(.068,.019,.1025),major_radius=.010,minor_radius=.0024,major_segments=52,minor_segments=10)
buoy=bpy.context.object;buoy.data.materials.append(orange)
for j in range(4):
    a=j*pi/2
    band=rect('Buoy seizing',.068+.010*cos(a),.019+.010*sin(a),.103,.0035,.0048,.0038,bone,.0008)
    band.rotation_euler.z=a
finish('Canopy',b,(.024,0,.094))
b=start()
peg('Funnel footing',.007,0,.101,.011,.004,copper)
peg('Ivory stack',.007,0,.115,.0085,.027,bone)
peg('Vermilion stack band',.007,0,.120,.0088,.006,orange)
peg('Iron chimney cap',.007,0,.132,.0092,.007,dark)
peg('Soot rim',.007,0,.136,.010,.0016,nickel)
peg('Open flue',.007,0,.137,.007,.001,dark)
finish('Funnel',b,(.007,0,.099))
b=start()
rod('Mast hardwood',(-.124,0,.057),(-.118,0,.159),.0019,cream)
for x,y,z in [(-.157,0,.058),(-.090,-.032,.051),(-.090,.032,.051)]:
    curve('Standing rigging',[(x,y,z),((x-.118)/2,y*.54,(z+.15)/2-.003),(-.118,0,.153)],.00045,dark)
rod('Pennant staff',(-.118,0,.149),(-.118,0,.162),.001,nickel)
flag=mesh('House pennant',[(-.117,0,.161),(-.105,-.002,.1595),(-.094,.001,.156),(-.105,-.001,.152),(-.117,0,.149)],[(0,4,3,1),(1,3,2)],canvas)
flag.data.materials[0].use_backface_culling=False
finish('Mast',b,(-.124,0,.055))
# Both the display and work positions use exactly the same hull saddle points.
b=start()
rect('Plinth',0,0,-.010,.39,.127,.020,wood,.006)
for x in [-.085,.083]:
    for s in [-1,1]:rod('Brass cradle',(x,0,-.002),(x,s*.034,.022+sheer(x)),.0028,copper)
    peg('Cradle ferule',x,0,.001,.007,.007,copper)
rect('Inventory cartouche',0,-.061,-.007,.075,.0026,.009,copper,.0006)
finish('Cradle',b,(0,0,0))
b=start()
rect('Proof board',0,0,-.028,.585,.329,.017,oak,.004)
rect('Fiber cutting mat',0,0,-.0184,.564,.307,.0022,dark,.0019)
label('Rigging paper',0,0,-.01715,.546,.292,plan,'top')
for x in [-.267,.267]:
    for y in [-.142,.142]:peg('Paper weight',x,y,-.015,.0035,.0026,copper)
for j in range(2):
    a=.222+j*.012
    rod('Fine model brush',(a,-.12,-.012),(a+.019,-.034,-.012),.0019,wood)
    rod('Brush ferrule',(a+.019,-.034,-.012),(a+.0208,-.025,-.012),.0015,nickel)
    rod('Hog bristles',(a+.0208,-.025,-.012),(a+.022,-.019,-.012),.0013,cream)
finish('SlipwayBoard',b,(0,0,0))
b=start()
for x in [-.237,.237]:
    rect('Carriage foot',x,.111,-.012,.032,.031,.007,paint,.002)
    for side in [-1,1]:peg('Foot screw',x+side*.011,.114,-.008,.0018,.002,nickel)
    rod('Fixture column',(x,.111,-.009),(x,.111,.221),.0042,nickel)
    rect('Top journal',x,.111,.222,.021,.021,.025,paint,.002)
for z in [.216,.228]:rod('Ground slideway',(-.235,.111,z),(.235,.111,z),.0028,nickel)
finish('BenchGantry',b,(0,0,0))
b=start()
rect('Split carriage',0,.111,.222,.025,.026,.023,paint,.0021)
peg('Oil cap',0,.111,.237,.004,.006,copper)
finish('SlidingHead',b,(0,.111,.222))
b=start()
rect('Feed nut',0,0,.222,.017,.018,.020,copper,.002)
peg('Guide bush',0,0,.235,.006,.007,nickel)
finish('TravelNut',b,(0,0,.222))
b=start()
peg('Magnetic pickup',0,0,0,.005,.007,dark)
peg('Collet',0,0,.006,.004,.006,nickel)
peg('Red winding wheel',0,0,.021,.008,.004,orange)
rod('Locking bar',(-.009,0,.024),(.009,0,.024),.001,copper)
finish('Collet',b,(0,0,0))
b=start()
rect('Flat kit box',0,0,.011,.396,.129,.022,oak,.002)
rect('Litho lid',0,0,.024,.401,.132,.006,cream,.001)
label('Kit lithograph',0,0,.02715,.389,.123,sticker,'top')
finish('KitBox',b,(0,0,0))
bpy.ops.file.pack_all();bpy.ops.wm.save_as_mainfile(filepath=str(art/'AoiLaunch.blend'))
bpy.ops.export_scene.gltf(filepath=str(out/'aoi-launch.glb'),export_format='GLB',export_yup=True,export_apply=True)
