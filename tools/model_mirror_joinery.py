"""Rolled arched mirror frame, hardware and the room's painted panel door."""
import bpy,sys,math
from pathlib import Path
root=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(root/'tools'))
from blender_parts import material,box,cylinder,path,mesh,label,group
art=root/'artwork/mirror';out=root/'native/mirror'
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
brass=material('Aged champagne brass',(.48,.32,.16),.31,.79)
bead=material('Polished quarter bead',(.70,.49,.24),.23,.87)
back=material('Walnut return',(.14,.09,.049),.56)
rubber=material('Glazing gasket',(.027,.029,.024),.8)
def arch(w,h,d,expand=0):
    r=w/2+expand;spring=h/2-w/2
    points=[(-r,-d,-h/2-expand),(r,-d,-h/2-expand),(r,-d,spring)]
    for i in range(1,73):
        a=math.pi*i/72
        points.append((r*math.cos(a),-d,spring+r*math.sin(a)))
    return points
def mould(name,profile,m):
    layers=[arch(.69,1.47,d,e) for e,d in profile];n=len(layers[0]);v=[p for layer in layers for p in layer]
    faces=[]
    for j in range(len(layers)-1):
        for i in range(n):
            k=(i+1)%n
            faces.append((j*n+i,j*n+k,(j+1)*n+k,(j+1)*n+i))
    o=mesh(name,v,faces,m)
    for poly in o.data.polygons:poly.use_smooth=True
    return o
mould('Rebated wood backing',[(.026,-.019),(.029,-.015),(.029,.013),(.024,.018)],back)
mould('Cold-rolled band',[(.027,.008),(.027,.018),(.024,.022),(.019,.023),(.017,.020),(.007,.020),(.004,.017),(.003,.012)],brass)
mould('Beaded inner edge',[(.006,.015),(.006,.021),(.004,.024),(.002,.023),(.0003,.018)],bead)
mould('Slender glazing gasket',[(.001,.016),(-.0018,.016),(-.0024,.011)],rubber)
for x in [-.353,.353]:
    for z in [-.60,.26]:
        o=cylinder('Frame screw',(x,-.023,z),.0032,.003,bead,'Y',.0006,20)
        slit=box('Slot',(x,-.0246,z),(.0038,.0004,.0009),rubber,.0001);slit.rotation_euler.y=.49
# The glass itself is generated in-engine with exact frustum UV coordinates.
bpy.ops.wm.save_as_mainfile(filepath=str(art/'ArchedGlass.blend'))
group('ArchedFrame',list(bpy.context.scene.objects))
bpy.ops.export_scene.gltf(filepath=str(out/'arched-frame.glb'),export_format='GLB',export_yup=True,export_apply=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
paint=material('Satin painted grain',(.83,.84,.78),.72,image=art/'painted-wood.jpg')
edge=material('Painted edge bead',(.26,.30,.244),.53)
shade=material('Deep routing',(.125,.151,.13),.84)
ivory=material('Cream enamel',(.79,.77,.59),.27,.12)
legend=material('Kiln-fired number',(1,1,1),.33,.11,image=art/'number-seven.jpg')
metal=material('Door brass',(.55,.36,.16),.34,.74)
# Local x,y on the door become x,z in Blender. The skin covers the flat wood
# in the legacy shell and stays behind the existing functional lock and mail.
def face(name,x,z,width,height,depth,vertical,mat):
    d=-depth
    v=[(x-width/2,d,z-height/2),(x+width/2,d,z-height/2),(x+width/2,d,z+height/2),(x-width/2,d,z+height/2)]
    uv=[((p[2]+.18 if vertical else p[0]+.51),(p[0]+.43 if vertical else p[2]+.13)) for p in v]
    return mesh(name,v,[(0,1,2,3)],mat,uv)
for x in [-.412,.412]:
    face('Continuous stile',x,1.074,.151,2.143,.0012,True,paint)
for z,h in [(.091,.182),(.975,.230),(2.033,.218)]:
    face('Cross rail',0,z,.687,h,.0013,False,paint)
face('Full-height rebate',0,1.075,.974,2.143,-.0005,True,shade)
for z,h in [(.521,.674),(1.505,.821)]:
    face('Inset panel',0,z,.664,h,-.0001,True,paint)
    for x in [-.333,.333]:
        box('Raised field bead',(x,-.0042,z),(.011,.009,h+.010),edge,.0023)
    for b in [-1,1]:
        box('Mitred field bead',(0,-.0042,z+b*h*.5),(.674,.009,.011),edge,.0023)
face('Slim upper mid stile',0,1.507,.016,.806,.0025,True,paint)
box('Apartment number enamel',(0,-.006,1.984),(.10,.009,.046),ivory,.005)
label('Kiln-fired address',0,-.0108,1.984,.097,.045,legend,'front')
for x in [-.043,.043]:
    cylinder('Plaque fixing',(x,-.012,1.984),.0014,.002,metal,'Y',.00027,16)
# A narrow, real brass push plate softens the area around the handle.
box('Escutcheon plate',(-.374,-.003,1.043),(.056,.005,.167),metal,.009)
for z in [.971,1.114]:cylinder('Lock screw',(-.374,-.006,z),.0027,.002,metal,'Y',.0004,20)
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=str(art/'RoomSevenDoor.blend'))
group('PanelDoor',list(bpy.context.scene.objects))
bpy.ops.export_scene.gltf(filepath=str(out/'room-seven-door.glb'),export_format='GLB',export_yup=True,export_apply=True)
