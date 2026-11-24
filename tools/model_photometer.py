"""An original mechanical reflected-light meter and 18 percent reference card."""
from pathlib import Path
import bpy,sys,math
root=Path(__file__).resolve().parents[1];sys.path.insert(0,str(root/'tools'))
from blender_parts import material,box,cylinder,rod,mesh,rings,rounded_ring,label,group
art=root/'artwork/lighting';out=root/'native/lighting'
bpy.ops.wm.read_factory_settings(use_empty=True);bpy.context.preferences.filepaths.save_version=0
metal=material('Brushed nickel silver',(.53,.50,.40),.34,.76)
dark=material('Vulcanite leatherette',(.020,.030,.026),.78)
tan=material('Saddle leather',(.22,.087,.039),.66)
brass=material('Nickeled brass',(.43,.28,.12),.27,.72)
ink=material('Graphite enamel',(.025,.037,.030),.40,.21)
red=material('Lacquered galvanometer needle',(.54,.052,.021),.31,.25)
dial=material('Lithographed paper dial',(1,1,1),.75,0,art/'photometer-dial.jpg')
card=material('Neutral N18 target',(1,1,1),.97,0,art/'gray-card.jpg')
rag=material('Rag paper edge',(.65,.63,.54),.92)
def outline(name,levels,mat):
    return rings(name,[rounded_ring(0,0,z,w,h,r) for z,w,h,r in levels],mat)
outline('Leather half case',[(.0004,.077,.111,.011),(.002,.080,.114,.012),(.009,.081,.115,.012)],tan)
outline('Nickel chassis',[(.006,.075,.11,.010),(.007,.077,.112,.011),(.025,.077,.112,.011),(.027,.074,.110,.010)],metal)
outline('Inset leatherette',[(.009,.0775,.1125,.011),(.010,.078,.113,.011),(.021,.078,.113,.011),(.022,.0775,.112,.011)],dark)
for x in [-.030,.030]:
    for y in [-.047,.047]:
        cylinder('Slot head nickel screw',(x,y,.0275),.0019,.0012,metal,be=.0002,verts=24)
        box('Screw slot',(x,y,.02815),(.0026,.00043,.0001),ink,0)
box('Dial bezel',(0,.010,.0277),(.069,.044,.003),brass,.0023)
box('Black inner rim',(0,.010,.0292),(.066,.041,.0015),ink,.0015)
label('Galvanometer scale',0,.010,.03005,.063,.0371,dial,'top')
pivot=(0,-.0085,.031)
needle=mesh('Pointer',[(-.00065,-.0085,.0311),(.00065,-.0085,.0311),(.00025,.0223,.0318),(-.00025,.0223,.0318)],[(0,1,2,3)],red)
group('MeterNeedle',[needle],pivot)
cylinder('Jewel cap',pivot,.0026,.0016,metal,be=.00036,verts=32)
for i in range(12):
    y=-.041+i*.0019
    rod('Selenium cell louvers',(-.026,y,.0278),(.026,y,.0278),.00075,ink)
for x in [-.032,.032]:
    rod('Cell keeper',(x,-.046,.0278),(x,-.018,.0278),.001,metal)
rod('Wrist strap lug',(.039,-.043,.008),(.039,-.032,.008),.0016,brass)
strap=[(.039,-.040,.007),(.051,-.039,.003),(.072,-.045,.0017),(.096,-.043,.0014),(.101,-.039,.0015),(.100,-.035,.0018),(.082,-.036,.0013),(.059,-.032,.0013),(.04,-.034,.004)]
from blender_parts import path
path('Leather lanyard',strap,.00135,tan)
cx,cy=-.125,.028
box('Grey card edge',(cx,cy,.0013),(.147,.103,.0023),rag,.001)
label('N18 reflectance',cx,cy,.00251,.146,.102,card,'top')
bpy.ops.file.pack_all();bpy.ops.wm.save_as_mainfile(filepath=str(art/'NamiLightMeter.blend'))
group('MeterAndReference',[o for o in bpy.context.scene.objects if o.type in ['MESH','CURVE'] and o.name!='MeterNeedle'])
bpy.ops.export_scene.gltf(filepath=str(out/'nami-meter.glb'),export_format='GLB',export_yup=True,export_apply=True)
