"""Build the articulated first-person hand and woven overshirt cuff in Blender."""
import bpy
import json
import sys
from math import sin, cos, pi
from mathutils import Vector
from pathlib import Path

ROOT=Path(__file__).resolve().parents[1]
ART=ROOT/"artwork"/"hand"
OUT=ROOT/"native"/"hands"
args=sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
trial=Path(args[1]).resolve() if len(args)==2 and args[0]=="--output" else None
if trial is not None:
    OUT=trial
OUT.mkdir(parents=True,exist_ok=True)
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
            shear=(.0020 if roll else .0046)*sin(2*a+along*13)+.0016*sin(4*a-along*18)
            grain=(.00030*cos(32*a) if roll else .0015*cos(7*a+along*11)+.0011*cos(4*a-12*along))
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
# The inset knit overlaps the measured 31–40 mm wrist silhouette. A separate
# outer roll covers the near sleeve's first row so it cannot expose a slit.
garment("CuffTurnIn",[(.134,.029,.030),(.132,.037,.035),(.137,.043,.040),(.147,.044,.041),(.155,.043,.040)],knitting,True)
garment("CuffFold",[(.141,.043,.040),(.144,.048,.044),(.151,.049,.044),(.157,.047,.043),(.166,.049,.045),(.175,.047,.043)],jacket,True)
garment("ForearmSleeve",[(.158,.045,.041),(.171,.046,.043),(.183,.05,.044),(.192,.049,.043),(.200,.052,.045),(.218,.051,.045),(.238,.055,.046),(.256,.053,.048),(.282,.059,.051),(.299,.059,.052),(.318,.056,.052),(.335,.054,.051)],jacket)
garment("UpperSleeve",[(-.043,.030,.030),(-.036,.043,.038),(-.024,.051,.046),(-.010,.054,.049),(.008,.055,.050),(.021,.057,.051),(.037,.057,.051),(.051,.060,.052),(.074,.061,.054),(.096,.063,.055),(.126,.063,.056),(.165,.066,.058),(.205,.068,.060),(.26,.070,.059),(.315,.072,.062),(.37,.074,.064)],jacket)
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=str((trial or ART)/"FieldHand.blend"))
bpy.ops.export_scene.gltf(filepath=str(OUT/"field-hand.glb"),export_format='GLB',export_morph=True,export_morph_normal=True)
(OUT/"anchors.json").write_text(json.dumps({k:data[k] for k in ["pinch_at","grip_at","point_at","arm"]}),encoding="utf8")
