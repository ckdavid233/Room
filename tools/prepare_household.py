"""Prepare furniture for the live house, preserving scan UVs and metre scale.
Run in Blender background mode after fetch_household.py.
"""
import bpy,os,sys
from mathutils import Vector, Matrix
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
SRC=Path(os.environ['LOCALAPPDATA'])/'AfterlightTools/home-scans'
OUT=ROOT/'native/home/scans'
OUT.mkdir(exist_ok=True)
MODELS=[
 ('sofa_02','settee',2.41,0,12000),
 ('vintage_electric_kettle','kettle',.303,2,12000),
 ('potted_plant_02','plant',.71,2,28000),
 ('wooden_bowl_01','burl-bowl',.26,0,5400),
 ('food_pears_asian_01','pear',.074,0,5500)
]
for source,dest,size,axis,limit in MODELS:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(SRC/source/(source+'.gltf')))
    objects=[o for o in bpy.context.scene.objects if o.type=='MESH']
    if dest=='pear':
        objects=[min(objects,key=lambda x:x.name)]
    pts=[o.matrix_world@Vector(v) for o in objects for v in o.bound_box]
    lo=Vector(tuple(min(v[i] for v in pts) for i in range(3)))
    hi=Vector(tuple(max(v[i] for v in pts) for i in range(3)))
    center=(lo+hi)*.5
    if dest!='pear':center.z=lo.z
    scale=size/(hi[axis]-lo[axis])
    normalize=Matrix.Scale(scale,4)@Matrix.Translation(-center)
    for o in objects:
        xform=normalize@o.matrix_world
        o.parent=None
        o.data=o.data.copy();o.data.transform(xform);o.matrix_world=Matrix.Identity(4)
        o.data.calc_loop_triangles()
        count=len(o.data.loop_triangles)
        if count>limit:
            bpy.context.view_layer.objects.active=o
            mod=o.modifiers.new('Game LOD','DECIMATE')
            mod.ratio=limit/count
            bpy.ops.object.modifier_apply(modifier=mod.name)
        for slot in o.material_slots:
            mat=slot.material
            if mat and mat.use_nodes:
                for n in mat.node_tree.nodes:
                    if n.type=='TEX_IMAGE' and n.image and not n.image.has_data:n.image.reload()
    bpy.ops.object.select_all(action='DESELECT')
    for o in objects:o.select_set(True)
    bpy.context.view_layer.objects.active=objects[0]
    bpy.ops.export_scene.gltf(filepath=str(OUT/(dest+'.glb')),export_format='GLB',use_selection=True,export_image_format='AUTO',export_yup=True,export_animations=False)
    print('HOUSEHOLD',dest,tuple(round(v*scale,3) for v in hi-lo),flush=True)
