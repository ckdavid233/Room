"""Fit the scanned throw cushion to its hollow cover and add volume-preserving cloth shapes."""
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor
import hashlib,os,json,sys
root=Path(__file__).resolve().parents[1]
cache=Path(os.environ['LOCALAPPDATA'])/'AfterlightTools/throw-pillow'
art=root/'artwork/bedding';art.mkdir(exist_ok=True,parents=True)
if 'bpy' not in sys.modules:
    try:import bpy
    except ImportError:
        import requests
        h={'User-Agent':'Afterlight / measured upholstery'}
        resp=requests.get('https://api.polyhaven.com/files/throw_pillows_01',headers=h,timeout=25);resp.raise_for_status()
        spec=resp.json()['gltf']['2k']['gltf']
        def get(pair):
            name,ref=pair;p=cache/name;p.parent.mkdir(parents=True,exist_ok=True)
            if p.exists() and hashlib.md5(p.read_bytes()).hexdigest()==ref['md5']:return
            r=requests.get(ref['url'],headers=h,timeout=70);r.raise_for_status()
            assert hashlib.md5(r.content).hexdigest()==ref['md5']
            p.write_bytes(r.content)
        with ThreadPoolExecutor(5) as pool:list(pool.map(get,[('source.gltf',spec),*spec['include'].items()]))
        print(cache);sys.exit(0)
import bpy,numpy as np
from mathutils import Vector
bpy.ops.wm.read_factory_settings(use_empty=True);bpy.context.preferences.filepaths.save_version=0
bpy.ops.import_scene.gltf(filepath=str(cache/'source.gltf'))
meshes=sorted([o for o in bpy.context.scene.objects if o.type=='MESH'],key=lambda o:o.name)
print('Scan variants',[(o.name,len(o.data.vertices),list(o.dimensions)) for o in meshes])
obj=meshes[-1]
for other in meshes[:-1]:bpy.data.objects.remove(other,do_unlink=True)
# Align the principal thin axis to Blender Z and retain all authored UVs and tangent maps.
vs=np.array([tuple(obj.matrix_world@v.co) for v in obj.data.vertices])
center=vs.mean(axis=0);X=vs-center;val,vec=np.linalg.eigh(X.T@X)
z=vec[:,0];x=vec[:,2]
if z[2]<0:z=-z
if x[0]<0:x=-x
y=np.cross(z,x);x=np.cross(y,z)
p=X@np.array([x,y,z]).T
p=(p-(p.min(0)+p.max(0))*.5)*np.array([.515,.423,.181])/np.ptp(p,axis=0)
obj.parent=None;obj.matrix_world.identity();obj.location=(0,0,0);obj.rotation_euler=(0,0,0);obj.scale=(1,1,1)
obj.data.vertices.foreach_set('co',p.astype('float32').ravel());obj.data.update()
obj.name='SelvedgeCushion'
obj.shape_key_add(name='Basis')
u=p[:,0]/.2575;v=p[:,1]/.2115;h=p[:,2]/.0905
for name in ['Compress','Pinch','Palm','Fold','Settle']:
    q=p.copy()
    if name=='Compress':
        q[:,0]*=1.065;q[:,1]*=1.045;q[:,2]*=.56
        q[:,2]+=.0032*np.sin(u*28.+v*3.)*(np.abs(v)**3)
    elif name=='Pinch':
        fall=np.exp(-((u-.62)**2/.068+(v+.16)**2/.15));q[:,2]*=(1.-fall*.70);q[:,0]-=.015*fall
    elif name=='Palm':
        fall=np.exp(-((u-.02)**2/.26+(v+.18)**2/.29));q[:,2]-=.046*fall*np.clip(.5+h*.52,0,1);q[:,1]+=.012*v*(1.-fall)
    elif name=='Fold':
        q[:,2]+=.024*u*u-.014;q[:,0]*=.966;q[:,2]+=.009*v*u
    else:
        q[:,2]*=.80;q[:,0]*=1.032;q[:,1]*=1.019;q[:,2]+=.004*np.sin(u*11.+v*3.)*(1.-np.abs(h)*.5)
    key=obj.shape_key_add(name=name);key.data.foreach_set('co',q.astype('float32').ravel())
# Clear stale transform-derived custom normals. Smooth scanned creases and authored
# tangent-space data continue to define the textile at grazing angles.
if obj.data.has_custom_normals:
    bpy.context.view_layer.objects.active=obj
    bpy.ops.mesh.customdata_custom_splitnormals_clear()
for face in obj.data.polygons:face.use_smooth=True
bpy.ops.file.pack_all();bpy.ops.wm.save_as_mainfile(filepath=str(art/'SelvedgeCushion.blend'))
bpy.ops.export_scene.gltf(filepath=str(root/'native/bedding/selvedge.glb'),export_format='GLB',export_yup=True,export_morph=True,export_animations=False)
