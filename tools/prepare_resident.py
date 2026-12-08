"""Fit CC0 clothing to the MakeHuman rest mesh, retaining only exposed skin."""
from pathlib import Path
import json, os, re
import numpy as np
from scipy.spatial import cKDTree
from scipy.ndimage import gaussian_filter
from scipy.spatial.transform import Rotation
from PIL import Image, ImageDraw, ImageFilter
from fetch_hand import CACHE
from fetch_resident import store
from resident_appearance import cloth_grade,fitted_head,hair_finish,sculpt,skin_finish
root=Path(__file__).resolve().parents[1]
art=root/'artwork/mirror';art.mkdir(parents=True,exist_ok=True)

def obj(path,body=False):
    verts=[];uv=[];faces=[];tex=[];group=''
    for line in path.read_text(encoding='utf8',errors='replace').splitlines():
        fields=line.split()
        if not fields:continue
        if fields[0]=='v':verts.append([float(a) for a in fields[1:4]])
        elif fields[0]=='vt':uv.append([float(a) for a in fields[1:3]])
        elif fields[0]=='g':group=fields[1]
        elif fields[0]=='f' and (not body or group=='body'):
            fv=[];tu=[]
            for value in fields[1:]:
                p=value.split('/');fv.append(int(p[0])-1);tu.append(int(p[1])-1 if len(p)>1 and p[1] else 0)
            faces.append(fv);tex.append(tu)
    return np.asarray(verts),uv,faces,tex

def proxy(path,base):
    rows=[];delete=set();mode='';points=[];scale=np.ones(3)
    for line in path.read_text(encoding='utf8',errors='replace').splitlines():
        v=line.split()
        if not v or v[0].startswith('#'):continue
        if v[0] in ['x_scale','y_scale','z_scale']:
            axis='xyz'.index(v[0][0])
            scale[axis]=abs(base[int(v[1]),axis]-base[int(v[2]),axis])/float(v[3])
        if not v[0][0].isdigit():
            mode=v[0];continue
        if mode=='verts':
            rows.append(([int(v[0])]*3,[1,0,0]) if len(v)==1 else ([int(s) for s in v[:3]],[float(s) for s in v[3:6]]))
            ids,w=rows[-1]
            offset=0 if len(v)==1 else np.array(v[6:9],float)*scale
            points.append(np.sum(base[ids]*np.asarray(w)[:,None],axis=0)+offset)
        elif mode=='delete_verts':
            for left,right in re.findall(r'(\d+)(?:\s+-\s+(\d+))?',line):
                start=int(left);delete.update(range(start,int(right)+1) if right else [start])
    return rows,delete,np.asarray(points)

v,uv,faces,faces_uv=obj(CACHE/'base.obj',True)
v=sculpt(v)
fit=None
if not os.environ.get("AFTERLIGHT_UNFITTED_HEAD"):
    v,fit=fitted_head(v,art/'ResidentFit.json')
rig=json.loads((CACHE/'default.mhskel').read_text(encoding='utf8'))
original=rig['bones'];blood=json.loads((CACHE/'default_weights.mhw').read_text(encoding='utf8'))['weights']
bones=['root']+[f'spine0{i}' for i in [5,4,3,2,1]]+['neck01','neck02','neck03','head']
for side in ['R','L']:
    bones+= [s+'.'+side for s in ['clavicle','shoulder01','upperarm01','upperarm02','lowerarm01','lowerarm02','wrist','pelvis','upperleg01','upperleg02','lowerleg01','lowerleg02','foot']]
    bones += [name for name in original if name.endswith('.'+side) and name.startswith(('metacarpal','finger'))]
    bones += [f'{name}.{side}' for name in ('eye','orbicularis03','orbicularis04')]
def ancestor(name):
    while name is not None and name not in bones:name=original[name].get('parent') if name in original else None
    return name
parents={b:ancestor(original[b].get('parent')) for b in bones}
weights=np.zeros((len(v),len(bones)))
for b,entries in blood.items():
    target=ancestor(b)
    if not target:continue
    arr=np.array(entries)
    if arr.size:np.add.at(weights[:,bones.index(target)],arr[:,0].astype(int),arr[:,1])
body_ids=np.array(sorted(set(k for f in faces for k in f)))
valid=body_ids[weights[body_ids].sum(1)>.01]
missing=np.where(weights.sum(1)<.001)[0]
tree=cKDTree(v[valid])
weights[missing]=weights[valid[tree.query(v[missing])[1]]]
weights/=np.maximum(weights.sum(1,keepdims=True),1e-9)
def joint(b,end):return np.mean(v[rig['joints'][original[b][end]]],axis=0)
mats={}
def skin_matrix(b):
    if b in mats:return mats[b]
    parent=skin_matrix(parents[b]) if parents[b] else np.eye(4)
    rotation=np.eye(3)
    if b in ['upperarm01.R','upperarm01.L']:rotation=Rotation.from_euler('z',31 if b.endswith('R') else -31,degrees=True).as_matrix()
    elif b.startswith('lowerarm01.'):rotation=Rotation.from_euler('x',25,degrees=True).as_matrix()
    point=joint(b,'head')
    transform=np.eye(4);transform[:3,:3]=rotation;transform[:3,3]=point-rotation@point
    mats[b]=parent@transform
    return mats[b]
for b in bones:skin_matrix(b)

# Our game uses metres with the sole on y=0. MakeHuman's neutral is decimetres.
floor=-8.58
def metres(x):return (np.array(x)-np.array([0,floor,0]))*.101
def posed(points,w):
    result=np.zeros_like(points)
    for k,b in enumerate(bones):
        m=mats[b];result+=(points@m[:3,:3].T+m[:3,3])*w[:,k,None]
    return metres(result)
def joint_final(b,end):
    value=joint(b,end);m=mats[b]
    return metres(m[:3,:3]@value+m[:3,3]).round(6).tolist()
data={'bones':{b:[parents[b],joint_final(b,'head'),joint_final(b,'tail')] for b in bones},'parts':[]}
outline=set()
def save_part(name,points,tex,face,face_uv,w):
    ids=np.asarray(sorted(set(i for f in face for i in f)))
    if not len(ids):raise RuntimeError(name)
    mapping={v:k for k,v in enumerate(ids)}
    top=np.argsort(w[ids],axis=1)[:,::-1][:,:4]
    values=np.take_along_axis(w[ids],top,axis=1)
    values/=np.maximum(values.sum(1,keepdims=True),1e-8)
    vertices=posed(points,w)[ids]
    if name=='WardrobeLower':
        pelvis=np.clip((vertices[:,1]-.30)/.68,0.,1.)
        vertices[:,2]-=.35*pelvis**2
    data['parts'].append({'name':name,'vertices':vertices.round(6).tolist(),'faces':[[mapping[i] for i in f] for f in face],
       'uv':tex,'face_uv':face_uv,'joints':top.tolist(),'weights':values.round(5).tolist()})
    print(name,len(ids),len(face))
def texture(src,dst,edge,alpha=False):
    im=Image.open(src).convert('RGBA' if alpha else 'RGB')
    im.thumbnail((edge,edge),Image.Resampling.LANCZOS)
    if dst=='Hair':
        rgba=np.array(im,dtype=np.float64)
        value=rgba[:,:,:3]@np.array([.2126,.7152,.0722])
        midpoint=np.median(value[rgba[:,:,3]>180])
        variation=np.clip((value/max(midpoint,1.))**.54,.59,1.52)
        rgba[:,:,:3]=variation[:,:,None]*np.array([40.,32.,26.])
        im=Image.fromarray(np.uint8(rgba))
    if dst=='Eyes':
        rgb=np.asarray(im,dtype=np.float64)/255.
        red,green,blue=rgb.transpose(2,0,1)
        iris=np.clip((red-green-.052)*7.8,0.,1.)*np.clip((.60-green)*6.,0.,1.)
        tint=np.array([.60,.67,.77])
        im=Image.fromarray(np.uint8(np.clip(rgb*(1.-iris[:,:,None]*(1.-tint)),0.,1.)*255.))
    if dst=='Wardrobe':
        im=cloth_grade(im)
    if alpha:im.save(art/(dst+'.png'),optimize=True)
    else:im.save(art/(dst+'.jpg'),quality=92,subsampling=0)
parts=[('Wardrobe','clothes/male_casualsuit05','male_casualsuit05'),('Boots','clothes/shoes01','shoes01'),('Hair','hair/short04','short04'),('Brows','eyebrows/eyebrow004','eyebrow004'),('Eyes','eyes/low-poly','low-poly')]
for name,folder,prefix in parts:
    base=store/folder
    points,uvs,ff,fu=obj(base/(prefix+'.obj'))
    rows,deleted,fitted=proxy(base/(prefix+'.mhclo'),v)
    if len(points)==len(fitted):points=fitted
    if name=='Hair':
        cap=metres(points)
        u,y,z=cap.T
        weight=np.clip((y-1.65)/.10,0.,1.)*np.clip((.11-np.abs(u))/.067,0.,1.)
        swell=.004+.0055*np.sin(u*68.+z*37.)+.0028*np.cos(u*93.-z*64.)
        points[:,1]+=weight*swell*10.
        points[:,0]+=(weight*.0055+weight*.002*np.cos(z*80.))*10.
    if name in ['Wardrobe','Boots']:outline.update(deleted)
    if name in ['Hair','Brows']:
        w=np.zeros((len(points),len(bones)));w[:,bones.index('head')]=1
    elif name=='Eyes':
        w=np.zeros((len(points),len(bones)))
        w[points[:,0]<0,bones.index('eye.R')]=1
        w[points[:,0]>=0,bones.index('eye.L')]=1
    elif len(rows)==len(points):
        ix=np.asarray([p[0] for p in rows]);blend=np.clip(np.asarray([p[1] for p in rows]),0.,1.)
        blend/=np.maximum(blend.sum(1,keepdims=True),1e-7)
        w=np.sum(weights[ix]*blend[:,:,None],axis=1)
    else:w=weights[valid[tree.query(points)[1]]]
    save_part(name,points,uvs,ff,fu,w)
    if name=='Wardrobe':
        # A shared-skin first-person view excludes sleeves and collar, which
        # occupy the eye camera's space, while retaining the entire lower body.
        trousers=[i for i,f in enumerate(ff) if max(points[f,1])<.95 and max(abs(points[f,0]))<2.75]
        save_part('WardrobeLower',points,uvs,[ff[i] for i in trousers],[fu[i] for i in trousers],w)
    if name=='Eyes':texture(store/'eyes/materials/brown_eye.png','Eyes',768)
    elif name=='Brows':texture(base/(prefix+'.png'),'Brows',512,True)
    else:
        texture(base/(prefix+'_diffuse.png'),name,1536 if name in ['Wardrobe','Hair'] else 768,name=='Hair')
        normal=base/(prefix+'_normal.png')
        if normal.exists():texture(normal,name+'Normal',1024)
        if name=='Hair' and fit:
            image=Image.open(art/'Hair.png').convert('RGBA')
            hair_finish(image,metres(points),uvs,ff,fu,art/'ResidentConcept.png',fit).save(art/'Hair.png',optimize=True)
# Exposed head, neck and hands only. Do not ship covered skin or its atlas.
keep=[]
for i,f in enumerate(faces):
    pts=v[f]
    visible=max(pts[:,1])>4.7 or (min(pts[:,1])<4.10 and np.max(np.abs(pts[:,0]))>2.88)
    if visible and not all(ix in outline for ix in f):keep.append(i)
ff=[faces[i] for i in keep];tu=[faces_uv[i] for i in keep]
save_part('ResidentSkin',v,uv,ff,tu,weights)
skin=Image.open(CACHE/'skin.png').convert('RGB');skin.thumbnail((1536,1536),Image.Resampling.LANCZOS)
mask=Image.new('L',skin.size);draw=ImageDraw.Draw(mask)
for f in tu:draw.polygon([(uv[k][0]*(skin.width-1),(1-uv[k][1])*(skin.height-1)) for k in f],fill=255)
mask=mask.filter(ImageFilter.MaxFilter(15))
skin=Image.composite(skin,Image.new('RGB',skin.size,(145,105,86)),mask)
skin=skin_finish(skin,metres(v),uv,ff,tu,art/'ResidentConcept.png',art/'ResidentSkinRough.jpg',fit)
skin.save(art/'ResidentSkin.jpg',quality=94)
# Isolate the high frequencies of the photographic skin to carry pores and
# small creases without converting makeup or large shadows into geometry.
lum=np.asarray(skin.convert('L'),dtype=np.float64)/255.
pore=gaussian_filter(lum-gaussian_filter(lum,2.6),.65)
pore*=np.asarray(mask,dtype=np.float64)/255.
gy,gx=np.gradient(pore)
normal=np.dstack((-gx*1.85,-gy*1.85,np.ones_like(lum)))
normal/=np.linalg.norm(normal,axis=2,keepdims=True)
Image.fromarray(np.uint8(np.clip(normal*.5+.5,0.,1.)*255)).save(art/'ResidentSkinNormal.jpg',quality=95,subsampling=0)
(store/'resident-mesh.json').write_text(json.dumps(data,separators=(',',':')),encoding='utf8')
