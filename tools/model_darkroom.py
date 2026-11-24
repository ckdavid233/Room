"""Author the portable enlarger and walnut workbench in Blender, in metres.

Run via blender --background --factory-startup --python tools/model_darkroom.py.
The .blend retains separate, editable parts. Only the game copy is batched.
"""
import bpy
from math import cos, sin, pi, radians
from mathutils import Vector
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
ART = ROOT / "artwork" / "darkroom"
OUT = ROOT / "native" / "archive"
OUT.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version = 0
import sys
sys.path.insert(0,str(Path(__file__).resolve().parent))
from blender_parts import material, assign, bevel, box, cylinder, rod, path, mesh, label, rings, revolution, rounded_ring


walnut=material("Oiled walnut",(.18,.082,.034),.40,image=ROOT/"native/desk_details/table_albedo.jpg")
oak=material("Honey edge band",(.205,.106,.047),.43)
steel=material("Brushed aluminium",(.42,.44,.42),.29,.78)
chrome=material("Lens mount chrome",(.52,.56,.55),.20,.91)
black=material("Wrinkle black enamel",(.024,.032,.031),.47,.44)
rubber=material("Black bellows",(.018,.020,.021),.77)
sage=material("Hammered sage enamel",(.176,.234,.192),.38,.29)
brass=material("Aged brass",(.39,.254,.112),.33,.78)
white=material("Ivory enamel",(.63,.62,.50),.38,.12)
traymat=material("Deep green enamel",(.056,.121,.112),.35,.18)
amber=material("Brown glass",(.135,.052,.018),.22,.13)
red=material("Safelight glass",(.48,.042,.017),.25,.12)
stock=material("Archive card",(.47,.37,.23),.89)
paper=material("Fibre paper",(.80,.77,.66),.85)
glass=material("Coated lens",(.064,.102,.108),.13,.65)
liquid=material("Tray liquid",(.133,.162,.144),.17,.23)
labels={n:material("Print "+n,(.6,.6,.6),.73,image=ART/"labels"/(n+".jpg"))
        for n in ["nameplate","developer","fixer","box","timer"]}


def screw(x,y,z,axis="Z"):
    cylinder("Slotted screw",(x,y,z),.0052,.002,chrome,axis,be=.0006,verts=18)
    if axis=="Z":box("Slot",(x,y,z+.0011),(.0069,.0011,.0002),rubber,0)
    else:box("Slot",(x,y-.0011,z),(.0069,.0003,.0011),rubber,0)

# The cabinet is a real framed carcass with an open lower shelf, book spines
# and recessed doors. Edge rounding creates the narrow highlights seen up close.
for x in [-.675,.675]:
    for y in [-.185,.185]:
        box("Tapered foot",(x,y,.10),(.045,.050,.20),oak,.004)
    box("Cabinet side",(x,0,.465),(.036,.452,.66),walnut,.004)
box("Cabinet back",(0,.211,.47),(1.32,.021,.65),walnut,.002)
for z in [.16,.435,.773]:
    box("Fixed shelf",(0,0,z),(1.35,.449,.026),walnut,.002)
box("Linoleum worktop",(0,0,.803),(1.45,.52,.051),oak,.006)
box("Inset working surface",(0,0,.830),(1.433,.507,.005),traymat,.003)
for x in [-.445,.005]:
    box("Sliding lower front",(x,-.222,.296),(.438,.021,.244),walnut,.004)
    box("Recessed pull",(x+.165,-.236,.34),(.048,.007,.017),black,.003)
    box("Polished lip",(x+.165,-.242,.335),(.047,.006,.004),brass,.001)
for i in range(6):
    x=-.59+i*.090
    box("Cloth archive binder",(x,-.022,.603),(.081,.34,.30),[stock,traymat,white][i%3],.003)
    box("Spine docket",(x,-.195,.642),(.05,.003,.098),paper,.001)
    cylinder("Ring pull",(x,-.197,.536),.010,.003,black,"Y",.0004,20)
for i in range(3):
    z=.474+i*.083
    box("Fibre paper carton",(.359,-.014,z),(.473,.342,.077),stock,.0035)
    box("Telescoping lid",(.359,-.014,z+.03),(.478,.348,.023),oak,.002)
    label("Paper stock label",.355,-.187,z-.005,.144,.041,labels["box"])
# Enlarger column, elevation carriage, bellows and optically coated lens barrel.
ex=-.386
box("Baseboard",(ex,-.007,.849),(.47,.409,.03),white,.005)
box("Column shoe",(ex,.151,.876),(.107,.093,.027),black,.004)
for x in [ex-.038,ex+.038]:
    for y in [.122,.180]:screw(x,y,.890)
for x in [ex-.021,ex+.021]:
    cylinder("Chrome elevation rail",(x,.153,1.185),.010,.61,chrome)
box("Rack",(ex,.167,1.183),(.021,.019,.615),black,.002)
box("Rail crown",(ex,.151,1.499),(.089,.063,.026),sage,.005)
box("Sliding carriage",(ex,.145,1.308),(.108,.081,.116),sage,.008)
box("Cantilever arm",(ex,.046,1.329),(.067,.21,.054),sage,.006)
for x in [ex-.078,ex+.078]:
    cylinder("Elevation handwheel",(x,.143,1.308),.040,.028,rubber,"X",.002)
    cylinder("Axle cap",(x+(.015 if x>ex else -.015),.143,1.308),.016,.005,brass,"X")
    for i in range(18):
        a=2*pi*i/18
        cylinder("Handwheel flute",(x,.143+.039*cos(a),1.308+.039*sin(a)),.003,.023,black,"X",.0004,10)
ey=-.052
revolution("Condenser hood",ex,ey,[(1.312,.082),(1.326,.100),(1.405,.105),(1.457,.084),(1.485,.044),(1.491,.023)],sage)
for i in range(3):
    cylinder("Vented head rim",(ex,ey,1.466+i*.007),.062-i*.006,.004,black)
box("Negative stage",(ex,ey,1.308),(.200,.176,.025),black,.005)
box("Carrier pull",(ex,ey-.102,1.309),(.070,.045,.009),brass,.0025)
bellows=[]
for i in range(17):
    k=i/16
    w=.095+.052*k+(.016 if i%2 else 0)
    bellows.append(rounded_ring(ex,ey,1.174+.114*k,w,w*.90,.008))
rings("Pleated focusing bellows",bellows,rubber,False)
box("Lensboard",(ex,ey,1.171),(.115,.105,.012),black,.003)
for z,r,dep,m in [(1.159,.041,.018,chrome),(1.140,.038,.022,black),(1.124,.040,.012,chrome),(1.115,.038,.011,rubber),(1.109,.027,.003,glass)]:
    cylinder("Fifty millimetre lens",(ex,ey,z),r,dep,m)
label("Head maker engraving",ex,ey-.106,1.374,.109,.043,labels["nameplate"])
for x in [ex-.057,ex+.057]:screw(x,ey-.103,1.374,"Y")
path("Mains lead",[(ex+.063,.012,1.42),(ex+.112,.086,1.377),(ex+.077,.183,1.16),(ex+.090,.202,.876),(-.12,.201,.84),(.35,.222,.84),(.67,.192,.831)],.0043,rubber)
# Four masking blades and scale along the maple easel.
box("Enlarging easel",(ex,ey-.022,.872),(.287,.222,.012),rubber,.003)
box("Paper under blades",(ex,ey-.022,.880),(.26,.195,.004),paper,.001)
for dx in [-.133,.133]:box("Side masking blade",(ex+dx,ey-.022,.884),(.012,.205,.004),steel,.0008)
for dy in [-.099,.099]:box("Hinged masking blade",(ex,ey-.022+dy,.887),(.276,.009,.004),steel,.0006)
for i in range(19):box("Scale graduation",(ex-.111+i*.012,ey-.124,.8893),(.001,.003 if i%3 else .005,.0005),black,0)
# Rounded photographic tray with sloping walls, rolled lip and a shallow bath.
def tray(x,y,w,d,z,mat):
    levels=[(z,w*.88,d*.83),(z+.007,w*.9,d*.86),(z+.044,w,d),(z+.047,w+.004,d+.004),
            (z+.049,w-.006,d-.006),(z+.044,w-.012,d-.012),(z+.010,w*.865,d*.81)]
    rings("Sloping enamel tray",[rounded_ring(x,y,zz,ww,dd,.021) for zz,ww,dd in levels],mat,False)
    mesh("Reflecting bath",rounded_ring(x,y,z+.025,w*.92-.010,d*.90-.010,.017),[tuple(range(24))],liquid)
tray(.042,-.086,.287,.235,.833,white)
tray(.388,-.092,.298,.229,.833,traymat)
for i,x in enumerate([.280,.405]):
    y=.132
    revolution("Amber solution bottle",x,y,[(.833,.043),(.84,.052),(.995,.052),(1.023,.042),(1.037,.023),(1.064,.019)],amber)
    cylinder("Ribbed bottle cap",(x,y,1.071),.025,.031,rubber)
    label("Bath identification",x,y-.053,.925,.079,.069,labels[["developer","fixer"][i]])
# Clockwork timer, red pointer hand and a mechanical dial.
box("Timer housing",(-.060,.125,.943),(.168,.094,.198),sage,.013)
cylinder("Timer bezel",(-.060,.071,.956),.071,.017,chrome,"Y",.002)
label("Timer face",-.060,.061,.956,.138,.138,labels["timer"])
rod("Timer pointer",(-.060,.057,.956),(-.087,.057,1.003),.0022,black)
cylinder("Winding knob",(-.060,.051,.956),.013,.014,rubber,"Y")
box("Bakelite push switch",(-.061,.121,1.049),(.063,.04,.011),rubber,.002)
# A pair of spring tongs, drying line with six pegs, shaded safelight.
for x in [.528,.547]:
    path("Print tongs",[(x,-.17,.840),(x+.018,-.088,.848),(x+.019,-.012,.850)],.0032,steel)
    box("Tong tip",(x,-.168,.844),(.011,.027,.008),rubber,.002)
for x in [-.623,.623]:
    cylinder("Drying line anchor",(x,.193,2.10),.017,.025,brass,"Y")
path("Waxed drying line",[(-.623,.176,2.10),(0,.164,2.076),(.623,.176,2.10)],.0022,rubber)
for x in [-.51,-.34,-.084,.084,.34,.51]:
    z=2.076+(abs(x)/.623)**2*.024
    for y in [.151,.160]:box("Beech drying peg",(x,y,z-.011),(.012,.007,.043),oak,.002)
    cylinder("Peg spring",(x,.155,z-.004),.004,.014,steel,"X",.0003,12)
box("Safelight backing",(-.568,.215,1.753),(.193,.042,.12),black,.007)
box("Safelight lens",(-.568,.177,1.750),(.152,.046,.081),red,.013)
box("Safelight visor",(-.568,.166,1.802),(.197,.13,.013),black,.003)
for x in [-.628,-.588,-.548,-.508]:rod("Lamp guard",(x,.150,1.714),(x,.149,1.788),.002,steel)
path("Safelight cable",[(-.486,.204,1.745),(-.458,.210,1.724),(-.451,.212,1.51),(-.473,.211,1.28),(-.475,.211,.82)],.003,rubber)
# Keep editable originals in Blender and export a draw-call-batched runtime asset.
ART.mkdir(exist_ok=True,parents=True)
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=str(ART/"Enlarger.blend"))
bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.convert(target='MESH')
groups={}
for obj in list(bpy.context.scene.objects):
    if obj.type=='MESH':
        groups.setdefault(obj.data.materials[0].name,[]).append(obj)
for name,items in groups.items():
    bpy.ops.object.select_all(action='DESELECT')
    for item in items:item.select_set(True)
    bpy.context.view_layer.objects.active=items[0]
    bpy.ops.object.join()
    items[0].name=name.replace(" ","_")
bpy.ops.export_scene.gltf(filepath=str(OUT/"enlarger.glb"),export_format='GLB',export_yup=True,export_apply=True)
