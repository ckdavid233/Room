"""Blender source for the tea trolley, hand-thrown ware and pouring kettle.

Dimensions are metres. Movable objects use pivots at a pour vessel's foot, at
the mid-height of the carried cup, or at the actual pivot of the gauge needle.
"""
import bpy,sys
from math import pi,sin,cos,atan2
from mathutils import Vector
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from blender_parts import material,box,cylinder,rod,path,label,mesh,group,rounded_ring,rings
root=Path(__file__).resolve().parents[1]
art=root/"artwork/tea"; out=root/"native/tea"
out.mkdir(parents=True,exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
oak=material("Oiled oak",(.36,.21,.09),.49,image=root/"native/desk_details/table_albedo.jpg")
bronze=material("Aged brass",(.41,.285,.14),.32,.72)
black=material("Stove enamel",(.031,.042,.039),.37,.54)
pad=material("Hot plate",(.021,.024,.023),.69,.21)
copper=material("Hammered copper",(.53,.244,.117),.31,.71,art/"copper-color.jpg")
tree=copper.node_tree
principle=tree.nodes.get("Principled BSDF")
norm=tree.nodes.new("ShaderNodeTexImage")
norm.image=bpy.data.images.load(str(art/"copper-normal.png"))
norm.image.colorspace_settings.name="Non-Color"
normal=tree.nodes.new("ShaderNodeNormalMap")
normal.inputs["Strength"].default_value=.84
tree.links.new(norm.outputs["Color"],normal.inputs["Color"])
tree.links.new(normal.outputs["Normal"],principle.inputs["Normal"])
channels=tree.nodes.new("ShaderNodeTexImage")
channels.image=bpy.data.images.load(str(art/"copper-orm.png"))
channels.image.colorspace_settings.name="Non-Color"
split=tree.nodes.new("ShaderNodeSeparateColor")
tree.links.new(channels.outputs["Color"],split.inputs["Color"])
tree.links.new(split.outputs["Green"],principle.inputs["Roughness"])
tree.links.new(split.outputs["Blue"],principle.inputs["Metallic"])
steel=material("Spun steel",(.54,.57,.53),.29,.80)
wire=material("Perforated steel",(.34,.37,.31),.46,.62)
bone=material("Ivory enamel",(.66,.61,.46),.42,.17)
dark=material("Charred timber",(.083,.057,.036),.53,.06)
glaze=material("Iron fleck celadon",(.7,.8,.7),.25,image=art/"celadon.jpg")
unglazed=material("Unglazed iron foot",(.37,.22,.12),.83)
tin=[material("Lacquer sage",(.18,.26,.20),.36,.40),material("Lacquer wine",(.27,.13,.107),.35,.38),material("Lacquer straw",(.40,.32,.17),.42,.36)]
labels=[material("Ink "+n,(1,1,1),.81,image=art/(n+".jpg")) for n in ["jasmine","oolong","black"]]
dial=material("Temperature dial",(1,1,1),.62,image=art/"thermometer.jpg")
red=material("Thermometer vermilion",(.45,.065,.039),.39,.25)
cloth=material("Tea towel",(.66,.61,.48),.89,image=root/"native/surfaces/linen-color.jpg")
def shell(name,at,profile,mat,segments=80,irregular=False):
    cx,cy,cz=at
    vs=[];uv=[];faces=[]
    maximum=max(z for z,r in profile)
    for j,(z,r) in enumerate(profile):
        for i in range(segments+1):
            t=2*pi*i/segments
            variance=1.+(.004*sin(3*t+.6)+.002*sin(7*t+2*z)) if irregular else 1.
            vz=z+(.00045*sin(t*3+.7)*min(1,z/.055) if irregular else 0)
            vs.append((cx+r*cos(t)*variance,cy+r*sin(t)*variance,cz+vz))
            uv.append((i/segments,min(1,z/maximum)))
            if j and i:
                k=j*(segments+1)+i
                faces.append((k-segments-2,k-segments-1,k,k-1))
    o=mesh(name,vs,faces,mat,uv)
    for poly in o.data.polygons:poly.use_smooth=True
    return o
def tube(name,points,radii,mat,inside,segments=28):
    pts=[Vector(p) for p in points]
    layers=[]
    for i,p in enumerate(pts):
        tangent=(pts[min(len(pts)-1,i+1)]-pts[max(0,i-1)]).normalized()
        up=Vector((0,1,0)); n=tangent.cross(up).normalized()
        row=lambda r:[tuple(p+r*(cos(j*2*pi/segments)*up+sin(j*2*pi/segments)*n)) for j in range(segments)]
        layers.append(row(radii[i]))
    last_inner=[tuple(pts[-1]+(Vector(q)-pts[-1])*.79) for q in layers[-1]]
    throat=(pts[-2]-pts[-1]).normalized()*.010
    end=[tuple(Vector(q)+throat) for q in last_inner]
    o=rings(name,layers+[last_inner,end],mat)
    o.data.materials.append(inside)
    for poly in list(o.data.polygons)[-(segments+1):]:poly.material_index=1
    return o
def valance(name,p,w,d,z,h,r,mat):
    obj=rings(name,[rounded_ring(*p,z,w,d,r),rounded_ring(*p,z+.002,w+.003,d+.003,r),
                       rounded_ring(*p,z+h-.002,w+.003,d+.003,r),rounded_ring(*p,z+h,w,d,r)],mat,False)
    uv=obj.data.uv_layers.new()
    for face in obj.data.polygons:
        for i in face.loop_indices:
            vertex=obj.data.vertices[obj.data.loops[i].vertex_index].co
            if abs(face.normal.z)>.7:uv.data[i].uv=(vertex.x*.92+.48,vertex.y*1.47+.41)
            else:uv.data[i].uv=((vertex.x+vertex.y)*.89+.44,vertex.z*2.1)
    return obj
def grouped(name,fn,origin):
    before=set(bpy.context.scene.objects)
    fn()
    items=[o for o in bpy.context.scene.objects if o not in before]
    return group(name,items,origin)
def disk_label(name,x,y,z,r,mat):
    vs=[(x,y,z)];uv=[(.5,.5)];faces=[]
    for j in range(73):
        t=j*2*pi/72
        vs.append((x+r*cos(t),y+r*sin(t),z))
        uv.append((.5+.5*cos(t),.5+.5*sin(t)))
        if j:faces.append((0,j,j+1))
    return mesh(name,vs,faces,mat,uv)
def curved_label(x,y,z,r,wangle,h,mat):
    v=[];uv=[];faces=[]
    for j in range(2):
        for i in range(29):
            a=-pi/2+(i/28-.5)*wangle
            v.append((x+r*cos(a),y+r*sin(a),z+h*j));uv.append((i/28,j))
            if j and i:
                k=j*29+i;faces.append((k-30,k-29,k,k-1))
    return mesh("Letterpress band",v,faces,mat,uv)
TOP=.776
# Steam-bent rim, recessed lower tray, turned legs and brass cuffed castors.
valance("Raised working top",(0,0),.80,.393,TOP-.030,.030,.027,oak)
valance("Lower tray",(0,.01),.758,.348,.236,.018,.020,oak)
for side in [-1,1]:
    for y in [-.143,.144]:
        x=side*.346
        shell("Tapered post",(x,y,.054),[(0,.015),(.015,.019),(.155,.016),(.20,.022),(.643,.023),(.681,.026),(.699,.025)],oak,40)
        cylinder("Brass socket",(x,y,.068),.019,.025,bronze,be=.0015)
        box("Castor fork",(x,y,.041),(.028,.023,.036),bronze,.003)
        cylinder("Castor",(x,y,.024),.023,.018,pad,"Y",.002,28)
        cylinder("Pin",(x,y-.010,.024),.005,.003,bronze,"Y",.0004,20)
    rod("Side tray keeper",(side*.381,-.153,TOP+.025),(side*.381,.152,TOP+.025),.0045,bronze)
    for y in [-.147,.145]:rod("Keeper post",(side*.381,y,TOP),(side*.381,y,TOP+.025),.003,bronze)
box("Rear apron",(0,.166,TOP-.066),(.688,.021,.082),oak,.004)
box("Warming drawer",(0,-.151,TOP-.080),(.636,.053,.086),oak,.005)
for x in [-.065,.065]:rod("Pull boss",(x,-.177,TOP-.079),(x,-.196,TOP-.079),.004,bronze)
rod("Brass pull",(-.065,-.197,TOP-.079),(.065,-.197,TOP-.079),.0048,bronze)
for i in range(3):
    for j in range(3):
        shell("Reserve saucer",(-.19+i*.158,.01,.257+j*.008),
              [(0,.019),(.002,.035),(.006,.058),(.010,.060),(.011,.058),(.005,.035),(.004,0)],glaze,48,True)
for i in range(3):
    box("Folded cloth",(.241,.033,.26+i*.016),(.132,.162,.017),cloth,.007)
    for strip in [-.048,-.042,.049]:
        box("Woven selvedge",(.241+strip,.033,.269+i*.016),(.0015,.148,.0007),tin[0],0)
# Mains and heating ring.
kx,ky,kz=-.205,.007,.804
cylinder("Insulated burner",(kx,ky,.787),.095,.019,black,be=.003)
for r,m in [(.085,bronze),(.080,pad),(.066,black),(.054,pad)]:
    cylinder("Concentric hot plate",(kx,ky,.799),r,.0037,m,be=.0006)
path("Braided lead",[(kx,.081,.788),(kx-.049,.161,.787),(-.317,.177,.769),(-.319,.193,.645),(-.339,.197,.58),(-.365,.231,.574)],.003,pad)
# A real gooseneck with a wall thickness and visible throat.
def kettle():
    shell("Spun kettle",(kx,ky,kz),[(0,.055),(.003,.067),(.009,.070),(.031,.077),(.071,.077),(.103,.066),(.119,.054),(.123,.050),(.123,.044),(.115,.046)],copper,112)
    for z,r in [(.009,.071),(.119,.054)]:shell("Rolled seam",(kx,ky,kz),[(z-.0016,r-.0004),(z,r+.0011),(z+.0016,r-.0004)],bronze,84)
    shell("Turned lid",(kx,ky,kz),[(.120,.050),(.123,.055),(.126,.054),(.131,.047),(.134,.030),(.135,.012),(.135,0)],black,96)
    for i in range(3):cylinder("Steam vent",(kx-.024+i*.0065,ky+.015,kz+.133),.00165,.002,pad,be=0,verts=14)
    shell("Lid knob",(kx-.006,ky+.006,kz+.133),[(0,.009),(.009,.008),(.015,.014),(.022,.015),(.025,.011),(.025,0)],dark,48)
    shape=[(.057,.042,.014),(.075,.039,.014),(.086,.038,.011),(.097,.039,.009),(.109,.049,.008),(.114,.067,.0078),
           (.114,.092,.0076),(.115,.115,.0073),(.121,.137,.0070),(.133,.150,.0069),(.146,.154,.0067)]
    tube("Rolled gooseneck",[(kx+x,ky-.006,kz+z) for x,z,r in shape],[r for x,z,r in shape],copper,black)
    for z in [.039,.106]:
        box("Handle boss",(kx-.068,ky,kz+z),(.025,.021,.014),bronze,.003)
    path("Handle top cradle",[(kx-.065,ky,kz+.105),(kx-.085,ky,kz+.122),(kx-.111,ky,kz+.119)],.006,bronze)
    path("Handle lower cradle",[(kx-.068,ky,kz+.037),(kx-.088,ky,kz+.026),(kx-.109,ky,kz+.037)],.006,bronze)
    path("Walnut loop grip",[(kx-.101,ky,kz+.119),(kx-.115,ky,kz+.110),(kx-.124,ky,kz+.082),(kx-.120,ky,kz+.054),(kx-.109,ky,kz+.038)],.010,dark)
    cylinder("Gauge bezel",(kx+.020,ky-.020,kz+.134),.0156,.0052,bronze,be=.001)
    disk_label("Thermometer face",kx+.020,ky-.020,kz+.1370,.0140,dial)
grouped("TeaKettle",kettle,(kx,ky,kz))
needle=box("GaugeNeedle",(kx+.0254,ky-.020,kz+.1376),(.0118,.00082,.00055),red,.00023)
group("GaugeNeedle",[needle],(kx+.020,ky-.020,kz+.1376))
# Glazed pot, pierced basket and one tasting cup are independent game objects.
bx,by,bz=.054,.001,TOP+.003
def pot():
    shell("Stoneware teapot",(bx,by,bz),[(0,.026),(.003,.034),(.007,.035),(.018,.043),(.034,.052),(.054,.056),
          (.074,.050),(.082,.045),(.084,.043),(.084,.039),(.081,.038),(.071,.045),(.052,.050),(.023,.037),(.011,.026),(.011,0)],glaze,112,True)
    tube("Teapot lip",[(bx+.042,by,bz+.040),(bx+.059,by,bz+.043),(bx+.072,by,bz+.052),(bx+.082,by,bz+.064),
         (bx+.098,by,bz+.072)],[.013,.012,.010,.0085,.008],glaze,dark)
    path("Thrown handle",[(bx-.038,by,bz+.072),(bx-.063,by,bz+.077),(bx-.078,by,bz+.064),(bx-.078,by,bz+.043),(bx-.060,by,bz+.027),(bx-.041,by,bz+.034)],.0055,glaze)
grouped("BrewPot",pot,(bx,by,bz))
def basket():
    shell("Mesh infuser",(bx,by,bz),[(.026,.027),(.030,.030),(.074,.038),(.085,.041),(.087,.043),(.087,.039),(.083,.038)],wire,72)
    for i in range(28):
        a=i*2*pi/28
        rod("Basket spoke",(bx+.028*cos(a),by+.028*sin(a),bz+.030),(bx+.039*cos(a),by+.039*sin(a),bz+.084),.00038,steel)
    path("Infuser lift",[(bx-.038,by,bz+.086),(bx-.029,by,bz+.101),(bx,by,bz+.109),(bx+.028,by,bz+.101),(bx+.038,by,bz+.086)],.00115,steel)
grouped("TeaInfuser",basket,(bx,by,bz))
cx,cy,cz=.242,-.055,TOP+.008
shell("Stoneware saucer",(cx,cy,TOP),[(0,.016),(.002,.030),(.003,.041),(.008,.056),(.009,.056),(.010,.055),(.004,.034),(.003,0)],glaze,84,True)
def cup():
    shell("Tea bowl",(cx,cy,cz),[(0,.018),(.002,.022),(.007,.022),(.008,.019),(.013,.024),(.022,.032),(.039,.038),
          (.057,.0415),(.065,.0415),(.067,.0403),(.0665,.038),(.061,.0374),(.041,.035),(.023,.027),(.013,.013),(.013,0)],glaze,96,True)
grouped("TeaCup",cup,(cx,cy,cz+.0335))
# Three tins and lids at the back, their printed labels follow the cylinders.
for i,(x,y) in enumerate([(-.066,.141),(.060,.141),(.188,.141)]):
    shell("Tea caddy",(x,y,TOP),[(0,.032),(.003,.036),(.094,.036),(.102,.035),(.104,.031)],tin[i],64)
    curved_label(x,y,TOP+.019,.0364,1.70,.065,labels[i])
    def lid():
        shell("Lid with pinched lip",(x,y,TOP),[(.100,.035),(.102,.037),(.108,.037),(.110,.036),(.111,.011),(.111,0)],bronze,60)
    grouped("TeaTin%d"%i,lid,(x,y,TOP+.101))
# Bamboo scoop, resting spoon and edge pins.
path("Bamboo scoop handle",[(.126,-.117,TOP+.006),(.158,-.109,TOP+.007),(.202,-.095,TOP+.009)],.0021,oak)
shell("Copper scoop",(.124,-.118,TOP+.004),[(0,.003),(.002,.008),(.005,.010),(.0052,.0085),(.0018,.003)],copper,40)
# Wall-mounted reading light in enamel and opal glass. Its real lamp in the
# engine shares this reflector's position and warms the work surface below.
cylinder("Wall escutcheon",(-.166,.234,1.535),.050,.016,bronze,"Y",.002)
path("Lamp crook",[(-.166,.226,1.535),(-.166,.161,1.535),(-.166,.131,1.591),(-.166,.052,1.583),(-.166,.041,1.547)],.006,bronze)
shell("Enamel shade",(-.166,.041,1.449),[(0,.085),(.003,.087),(.013,.084),(.044,.062),(.074,.037),(.084,.022),(.095,.016)],tin[0],88)
shell("Opal diffuser",(-.166,.041,1.435),[(0,.008),(.001,.030),(.005,.058),(.012,.074),(.017,.081)],bone,72)
for z in [1.504,1.567]:cylinder("Mount fastener",(-.166,.223,z),.003,.002,steel,"Y",.0005,18)
path("Cloth covered flex",[(-.175,.222,1.496),(-.192,.226,1.418),(-.189,.226,1.19),(-.190,.226,.795)],.0028,pad)
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=str(art/"HarbourTea.blend"))
moving={"TeaKettle","GaugeNeedle","BrewPot","TeaInfuser","TeaCup","TeaTin0","TeaTin1","TeaTin2"}
group("TeaTrolley",[o for o in bpy.context.scene.objects if o.type in {"MESH","CURVE"} and o.name not in moving])
bpy.ops.export_scene.gltf(filepath=str(out/"harbour-tea.glb"),export_format='GLB',export_yup=True,export_apply=True)
