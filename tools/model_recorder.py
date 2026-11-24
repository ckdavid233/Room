"""Model the portable tape recorder, its spools and separate transport keys."""
import bpy, sys
from math import sin, cos, pi
from pathlib import Path
from mathutils import Vector
sys.path.insert(0,str(Path(__file__).resolve().parent))
from blender_parts import material, box, cylinder, rod, path, label, rounded_ring, rings, group
root=Path(__file__).resolve().parents[1]
art=root/"artwork"/"recorder"
out=root/"native"/"soundroom"
out.mkdir(parents=True,exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
enamel=material("Spruce enamel",(.089,.112,.104),.44,.31)
iron=material("Graphite anodized",(.040,.047,.045),.39,.57)
black=material("Rubber",(.014,.016,.015),.81)
chrome=material("Edge polish",(.46,.49,.46),.22,.80)
alum=material("Brushed faceplate",(.37,.40,.37),.36,.69)
bone=material("Bone nylon",(.68,.64,.53),.50)
rust=material("Vermilion key",(.51,.092,.048),.38)
clear=material("Dark cassette shell",(.081,.101,.088),.29,.21)
tape=material("Chrome ferric tape",(.098,.049,.034),.33,.29)
fabric=material("Woven strap",(.153,.126,.075),.9)
face=material("Recorder silkscreen",(1,1,1),.45,.10,art/"field-panel.jpg")
idx=material("Cassette index",(1,1,1),.77,0,art/"cassette-index.jpg")
def body(name,x,y,z,w,d,height,r,mat):
    return rings(name,[rounded_ring(x,y,z,w,d,r),rounded_ring(x,y,z+.001,w+.001,d+.001,r),
                       rounded_ring(x,y,z+height-.001,w+.001,d+.001,r),rounded_ring(x,y,z+height,w,d,r)],mat,False)
body("Shockproof shell",0,0,0,.223,.142,.027,.012,black)
body("Belt edge",0,0,.005,.226,.144,.014,.009,iron)
body("Upper face",0,0,.025,.222,.142,.006,.008,enamel)
label("Printed face",0,0,.0312,.211,.131,face,"top")
# A shallow inset door, lifted rim, transparent openings over the tape spools.
bx=-.034;by=.001
body("Cassette door",bx,by,.0314,.131,.076,.004,.006,alum)
body("Smoked cassette housing",bx,by,.035,.125,.070,.002,.004,clear)
label("Handwritten index",bx,by+.017,.0375,.101,.023,idx,"top")
for x in [bx-.039,bx+.039]:
    cylinder("Tape pack",(x,by-.009,.038),.016,.0015,tape,be=.0002)
    cylinder("Spool aperture",(x,by-.009,.0388),.009,.0013,black,be=.0002)
for s,x in enumerate([bx-.039,bx+.039]):
    y=by-.009
    objs=[cylinder("Six lug hub",(x,y,.040),.0064,.0014,bone,be=.0003,verts=32)]
    for j in range(6):
        a=2*pi*j/6
        o=box("Drive tooth",(x+.0069*cos(a),y+.0069*sin(a),.0406),(.0027,.0024,.0014),bone,.00038)
        o.rotation_euler.z=a
        objs.append(o)
    objs.append(cylinder("Pinion",(x,y,.041),.0022,.0012,iron,be=.0001,verts=20))
    group(["ReelLeft","ReelRight"][s],objs,(x,y,.040))
for x in [bx-.057,bx+.057]:
    for y in [by-.029,by+.029]:
        cylinder("Cassette screw",(x,y,.0381),.0016,.0007,chrome,be=.0001,verts=16)
for i in range(11):
    y=-.019+i*.0032
    extent=.031*(.70+.30*sin(i*pi/10))
    box("Perforated grille",(.065,y,.0317),(extent,.0012,.0006),black,.00045)
# REC and PLAY have independent transform origins; the other three stay in the body batch.
for i in range(5):
    x=-.086+i*.0276
    key=box("Transport key",(x,-.044,.0326),(.0235,.013,.007),rust if i==0 else alum,.0015)
    ribs=[box("Key milling",(x,-.047+j*.00165,.0363),(.018,.00036,.00031),iron,.0001) for j in range(3)]
    if i<2:group(["RecordKey","PlayKey"][i],[key,*ribs],(x,-.044,.0326))
for x in [.055,.088]:
    cylinder("Knurled dial",(x,-.044,.035),.0086,.008,black,be=.0006,verts=36)
    for i in range(16):
        a=i*2*pi/16
        o=box("Dial flute",(x+.0085*cos(a),-.044+.0085*sin(a),.036),(.0012,.001,.005),iron,.0003)
        o.rotation_euler.z=a
    box("Zero mark",(x,-.039,.0395),(.00085,.004,.0006),bone,.0002)
for x in [-.10,.10]:
    for y in [-.06,.06]:
        cylinder("Case fastener",(x,y,.0318),.0019,.0007,alum,be=.0001,verts=16)
        box("Slotted head",(x,y,.0323),(.0025,.0004,.0002),black,0)
for x in [-.100,-.074,.073,.10]:
    box("Rubber foot",(x,.042 if x<0 else -.042,.0001),(.013,.013,.003),black,.001)
# Wrist loop anchored in a plated D-ring.
for y in [.027,.042]:
    cylinder("Strap pin",(.114,y,.019),.002,.010,chrome,"Y",.0002,20)
path("Strap bale",[(.109,.023,.019),(.118,.024,.019),(.118,.046,.019),(.109,.047,.019)],.00125,chrome)
for sep in [-.0016,0,.0016]:
    path("Waxed wrist loop",[(.117,.032+sep,.020),(.139,.051+sep,.008),(.166,.064+sep,.0025),
          (.177,.052+sep,.0025),(.152,.036+sep,.0023),(.126,.034+sep,.011),(.117,.036+sep,.019)],.0014,fabric)
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=str(art/"Field07.blend"))
moving={"ReelLeft","ReelRight","RecordKey","PlayKey"}
static=[o for o in bpy.context.scene.objects if o.name not in moving and o.type in {'MESH','CURVE'}]
group("RecorderShell",static)
bpy.ops.export_scene.gltf(filepath=str(out/"field07.glb"),export_format='GLB',export_yup=True,export_apply=True)
