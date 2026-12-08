"""Extract only one hand/forearm from the CC0 MakeHuman mesh. Generate two
anatomically rigged poses and a UV crop containing only the selected skin."""
from pathlib import Path
import os, json
import numpy as np
from scipy.optimize import least_squares
from resident_appearance import skin_palette
from scipy.spatial.transform import Rotation
from scipy.ndimage import gaussian_filter
from PIL import Image, ImageDraw
from fetch_hand import CACHE

ROOT=Path(__file__).resolve().parents[1]
ART=ROOT/"artwork"/"hand"
ART.mkdir(parents=True,exist_ok=True)
lines=(CACHE/"base.obj").read_text(encoding="utf8").splitlines()
verts=[];uv=[];body_faces=[];g=""
for line in lines:
    if line.startswith("v "):verts.append([float(s) for s in line.split()[1:4]])
    elif line.startswith("vt "):uv.append([float(s) for s in line.split()[1:3]])
    elif line.startswith("g "):g=line[2:].strip()
    elif line.startswith("f ") and g=="body":
        body_faces.append([(int(t.split('/')[0])-1,int(t.split('/')[1])-1) for t in line.split()[1:]])
verts=np.array(verts);uv=np.array(uv)
rig=json.loads((CACHE/"default.mhskel").read_text(encoding="utf8"))
skin=json.loads((CACHE/"default_weights.mhw").read_text(encoding="utf8"))["weights"]
def joint(name,tail=False):return np.mean(verts[rig["joints"][rig["bones"][name]["tail" if tail else "head"]]],axis=0)
def unit(v):return v/max(np.linalg.norm(v),1e-9)
wrist=joint("wrist.R")
forward=unit(joint("finger3-1.R")-wrist)
right=joint("finger5-1.R")-joint("finger2-1.R")
right=unit(right-forward*np.dot(forward,right))
up=unit(np.cross(right,forward))
basis=np.array([right,up,-forward])
def local(p):return (p-wrist) @ basis.T * .1
v=local(verts)
bone_names=[name for name in rig["bones"] if name.endswith(".R") and name.startswith(("finger","metacarpal","wrist","lowerarm"))]
w=np.zeros((len(v),len(bone_names)))
for j,name in enumerate(bone_names):
    for idx,weight in skin.get(name,[]):w[idx,j]+=weight
keep=np.logical_and(w.sum(axis=1)>.978,v[:,2]<.192)
chosen=[face for face in body_faces if all(keep[i] for i,t in face)]
idx=np.array(sorted({i for f in chosen for i,_ in f}))
idx_lookup={i:k for k,i in enumerate(idx)}
vertices=v[idx]
weights=w[idx];weights/=np.maximum(1e-9,weights.sum(axis=1))[:,None]
heads={b:local(joint(b)) for b in bone_names}
tails={b:local(joint(b,True)) for b in bone_names}
parents={b:rig["bones"][b]["parent"] for b in bone_names}
def skin_mats(angles):
    cache={}
    def pose(b):
        if b in cache:return cache[b]
        parent=pose(parents[b]) if parents[b] in heads else np.eye(4)
        m=np.eye(4);r=Rotation.from_euler('xyz',angles.get(b,[0.,0.,0.]),degrees=True).as_matrix()
        m[:3,:3]=r;m[:3,3]=heads[b]-r@heads[b]
        cache[b]=parent@m
        return cache[b]
    return {b:pose(b) for b in bone_names}
def point(m,p):return m[:3,:3]@p+m[:3,3]
def finger_name(f,n):return f"finger{f}-{n}.R"
def pose_with_soft_fingers(grasp):
    angles={}
    for f in range(1,6):
        bends=([-25,-16,-12] if f==1 else [-43-.5*f,-49-f,-32-f]) if grasp else ([0,0,0] if f<3 else [-18-f*1.7,-14-f*2,-8-f])
        for n in [1,2,3]:angles[finger_name(f,n)]=[bends[n-1],0,0]
    return angles
def make_pinch():
    base=pose_with_soft_fingers(False)
    index=finger_name(2,3);thumb=finger_name(1,3)
    contact=.47*tails[index]+.53*tails[thumb]+np.array([.001,-.008,.004])
    vars=[finger_name(f,n) for f in [1,2] for n in [1,2,3]]
    def ang(a):
        out=base.copy()
        for i,name in enumerate(vars):out[name]=[a[i*2],a[i*2+1],0.]
        return out
    def residual(a):
        m=skin_mats(ang(a))
        tips=[point(m[q],tails[q]) for q in [thumb,index]]
        return np.concatenate([(tips[0]-contact)*900,(tips[1]-(contact+[.001,.003,0]))*900,a*.008])
    a=least_squares(residual,np.zeros(12),bounds=(np.tile([-80,-55],6),np.tile([42,55],6)),max_nfev=170).x
    result=ang(a)
    m=skin_mats(result)
    anchor=(point(m[thumb],tails[thumb])+point(m[index],tails[index]))*.5
    return result,anchor
pinch,pinch_anchor=make_pinch()
wrap=pose_with_soft_fingers(True)
wrap[finger_name(1,1)]=[-18,-28,14]
pointing=pose_with_soft_fingers(False)
for digit in [3,4,5]:
    for section, angle in enumerate([-55,-65,-33],1):
        pointing[finger_name(digit,section)]=[angle,0,0]
pointing[finger_name(1,1)]=[-27,-16,8]
point_bone=finger_name(2,3)
point_anchor=point(skin_mats(pointing)[point_bone],tails[point_bone])
def deform(angles):
    m=skin_mats(angles);p=np.zeros_like(vertices)
    for j,b in enumerate(bone_names):
        p+=weights[:,j,None]*(vertices@m[b][:3,:3].T+m[b][:3,3])
    return p
# Keep loop UVs because neighbouring faces may use distinct seam coordinates.
source=Image.open(CACHE/"skin.png").convert("RGB")
uvset=np.array([uv[t] for f in chosen for _,t in f])
x0=max(0,int(uvset[:,0].min()*source.width)-12);x1=min(source.width,int(uvset[:,0].max()*source.width)+13)
y0=max(0,int((1-uvset[:,1].max())*source.height)-12);y1=min(source.height,int((1-uvset[:,1].min())*source.height)+13)
crop=source.crop((x0,y0,x1,y1))
mask=Image.new("L",crop.size);draw=ImageDraw.Draw(mask)
face_verts=[];loop_uv=[]
for f in chosen:
    pts=[(uv[t,0]*source.width-x0,(1-uv[t,1])*source.height-y0) for _,t in f]
    draw.polygon(pts,fill=255)
    draw.line(pts+[pts[0]],fill=255,width=6)
    ids=[idx_lookup[i] for i,t in f]
    face_verts.append(ids)
    loop_uv.extend([(x/crop.width,1-y/crop.height) for x,y in pts])
atlas=Image.new("RGB",crop.size,(176,130,105))
atlas.paste(crop,(0,0),mask)
atlas.thumbnail((1024,1024),Image.Resampling.LANCZOS)
atlas=Image.fromarray(np.uint8(skin_palette(atlas)))
atlas.save(ART/"hand-color.jpg",quality=96)
a=np.asarray(atlas.convert('L'),float)/255
detail=a-gaussian_filter(a,2.)
rng=np.random.default_rng(23)
relief=gaussian_filter(detail,.55)+gaussian_filter(rng.normal(0,.023,a.shape),.55)
gy,gx=np.gradient(relief)
normal=np.dstack([-gx*1.28,-gy*1.28,np.ones_like(gx)])
normal/=np.linalg.norm(normal,axis=-1)[:,:,None]
Image.fromarray(np.uint8((normal*.5+.5)*255)).save(ART/"hand-normal.png")
linen=Image.open(ROOT/'native/surfaces/linen-color.jpg').convert('L').resize((768,768))
cloth=np.array(linen)/255.
Image.fromarray(np.uint8(np.clip(np.array([57,65,80])[None,None,:]*(.28+cloth[:,:,None]*1.13),0,255))).save(ART/"field-jacket.jpg",quality=95)
arm_direction=unit(local(joint("lowerarm02.R"))-local(wrist))
# Native authoring uses Blender XYZ with Z up. The JSON retains Godot local
# coordinates; the modelling step changes basis once before glTF conversion.
def arr(a):return np.round(np.array(a),6).tolist()
info={"vertices":arr(vertices),"pinch":arr(deform(pinch)),"wrap":arr(deform(wrap)),"point":arr(deform(pointing)),
      "faces":face_verts,"uv":arr(loop_uv),"arm":arr(arm_direction),
      "pinch_at":arr(pinch_anchor),"grip_at":[0,-.034,-.077],"point_at":arr(point_anchor)}
(ART/"hand-mesh.json").write_text(json.dumps(info,separators=(',',':')),encoding='utf8')
print("Selected hand",len(vertices),"vertices",len(chosen),"faces; pinch",info["pinch_at"],"source UV crop",crop.size,"arm",info["arm"])
