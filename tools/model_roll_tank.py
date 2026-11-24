"""Original daylight inversion tank, perforated 35 mm leader and stainless spiral."""
import math,bpy,sys
from pathlib import Path
from math import pi,cos,sin
root=Path(__file__).resolve().parents[1];sys.path.insert(0,str(root/'tools'))
from blender_parts import material,box,cylinder,rod,path,mesh,rings,group
art=root/'artwork/film';art.mkdir(exist_ok=True,parents=True);out=root/'native/silver';out.mkdir(exist_ok=True,parents=True)
bpy.ops.wm.read_factory_settings(use_empty=True);bpy.context.preferences.filepaths.save_version=0
black=material('Ribbed brass-reinforced bakelite',(.026,.030,.027),.38)
zinc=material('Pressed zinc',(.47,.48,.43),.29,.74)
chrome=material('Stainless spiral',(.62,.64,.61),.25,.85)
red=material('Brick red tank lid',(.49,.085,.047),.43)
ivory=material('Ivory graduations',(.72,.69,.53),.55)
ink=material('Film base',(.105,.066,.048),.26,.13)
yellow=material('Ochre 135 canister',(.64,.40,.104),.55,.15)
olive=material('Forest enamel',(.079,.184,.15),.43,.20)
def ring(name,x,y,profile,mat,n=96):
    return rings(name,[[(x+r*cos(2*pi*i/n),y+r*sin(2*pi*i/n),z) for i in range(n)] for z,r in profile],mat)
def text(name,body,loc,size,mat,angle=0):
    bpy.ops.object.text_add(location=loc,rotation=(pi/2,0,angle));o=bpy.context.object;o.name=name;o.data.body=body;o.data.size=size;o.data.align_x='CENTER';o.data.extrude=.00006;o.data.materials.append(mat);return o
before=set(bpy.context.scene.objects)
ring('Tank body',0,0,[(.002,.050),(.006,.054),(.012,.055),(.095,.057),(.103,.060),(.118,.060),(.121,.056)],black)
for j in range(50):
    a=2*pi*j/50;r=.056
    rod('Grip flute',(r*cos(a),r*sin(a),.021),(r*cos(a),r*sin(a),.096),.0013,black)
for z in [.013,.098,.107,.113]:ring('Moulded ridge',0,0,[(z-.0008,.056),(z,.060),(z+.0016,.057)],black)
box('Tank shield',(0,-.057,.060),(.060,.005,.035),olive,.003)
text('Maker mark','ESTUARY',(0,-.060,.063),.0095,ivory)
text('Tank capacity','135   /   No. 7',(0,-.060,.051),.0047,ivory)
for i in range(6):
    z=.024+i*.0105;x=-.043;y=-.038
    o=box('Measuring mark',(x,y,z),(.001,.009 if i%2 else .014,.001),ivory,.0002);o.rotation_euler.z=.5
group('TankShell',[o for o in bpy.context.scene.objects if o not in before])
before=set(bpy.context.scene.objects)
ring('Retaining collar',0,0,[(.118,.055),(.120,.061),(.125,.062),(.130,.060),(.132,.053)],red)
ring('Light trap lid',0,0,[(.128,.051),(.132,.053),(.137,.049),(.140,.042),(.143,.036),(.145,.019)],black)
ring('Red agitator seal',0,0,[(.143,.017),(.146,.018),(.150,.015),(.152,.011)],red)
for j in range(46):
    a=j*2*pi/46;r=.060;box('Collar knurl',(r*cos(a),r*sin(a),.125),(.0024,.0024,.008),red,.0004)
group('InversionLid',[o for o in bpy.context.scene.objects if o not in before],(0,0,.120))
before=set(bpy.context.scene.objects)
for z in [.004,.040]:
    for k in range(4):
        points=[]
        for i in range(65):
            a=(i/64+k)*2*pi;r=.013+.0053*(k+i/64)
            points.append((r*cos(a),r*sin(a),z))
        path('Spiral film guide',points,.00095,chrome)
    for j in range(4):
        a=2*pi*j/4;rod('Spiral spacer',(.009*cos(a),.009*sin(a),z),(.032*cos(a),.032*sin(a),z),.001,chrome)
for j in range(4):
    a=j*pi/2;rod('Reel stanchion',(.013*cos(a),.013*sin(a),.004),(.013*cos(a),.013*sin(a),.040),.0012,chrome)
cylinder('Reel core',(0,0,.022),.009,.042,black,be=.0007)
group('SpiralReel',[o for o in bpy.context.scene.objects if o not in before])
before=set(bpy.context.scene.objects)
ring('135 cartridge',0,0,[(.001,.0125),(.002,.0135),(.004,.0125),(.036,.0125),(.038,.014),(.040,.013)],yellow,64)
for z in [.002,.037]:cylinder('Light trap crimp',(0,0,z),.0136,.0024,black,be=.00045)
cylinder('Rewind spindle',(0,0,.041),.0054,.0095,black)
box('Velvet slit',(.0115,-.006,.021),(.004,.008,.033),black,.0005)
for i in range(3):box('Code strip',(-.004+i*.003,-.0125,.013),(.0015,.001,.018),black,0)
text('Film speed','100',(0,-.013,.025),.007,black)
# Cut sprocket perforations into the physical leader rather than painting dots.
for i in range(20):
    x=.012+i*.00255;z=.020;y=-.007-.002*sin(i*.17)
    box('Film centre',(x,y,z),(.00258,.00024,.026),ink,0)
    for s in [-1,1]:
        box('Film edge',(x,y,z+s*.0169),(.00258,.00024,.00115),ink,0)
        if i%2:box('Perforation land',(x,y,z+s*.0147),(.00258,.00024,.0032),ink,0)
group('Roll135',[o for o in bpy.context.scene.objects if o not in before])
bpy.ops.file.pack_all();bpy.ops.wm.save_as_mainfile(filepath=str(art/'EstuaryTank.blend'))
bpy.ops.export_scene.gltf(filepath=str(out/'estuary-tank.glb'),export_format='GLB',export_yup=True,export_apply=True)
