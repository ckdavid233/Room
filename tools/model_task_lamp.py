"""Sample Poly Haven's constrained lamp rig, preserving mechanical links and cable flex."""
from pathlib import Path
import bpy,numpy as np,os,json
from mathutils import Matrix,Vector
root=Path(__file__).resolve().parents[1]
art=root/'artwork/lighting';art.mkdir(exist_ok=True,parents=True)
out=root/'native/lighting';out.mkdir(exist_ok=True,parents=True)
cache=Path(os.environ['LOCALAPPDATA'])/'AfterlightTools/desk-lamp'
bpy.ops.wm.open_mainfile(filepath=str(cache/'DeskSource.blend'),load_ui=False,use_scripts=False)
bpy.context.preferences.filepaths.save_version=0
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=str(art/'ArchitectLamp.blend'))
rig=next(o for o in bpy.context.scene.objects if o.type=='ARMATURE')
ctrl=rig.pose.bones['ctrl_top-position']
neutral=ctrl.location.copy()
nodes=sorted([o for o in bpy.context.scene.objects if o.type=='MESH' and o.name.startswith('geo_')],key=lambda o:o.name)
for o in nodes:
    for mod in o.modifiers:
        if mod.type=='ARRAY' and mod.fit_type!='FIXED_COUNT':
            target=mod.fit_length if mod.fit_type=='FIT_LENGTH' else sum(s.calc_length() for s in mod.curve.data.splines)
            size=np.ptp(np.array([v.co for v in o.data.vertices]),axis=0)
            stride=np.array(mod.constant_offset_displace) if mod.use_constant_offset else np.zeros(3)
            if mod.use_relative_offset:stride=stride+np.array(mod.relative_offset_displace)*size
            count=max(1,int(target/max(.0001,np.linalg.norm(stride))))
            print('Freezing array',o.name,mod.name,count)
            mod.fit_type='FIXED_COUNT';mod.count=count
bpy.context.view_layer.update()
def points(o,graph):
    current=o.evaluated_get(graph);p=np.empty(len(current.data.vertices)*3,dtype=np.float32)
    current.data.vertices.foreach_get('co',p)
    mat=np.array(current.matrix_world);return p.reshape(-1,3).astype(float)@mat[:3,:3].T+mat[:3,3]
def godot(v):return np.asarray(v)[...,[0,2,1]]*np.array([1,1,-1])
def blender(v):return np.asarray(v)[...,[0,2,1]]*np.array([1,-1,1])
graph=bpy.context.evaluated_depsgraph_get()
neutral_geo=[points(n,graph) for n in nodes]
base=[]
for o,p in zip(nodes,neutral_geo):
    ev=o.evaluated_get(graph)
    data=bpy.data.meshes.new_from_object(ev,preserve_all_data_layers=True,depsgraph=graph)
    retained_uv=data.uv_layers.active
    if retained_uv:
        for layer in list(data.uv_layers):
            if layer.name!=retained_uv.name:data.uv_layers.remove(layer)
    indices=np.array([poly.material_index for poly in data.polygons])
    materials=[m.name if m else '' for m in data.materials]
    base.append((data,materials,indices))
head=next(i for i,o in enumerate(nodes) if o.name=='geo_lamp-head')
button=next(i for i,o in enumerate(nodes) if o.name=='geo_lamp-head-button')
m,slots,ix=base[head]
lit=set()
for f in m.polygons:
    if f.material_index<len(slots) and 'light' in slots[f.material_index]:
        lit.update(f.vertices[:])
led=np.array(sorted(lit),int)
print('Lamp bulb',len(led),'rigged assemblies',len(nodes))
if not len(led):raise RuntimeError('No bulb geometry in source rig')
rows=[];residual=[[] for o in nodes];worst=np.zeros(len(nodes))
for iy in range(5):
    for ix in range(5):
        ctrl.location=neutral+Vector(((iy-2)*.070,(ix-2)*.081,0.))
        bpy.context.view_layer.update()
        transforms=[];sample=[]
        for j,o in enumerate(nodes):
            v=godot(points(o,graph));sample.append(v)
            ref=godot(neutral_geo[j]);offset=ref-ref.mean(0)
            if ref.shape!=v.shape:raise RuntimeError(f'{o.name}: {ref.shape} -> {v.shape}; modifiers {[(m.name,m.type) for m in o.modifiers]}')
            mean=v.mean(0)
            mat=np.linalg.lstsq(offset,v-mean,rcond=1e-7)[0].T
            if np.linalg.det(mat)<.006: # coplanar hardware still has a rigid normal
                u,_,vh=np.linalg.svd((v-mean).T@offset)
                mat=u@np.diag([1,1,np.linalg.det(u@vh)])@vh
            err=(v-mean)@np.linalg.inv(mat).T-offset
            worst[j]=max(worst[j],np.max(np.linalg.norm(err,axis=1)))
            residual[j].append(err)
            transforms.append(np.concatenate([mat.T.reshape(-1),mean]).round(7).tolist())
        emission=sample[head][led].mean(0)
        rear=sample[button].mean(0)
        d=emission-rear;d/=np.linalg.norm(d)
        anchor=godot(rig.matrix_world@rig.pose.bones['tgt_lamp_head'].head)
        rows.append({'parts':transforms,'bulb':emission.round(6).tolist(),'axis':d.round(6).tolist(),'pivot':anchor.round(6).tolist()})
ctrl.location=neutral;bpy.context.view_layer.update()
names=[o.name[4:].replace('-','_') for o in nodes]
# Reuse the already licensed, game-ready PBR material graph from the original
# GLB; the control rig is independent of texture packaging and resolution.
before=set(bpy.context.scene.objects)
bpy.ops.import_scene.gltf(filepath=str(root/'native/desk_details/desk_lamp_arm_01.glb'))
extra=set(bpy.context.scene.objects)-before
reference=next(o for o in extra if o.type=='MESH')
game_mats={('light' if 'light' in s.name.lower() else 'paint'):s.material for s in reference.material_slots}
for o in list(bpy.context.scene.objects):bpy.data.objects.remove(o,do_unlink=True)
for j,(data,materials,indices) in enumerate(base):
    center=neutral_geo[j].mean(0)
    local=neutral_geo[j]-center
    data.vertices.foreach_set('co',local.astype(np.float32).reshape(-1))
    data.materials.clear()
    for m in materials:data.materials.append(game_mats.get('light' if 'light' in m else 'paint',game_mats['paint']))
    data.polygons.foreach_set('material_index',indices.astype(np.int32))
    for poly in data.polygons:poly.use_smooth=True
    data.update()
    obj=bpy.data.objects.new(names[j],data);bpy.context.collection.objects.link(obj)
    obj.location=tuple(center)
    if worst[j]>.0017:
        obj.shape_key_add(name='Basis')
        for k,delta in enumerate(residual[j]):
            key=obj.shape_key_add(name=f'Pose{k:02}')
            key.data.foreach_set('co',(local+blender(delta)).astype(np.float32).reshape(-1))
print('Flexible parts',[(n,round(v*1000,1)) for n,v in zip(names,worst) if v>.0017])
(out/'mechanism.json').write_text(json.dumps({'names':names,'poses':rows},separators=(',',':')),encoding='utf8')
bpy.ops.export_scene.gltf(filepath=str(out/'balanced-lamp.glb'),export_format='GLB',export_yup=True,export_morph=True,export_animations=False)
