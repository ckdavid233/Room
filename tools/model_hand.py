"""Build the articulated first-person hand and woven overshirt cuff in Blender."""
import bpy
import json
from math import sin, cos, pi
from mathutils import Vector
from pathlib import Path

ROOT=Path(__file__).resolve().parents[1]
ART=ROOT/"artwork"/"hand"
OUT=ROOT/"native"/"hands"
OUT.mkdir(exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
data=json.loads((ART/"hand-mesh.json").read_text())
def xyz(p):return (p[0],-p[2],p[1])
def mat(name,color,rough,texture=None,normal=None):
    m=bpy.data.materials.new(name);m.use_nodes=True
    shader=m.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value=(*color,1)
    shader.inputs["Roughness"].default_value=rough
    shader.inputs["Specular IOR Level"].default_value=.29
    if texture:
        tex=m.node_tree.nodes.new("ShaderNodeTexImage");tex.image=bpy.data.images.load(str(texture),check_existing=True)
        m.node_tree.links.new(tex.outputs["Color"],shader.inputs["Base Color"])
    if normal:
        tex=m.node_tree.nodes.new("ShaderNodeTexImage");tex.image=bpy.data.images.load(str(normal),check_existing=True);tex.image.colorspace_settings.name="Non-Color"
        n=m.node_tree.nodes.new("ShaderNodeNormalMap");n.inputs["Strength"].default_value=.42
        m.node_tree.links.new(tex.outputs["Color"],n.inputs["Color"]);m.node_tree.links.new(n.outputs["Normal"],shader.inputs["Normal"])
    return m
skin=mat("Natural hand",(.55,.32,.20),.54,ART/"hand-color.jpg",ART/"hand-normal.png")
jacket=mat("Forest workshirt",(.07,.11,.08),.86,ART/"field-jacket.jpg")
knitting=mat("Cuff rib",(.046,.063,.048),.94)
def object_(name,v,faces,material):
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(v,[],faces);mesh.update()
    o=bpy.data.objects.new(name,mesh);bpy.context.collection.objects.link(o)
    o.data.materials.append(material)
    for poly in mesh.polygons:poly.use_smooth=True
    return o
raw=object_("Surface cage",[xyz(p) for p in data["vertices"]],data["faces"],skin)
layer=raw.data.uv_layers.new()
for i,uv in enumerate(data["uv"]):layer.data[i].uv=uv
sub=raw.modifiers.new("Subdivision","SUBSURF");sub.levels=1
dg=bpy.context.evaluated_depsgraph_get()
def evaluated(coords):
    for v,p in zip(raw.data.vertices,coords):v.co=xyz(p)
    raw.data.update()
    bpy.context.view_layer.update()
    return bpy.data.meshes.new_from_object(raw.evaluated_get(dg),preserve_all_data_layers=True,depsgraph=dg)
base=evaluated(data["vertices"])
hand=bpy.data.objects.new("RightHand",base);bpy.context.collection.objects.link(hand)
hand.shape_key_add(name="Rest")
for key,label in [("pinch","Pinch"),("wrap","Hold"),("point","Point")]:
    other=evaluated(data[key])
    shape=hand.shape_key_add(name=label)
    for i,v in enumerate(other.vertices):shape.data[i].co=v.co
    bpy.data.meshes.remove(other)
bpy.data.objects.remove(raw,do_unlink=True)
axis=Vector(data["arm"]).normalized()
x=Vector((1,0,0));x=(x-axis*axis.dot(x)).normalized();y=axis.cross(x).normalized()
def garment(name,profile,material,roll=False):
    cols=88
    coords=[];faces=[];uvs=[]
    for row,(along,rx,ry) in enumerate(profile):
        for i in range(cols):
            a=2*pi*i/cols
            shear=(.0036 if roll else .0075)*sin(2*a+along*13)+.0021*sin(4*a-along*18)
            grain=(.00036*cos(32*a) if roll else .0025*cos(7*a+along*11)+.0018*cos(4*a-12*along))
            rr=axis*(along+shear)+x*(rx+grain)*cos(a)+y*(ry+grain)*sin(a)
            coords.append(rr)
        if row:
            for i in range(cols):
                j=(i+1)%cols
                faces.append([(row-1)*cols+i,(row-1)*cols+j,row*cols+j,row*cols+i])
                uvs.extend([(i/cols*2,profile[row-1][0]*6),((i+1)/cols*2,profile[row-1][0]*6),((i+1)/cols*2,along*6),(i/cols*2,along*6)])
    o=object_(name,[xyz(p) for p in coords],faces,material)
    layer=o.data.uv_layers.new()
    for j,uv in enumerate(uvs):layer.data[j].uv=uv
    return o
# Rolled canvas at the mid-forearm: the hand and wrist keep their measured
# proportions. The elbow is articulated by the engine as a separate segment.
garment("CuffTurnIn",[(.129,.044,.0375),(.132,.048,.040),(.140,.051,.043),(.150,.051,.043),(.158,.049,.041)],knitting,True)
garment("CuffFold",[(.139,.051,.043),(.142,.055,.046),(.149,.056,.045),(.155,.053,.044),(.166,.055,.045),(.173,.052,.044)],jacket,True)
garment("ForearmSleeve",[(.158,.049,.043),(.171,.054,.045),(.183,.058,.047),(.192,.056,.045),(.200,.060,.048),(.218,.058,.048),(.238,.062,.049),(.256,.059,.051),(.282,.066,.056),(.299,.066,.056),(.318,.062,.057),(.335,.060,.056)],jacket)
garment("UpperSleeve",[(-.043,.030,.030),(-.036,.047,.040),(-.024,.056,.052),(-.010,.060,.054),(.008,.061,.054),(.021,.064,.055),(.037,.063,.056),(.051,.068,.057),(.074,.067,.059),(.096,.071,.061),(.126,.068,.060),(.165,.072,.063),(.205,.074,.066),(.26,.077,.064),(.315,.079,.068),(.37,.083,.071)],jacket)
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=str(ART/"FieldHand.blend"))
bpy.ops.export_scene.gltf(filepath=str(OUT/"field-hand.glb"),export_format='GLB',export_morph=True,export_morph_normal=True)
(OUT/"anchors.json").write_text(json.dumps({k:data[k] for k in ["pinch_at","grip_at","point_at","arm"]}),encoding="utf8")
