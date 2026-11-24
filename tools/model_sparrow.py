"""Tree sparrow, seed hopper and roots of the folding wing rig. All dimensions in metres."""
import bpy,math,sys,random
from pathlib import Path
from math import pi,sin,cos
from mathutils import Vector
root=Path(__file__).resolve().parents[1];sys.path.insert(0,str(root/'tools'))
from blender_parts import material,mesh,group,rod,path,revolution,cylinder,box
art=root/'artwork/courtyard';out=root/'native/atmosphere'
bpy.ops.wm.read_factory_settings(use_empty=True);bpy.context.preferences.filepaths.save_version=0
skin=material('Chestnut cap and cheek bib',(1,1,1),.86,0,art/'sparrow-chestnut.jpg')
mantle=material('Streaked mantle and pale belly',(1,1,1),.88,0,art/'sparrow-mantle.jpg')
pennant=material('Individually edged remiges',(1,1,1),.79,0,art/'sparrow-remex.jpg')
cream=material('Warm ivory covert bars',(.57,.48,.32),.88)
hazel=material('Saddle coverts',(.215,.133,.076),.86)
dark=material('Keratin bill',(.047,.039,.035),.42)
lower=material('Lower mandible',(.18,.128,.083),.46)
eye=material('Glazed dark iris',(.009,.006,.004),.15)
skinleg=material('Rose brown foot scales',(.27,.156,.108),.69)
def shell(name,cen,radii,mat,bend=0):
    verts=[];faces=[];uv=[]
    for j in range(25):
        v=-pi/2+j*pi/24
        for i in range(49):
            a=i*2*pi/48
            xx=cos(v)*cos(a);yy=cos(v)*sin(a);zz=sin(v)
            verts.append((cen[0]+radii[0]*xx,cen[1]+radii[1]*yy*(1+.15*xx),cen[2]+radii[2]*zz+bend*xx))
            uv.append((i/48,j/24))
            k=len(verts)-1
            if i and j:faces.append((k-50,k-49,k,k-1))
    o=mesh(name,verts,faces,mat,uv)
    for f in o.data.polygons:f.use_smooth=True
    return o
def quill(name,a,b,width,side,mat,curve=.0022):
    a=Vector(a);b=Vector(b);side=Vector(side).normalized();tangent=(b-a).normalized()
    verts=[];faces=[];uv=[]
    for j in range(13):
        t=j/12
        w=width*max(.013,sin(pi*t)**.63)*(1+.25*t)
        p=a.lerp(b,t);p.z+=curve*sin(pi*t)
        for k in [-1,0,1]:
            q=p+side*w*k*(1+.13*k)
            if k:q.z-=w*.20
            verts.append(q);uv.append(((k+1)*.5,t))
        if j:
            k=3*j
            faces.extend([(k-3,k-2,k+1,k),(k-2,k-1,k+2,k+1)])
    o=mesh(name,verts,faces,mat,uv)
    for f in o.data.polygons:f.use_smooth=True
    return o
body=[shell('Breast',(-.002,0,.049),(.049,.026,.030),mantle,.014)]
for i in range(9):
    f=(i-4)/4
    body.append(quill('Notched tail feather',(-.034,.010*f,.047),(-.094+.009*abs(f),.017*f,.046+.003*f*f),.0045,(0,1,0),pennant))
for s in [-1,1]:
    ankle=(-.003,s*.012,.009)
    body+=[rod('Tarsus',(-.011,s*.012,.037),ankle,.00145,skinleg)]
    for j in [-1,0,1,2]:
        dx=.014-abs(j)*.001 if j<2 else -.010
        dy=j*.0045 if j<2 else -.002*s
        body.append(path('Articulated toe',[ankle,(ankle[0]+dx*.55,ankle[1]+dy*.52,.0056),(ankle[0]+dx,ankle[1]+dy,.0018),(ankle[0]+dx*1.07,ankle[1]+dy,.0009)],.00075,skinleg))
group('MantleAndFeet',body)
head=[shell('Crown',(.024,0,.077),(.027,.022,.0235),skin,.002)]
for s in [-1,1]:
    head.append(shell('Dark eye',(.035,s*.0218,.0814),(.00355,.00245,.00360),eye))
    head.append(shell('Reflecting iris',(.0358,s*.02398,.0823),(.00066,.00026,.00067),cream))
def mandible(upper,base,tip,mat):
    neck=[(.043,-.0074,.072),(.044,-.0045,base),(.044,.0045,base),(.043,.0074,.072)]
    a=mesh('Upper seed bill' if upper else 'Lower seed bill',neck+[(.064,0,tip)],[(0,1,4),(1,2,4),(2,3,4),(3,0,4),(3,2,1,0)],mat)
    for f in a.data.polygons:f.use_smooth=True
    return a
head+=[mandible(True,.079,.0698,dark),mandible(False,.065,.0691,lower)]
group('AlertHead',head,(.018,0,.065))
for s,name in [(-1,'Near'),(1,'Far')]:
    folded=[]
    folded.append(shell('Wing covert cushion',(-.009,s*.018,.054),(.037,.011,.014),mantle,.011))
    for i in range(9):
        t=i/8
        folded.append(quill('Stacked remex',(.011-t*.007,s*(.023+.002*t),.069-t*.010),(-.076+.028*t,s*(.014+.012*t),.044-.008*t),.0044,(0,s*.7,.72),pennant))
    for row in range(2):
        for i in range(6):
            t=i/5;x=.006-.036*t-.007*row
            a=(x+.006,s*(.020+.002*row),.071-.010*t-.005*row)
            b=(x-.008,s*(.024+.003*row),.063-.010*t-.005*row)
            folded.append(quill('Marginal covert',a,b,.0036,(.55,s*.38,.7),hazel,.001))
            tip=Vector(a).lerp(Vector(b),.68)
            folded.append(quill('Cream wing bar',tip,Vector(b)+Vector((-.0004,s*.0004,.0004)),.0025,(.4,s*.38,.85),cream,.0004))
    group('Folded'+name,folded,(.008,s*.017,.062))
    spread=[]
    for i in range(12):
        t=i/11
        a=(.010-.019*t,s*(.014+.022*(1-t)),.062)
        b=(-.004-.062*t,s*(.111-.050*t),.062-.008*t)
        spread.append(quill('Spread primary',a,b,.0058,(.93,s*.23,.04),pennant,.004))
    for i in range(10):
        t=i/9
        spread.append(quill('Spread coverts',(.013-.024*t,s*.013,.065),(-.001-.039*t,s*(.074-.021*t),.068),.006,(.96,s*.18,0),hazel,.003))
    group('Flying'+name,spread,(.008,s*.017,.062))
# Separate the station so an editor can inspect the full open/closed rig.
birdparts=list(bpy.context.scene.objects)
bpy.ops.file.pack_all()
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=str(out/'sparrow.glb'),export_format='GLB',use_selection=True,export_yup=True,export_apply=True)
glaze=material('Ash celadon',(.28,.42,.34),.25)
bare=material('Unglazed stoneware',(.32,.19,.108),.76)
brass=material('Brushed bronze',(.47,.31,.129),.33,.68)
glow=material('Wheat enamel',(.54,.42,.25),.55)
# Blender +x points indoors. Both troughs are linked with the side access tube.
tray=[revolution('Glazed drinking bowl',0,0,[(.003,.042),(.005,.059),(.020,.066),(.025,.067),(.027,.064),(.024,.061),(.010,.053),(.008,.009)],glaze)]
tray.append(revolution('Bare clay foot',0,0,[(0,.037),(.002,.041),(.006,.041)],bare))
for s in [-1,1]:
    tray.append(path('Sill wire bracket',[(.182,s*.104,-.012),(.166,s*.104,-.029),(.109,s*.079,-.038),(.030,s*.047,-.021),(-.003,s*.036,-.002)],.0024,brass))
    tray.append(cylinder('Bonded cork mounting pad',(.184,s*.104,-.012),.012,.006,bare,'X'))
tray.append(rod('Tubular perch',(-.035,-.101,.016),(-.035,.102,.016),.0041,bare))
for s in [-1,1]:tray.append(rod('Perch self support',(-.035,s*.059,.016),(-.009,s*.044,.003),.0026,brass))
tray.append(path('Sloping feed tube',[(.010,.050,.035),(.022,.076,.064),(.037,.104,.100),(.050,.119,.150),(.138,.180,.598),(.173,.184,.613),(.295,.184,.626),(.344,.184,.639)],.0076,brass))
tray.append(revolution('Indoor refill hopper',.344,.184,[(.628,.008),(.638,.012),(.668,.037),(.674,.039),(.676,.036),(.648,.010)],glow))
group('CeladonFeeder',tray)
bpy.ops.export_scene.gltf(filepath=str(out/'millet-hopper.glb'),export_format='GLB',use_selection=True,export_yup=True,export_apply=True)
bpy.ops.wm.save_as_mainfile(filepath=str(art/'TreeSparrow.blend'))
