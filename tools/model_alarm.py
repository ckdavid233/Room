"""Nagisa 07 wind-up clock. Pivoted minute, hour, alarm and second hands."""
import bpy,sys,math
from pathlib import Path
from math import pi,sin,cos
root=Path(__file__).resolve().parents[1];sys.path.insert(0,str(root/'tools'))
from blender_parts import material,box,cylinder,path,rod,mesh,rings,group
art=root/'artwork/clock';out=root/'native/clock'
bpy.ops.wm.read_factory_settings(use_empty=True);bpy.context.preferences.filepaths.save_version=0
enamel=material('Sage vitreous enamel',(.23,.38,.30),.30,.28)
brass=material('Oxidised spun brass',(.58,.42,.21),.32,.79)
chrome=material('Polished nickel rim',(.71,.72,.64),.19,.90)
black=material('Blackened steel',(.026,.037,.027),.42,.59)
ink=material('Blue-black hands',(.027,.064,.067),.35,.73)
cream=material('Strontium luminous enamel',(.63,.66,.41),.68)
orange=material('Brick seconds',(.45,.046,.023),.34,.3)
face=material('Letterpress dial',(1,1,1),.81,0,art/'nagisa-dial.jpg')
h=.091
def drum(name,profile,mat,res=130):
    return rings(name,[[(r*cos(i*2*pi/res),y,h+r*sin(i*2*pi/res)) for i in range(res)] for y,r in profile],mat)
drum('Deep drawn back case',[(.035,.057),(.032,.062),(.021,.065),(-.016,.065),(-.025,.062)],enamel)
drum('Rolled front bezel',[(-.021,.064),(-.026,.0648),(-.030,.063),(-.032,.061),(-.0321,.059)],brass)
rim=drum('Lens rim',[(-.031,.061),(-.0325,.0608),(-.033,.0603)],chrome)
import bmesh
bm=bmesh.new();bm.from_mesh(rim.data)
caps=[f for f in bm.faces if len(f.verts)>4]
bmesh.ops.delete(bm,geom=caps,context='FACES_ONLY')
bm.to_mesh(rim.data);bm.free()
v=[(0,-.033,h)]+[(.0596*cos(i*2*pi/160),-.033,h+.0596*sin(i*2*pi/160)) for i in range(160)]
uv=[(.5,.5)]+[(.5+.5*cos(i*2*pi/160),.5+.5*sin(i*2*pi/160)) for i in range(160)]
mesh('Enamel clock face',v,[(0,1+i,1+(i+1)%160) for i in range(160)],face,uv)
def hand(name,y,length,tail,w,mat,inset=False):
    pts=[(-w*.42,-tail),(-w*.70,-tail*.65),(-w*.37,length*.23),(-w*.63,length*.52),(0,length),(w*.63,length*.52),(w*.37,length*.23),(w*.70,-tail*.65),(w*.42,-tail)]
    obj=mesh(name+' blade',[(x,y,h+z) for x,z in pts],[tuple(reversed(range(len(pts))))],mat)
    items=[obj]
    if inset:
        items.append(mesh(name+' infill',[(0,y-.0001,h+length*.34),(-w*.29,y-.0001,h+length*.55),(0,y-.0001,h+length*.78),(w*.29,y-.0001,h+length*.55)],[(3,2,1,0)],cream))
    group(name,items,(0,y,h))
hand('AlarmHand',-.034,.052,.004,.0022,brass)
hand('HourHand',-.035,.032,.006,.0061,ink,True)
hand('MinuteHand',-.0365,.047,.0085,.0046,ink,True)
hand('SweepHand',-.038,.052,.013,.00145,orange)
cylinder('Hand pin',(0,-.0395,h),.0032,.0024,brass,'Y',.0005,44)
for s in [-1,1]:
    rod('Foot stem',(s*.036,-.002,.039),(s*.054,-.009,.004),.0035,brass)
    cylinder('Foot pad',(s*.055,-.010,.002),.005,.0035,black,be=.0006,verts=32)
    rod('Bell strut',(s*.027,.001,.139),(s*.047,.001,.176),.003,chrome)
    bell=rings('Spun bell',[[((r*cos(i*2*pi/72)),r*sin(i*2*pi/72),z) for i in range(72)] for z,r in [(-.008,.029),(-.005,.031),(.002,.029),(.010,.023),(.016,.011),(.017,.003)]],enamel)
    bell.location=(s*.049,.001,.172);bell.rotation_euler.y=s*.43
    cylinder('Bell cap',(s*.055,.001,.190),.0033,.0033,chrome,be=.0005)
path('Carry handle',[(-.038,.001,.155),(-.032,.001,.195),(-.021,.001,.206),(0,.001,.211),(.021,.001,.206),(.032,.001,.195),(.038,.001,.155)],.0025,brass)
hammer=[rod('Hammer spring',(0,.002,.149),(0,.002,.171),.0013,black),cylinder('Bell striker',(0,.002,.172),.004,.018,chrome,'X',.0008)]
group('Striker',hammer,(0,.002,.149))
for x in [-.023,.024]:
    cylinder('Winding arbor',(x,.035,h),.004,.010,brass,'Y')
    box('Wing key',(x,.044,h),(.026,.003,.010),brass,.002)
for a in [0,2.09,4.19]:
    cylinder('Cover screw',(.047*cos(a),.033,h+.047*sin(a)),.0024,.0016,chrome,'Y')
bpy.ops.file.pack_all();bpy.ops.wm.save_as_mainfile(filepath=str(art/'Nagisa07.blend'))
moving=['AlarmHand','HourHand','MinuteHand','SweepHand','Striker']
group('ClockworkCase',[o for o in bpy.context.scene.objects if o.type in ['MESH','CURVE'] and o.name not in moving])
bpy.ops.export_scene.gltf(filepath=str(out/'nagisa.glb'),export_format='GLB',export_yup=True,export_apply=True)
