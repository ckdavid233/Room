"""Open flying bridge with a quartermaster's wheel, wet compass and engine telegraph."""
import bpy,sys,math
from math import pi,sin,cos
from pathlib import Path
root=Path(__file__).resolve().parents[1];sys.path.insert(0,str(root/'tools'))
from blender_parts import material,mesh,box,path,cylinder,rod,group,revolution
art=root/'artwork/harbour';out=root/'native/harbour'
bpy.ops.wm.read_factory_settings(use_empty=True);bpy.context.preferences.filepaths.save_version=0
oak=material('Oiled teak',(.21,.092,.035),.46)
enamel=material('Trawler green enamel',(.081,.18,.14),.36,.25)
brass=material('Brushed brass',(.49,.306,.106),.31,.73)
black=material('Bakelite',(.032,.039,.032),.34)
paint=material('Deck cream',(.60,.57,.40),.50,.08)
red=material('Lubber line',(.54,.113,.052),.48)
chart=material('Compass rose',(1,1,1),.69,0,art/'bridge-compass.jpg')
static=[box('Instrument cowl',(.066,.318,.700),(.53,.160,.114),enamel,.014),box('Teak coaming',(.066,.345,.748),(.567,.105,.034),oak,.009)]
for s in [-1,1]:
 static.append(rod('Curved windscreen upright',(.066+s*.256,.31,.735),(.066+s*.248,.37,.976),.007,brass))
static.append(path('Curved windshield top rail',[(-.182,.37,.976),(-.065,.392,.99),(.18,.392,.99),(.314,.37,.976)],.0062,brass))
static.append(rod('Port side rail',(-.182,.37,.976),(-.212,-.095,.908),.0052,brass))
static.append(rod('Starboard side rail',(.314,.37,.976),(.336,-.095,.908),.0052,brass))
x=.056;y=.202;z=.764;r=.069
wheel=[]
for i in range(6):
 a=i*2*pi/6
 wheel.append(rod('Wheel spoke',(x,y,z),(x+r*cos(a),y,z+r*sin(a)),.0025,brass))
 wheel.append(rod('Teak grip',(x+.061*cos(a),y,z+.061*sin(a)),(x+.081*cos(a),y,z+.081*sin(a)),.0048,oak))
ring=[(x+r*cos(2*pi*i/72),y,z+r*sin(2*pi*i/72)) for i in range(73)]
wheel.append(path('Lathe-turned rim',ring,.0054,oak))
wheel.append(cylinder('Helm cap',(x,y-.002,z),.012,.014,brass,'Y'))
group('ShipsWheel',wheel,(x,y,z))
cx=.04;cy=.340;cz=.770
static.append(cylinder('Compass housing',(cx,cy,cz),.045,.025,brass))
verts=[(cx,cy,cz+.0131)]+[(cx+.041*cos(i*2*pi/80),cy+.041*sin(i*2*pi/80),cz+.0131) for i in range(80)]
uv=[(.5,.5)]+[(.5+.5*cos(i*2*pi/80),.5+.5*sin(i*2*pi/80)) for i in range(80)]
card=mesh('Compass card',verts,[(0,1+i,1+(i+1)%80) for i in range(80)],chart,uv)
group('CompassRose',[card],(cx,cy,cz+.0131))
static.append(box('Fixed lubber line',(cx,cy-.044,cz+.015),(.002,.010,.002),red,.0004))
static.append(cylinder('Telegraph housing',(.227,.291,.754),.029,.018,brass,'X'))
lever=[rod('Ahead lever',(.233,.291,.754),(.233,.291,.818),.0028,brass),cylinder('Palm grip',(.233,.291,.818),.0055,.022,black,'X')]
group('EngineLever',lever,(.233,.291,.754))
for i in range(5):
 a=(i-2)*.38
 static.append(box('Telegraph stop',(.237,.291+.031*sin(a),.754+.031*cos(a)),(.004,.002,.003),paint,.0004))
group('BridgeRail',static)
bpy.ops.file.pack_all();bpy.ops.wm.save_as_mainfile(filepath=str(art/'FlyingBridge.blend'))
bpy.ops.export_scene.gltf(filepath=str(out/'flying-bridge.glb'),export_format='GLB',export_yup=True)
