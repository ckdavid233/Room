"""Export the clothed owner of Room 07 with a native skinned skeleton."""
import os,sys,json,math,bpy
from pathlib import Path
from mathutils import Vector
root=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(root/'tools'))
from resident_groom import add_groom, add_studio, add_studio_fibres, pose_studio
art=root/'artwork/mirror'
out=root/'native/mirror';out.mkdir(parents=True,exist_ok=True)
cache=Path(os.environ['LOCALAPPDATA'])/'AfterlightTools/MakeHuman-resident'
data=json.loads((cache/'resident-mesh.json').read_text())
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
arm=bpy.data.armatures.new('Resident skeleton')
rig=bpy.data.objects.new('ResidentRig',arm)
bpy.context.collection.objects.link(rig)
bpy.context.view_layer.objects.active=rig
rig.select_set(True)
def to_blender(p):return (p[0],-p[2],p[1])
bpy.ops.object.mode_set(mode='EDIT')
for name,(parent,head,tail) in data['bones'].items():
    b=arm.edit_bones.new(name)
    b.head=to_blender(head);b.tail=to_blender(tail)
for name,(parent,head,tail) in data['bones'].items():
    if parent:arm.edit_bones[name].parent=arm.edit_bones[parent]
bpy.ops.object.mode_set(mode='OBJECT')
names=list(data['bones'])
for part in data['parts']:
    name=part['name']
    fabric='Wardrobe' if name=='WardrobeLower' else name
    m=bpy.data.meshes.new(name)
    m.from_pydata([to_blender(p) for p in part['vertices']],[],part['faces']);m.update()
    uv=m.uv_layers.new()
    for poly,uvs in zip(m.polygons,part['face_uv']):
        poly.use_smooth=True
        for loop,ix in zip(poly.loop_indices,uvs):uv.data[loop].uv=part['uv'][ix]
    o=bpy.data.objects.new(name,m);bpy.context.collection.objects.link(o);o.parent=rig
    groups=[o.vertex_groups.new(name=b) for b in names]
    for i,(ids,w) in enumerate(zip(part['joints'],part['weights'])):
        for k,x in zip(ids,w):
            if x>.0005:groups[k].add([i],x,'REPLACE')
    mod=o.modifiers.new('Four-weight skin','ARMATURE');mod.object=rig
    mat=bpy.data.materials.new(name);mat.use_nodes=True
    nodes=mat.node_tree.nodes;links=mat.node_tree.links
    p=nodes.get('Principled BSDF');p.inputs['Roughness'].default_value={'Eyes':.20,'Hair':.49,'ResidentSkin':.55}.get(name,.80)
    p.inputs['Specular IOR Level'].default_value={'Eyes':.42,'Hair':.075}.get(name,.32)
    if name=='Eyes':
        p.inputs['Coat Weight'].default_value=.14
        p.inputs['Coat Roughness'].default_value=.18
    if name=='ResidentSkin':
        p.inputs['Subsurface Weight'].default_value=.044
        p.inputs['Subsurface Radius'].default_value=(1.0,.45,.29)
        p.inputs['Subsurface Scale'].default_value=.008
        roughness=nodes.new('ShaderNodeTexImage')
        roughness.image=bpy.data.images.load(str(art/'ResidentSkinRough.jpg'),check_existing=True)
        roughness.image.colorspace_settings.name='Non-Color'
        channel=nodes.new('ShaderNodeSeparateColor')
        links.new(roughness.outputs['Color'],channel.inputs['Color'])
        links.new(channel.outputs['Green'],p.inputs['Roughness'])
    t=nodes.new('ShaderNodeTexImage');alpha=name in ['Hair','Brows']
    t.image=bpy.data.images.load(str(art/(fabric+('.png' if alpha else '.jpg'))),check_existing=True);links.new(t.outputs['Color'],p.inputs['Base Color'])
    if alpha:
        mat.surface_render_method='DITHERED';links.new(t.outputs['Alpha'],p.inputs['Alpha'])
    normal=art/(fabric+'Normal.jpg')
    if normal.exists():
        tex=nodes.new('ShaderNodeTexImage');tex.image=bpy.data.images.load(str(normal),check_existing=True);tex.image.colorspace_settings.name='Non-Color'
        norm=nodes.new('ShaderNodeNormalMap');norm.inputs['Strength'].default_value=.61 if name=='ResidentSkin' else .48;links.new(tex.outputs['Color'],norm.inputs['Color']);links.new(norm.outputs['Normal'],p.inputs['Normal'])
    o.data.materials.append(mat)
bpy.ops.file.pack_all()
scalp=add_groom(rig)
add_studio_fibres(rig,scalp)
add_studio()
bpy.ops.object.select_all(action="DESELECT")
rig.select_set(True)
for obj in bpy.context.scene.objects:
    if obj.type=="MESH" and obj.parent==rig:
        obj.select_set(True)
bpy.ops.export_scene.gltf(filepath=str(out/'resident.glb'),export_format='GLB',export_yup=True,export_skins=True,export_animations=False,export_def_bones=True,export_cameras=False,export_lights=False,use_selection=True)
pose_studio(rig)
bpy.ops.wm.save_as_mainfile(filepath=str(art/'Resident.blend'),compress=True)
