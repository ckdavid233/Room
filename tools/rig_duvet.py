"""Add a bilinear deformation cage to the existing morph-animated glTF duvet.

The high-resolution sewn surfaces keep their original UVs, morphs and normals.
Only eight cloth primitives receive four joint influences apiece.
"""
import json
from pathlib import Path
import struct
import sys
import numpy as np
from scipy.spatial import cKDTree

ROOT=Path(__file__).resolve().parents[1]
PATH=Path(sys.argv[1]).resolve() if len(sys.argv)>1 else ROOT/"native/assets/room.glb"
w,h=9,8
payload=PATH.read_bytes()
size=struct.unpack_from("<I",payload,12)[0]
doc=json.loads(payload[20:20+size])
binary=bytearray(payload[28+size:])
if any(s.get("name")=="AfterlightLinen" for s in doc.get("skins",[])):
    if not PATH.with_name("duvet_cage.json").exists():raise RuntimeError("Missing control geometry, rebuild the base GLB")
    print("Duvet rig already present")
    raise SystemExit()
def vertices(a):
    acc=doc["accessors"][a]; view=doc["bufferViews"][acc["bufferView"]]
    assert acc["componentType"]==5126 and acc["type"]=="VEC3"
    return np.ndarray((acc["count"],3),dtype="<f4",buffer=binary,offset=view.get("byteOffset",0)+acc.get("byteOffset",0),strides=(view.get("byteStride",12),4)).copy()
def append(values,kind,component,target=None):
    global binary
    while len(binary)%4:binary+=b"\0"
    start=len(binary)
    data=values.tobytes()
    binary+=data
    view={"buffer":0,"byteOffset":start,"byteLength":len(data)}
    if target:view["target"]=target
    doc["bufferViews"].append(view)
    doc["accessors"].append({"bufferView":len(doc["bufferViews"])-1,"componentType":component,"count":len(values),"type":kind})
    return len(doc["accessors"])-1

ids=[i for i,node in enumerate(doc["nodes"]) if "mesh" in node and
     any("targets" in p for p in doc["meshes"][node["mesh"]]["primitives"])]
if len(ids)!=8:raise RuntimeError(f"Expected eight cloth meshes, got {len(ids)}")
parent=next(i for i,node in enumerate(doc["nodes"]) if ids[0] in node.get("children",[]))
prim=doc["meshes"][doc["nodes"][ids[0]]["mesh"]]["primitives"][0]
v0=vertices(prim["attributes"]["POSITION"])
delta=vertices(prim["targets"][0]["POSITION"])
# The cage follows the textile in material coordinates. Unlike a uniform
# world-space grid, the side hems remain their own particle rows.
uvacc=doc["accessors"][prim["attributes"]["TEXCOORD_0"]]
uvview=doc["bufferViews"][uvacc["bufferView"]]
uv=np.ndarray((uvacc["count"],2),dtype="<f4",buffer=binary,offset=uvview.get("byteOffset",0)+uvacc.get("byteOffset",0),strides=(uvview.get("byteStride",8),4)).copy()
axes=uv.copy()
# Choose the column and row directions so that in the game u is east, v is south.
for dim,coord in [(0,0),(1,2)]:
    if np.corrcoef(axes[:,dim],v0[:,coord])[0,1]<0:axes[:,dim]=1-axes[:,dim]
grid=np.stack(np.meshgrid(np.linspace(0,1,w),np.linspace(0,1,h)),axis=-1).reshape(-1,2)
idx=cKDTree(axes).query(grid)[1]
rest=v0[idx].copy()
made=rest+delta[idx]
tree=cKDTree(v0)
root_joint=len(doc["nodes"])
doc["nodes"].append({"name":"AfterlightLinenRoot","children":[]})
doc["nodes"][parent].setdefault("children",[]).append(root_joint)
joints=[root_joint]
for n,p in enumerate(rest):
    index=len(doc["nodes"])
    doc["nodes"].append({"name":f"Linen_{n:02d}","translation":p.tolist()})
    doc["nodes"][root_joint]["children"].append(index)
    joints.append(index)
for node_id in ids:
    node=doc["nodes"][node_id]
    node["skin"]=len(doc.get("skins",[]))
    for p in doc["meshes"][node["mesh"]]["primitives"]:
        coords=vertices(p["attributes"]["POSITION"])
        binding_uv=axes if node_id==ids[0] else axes[tree.query(coords)[1]]
        frac=np.clip(binding_uv,0,1)*np.array([w-1,h-1])
        base=np.minimum(np.floor(frac).astype(int),[w-2,h-2])
        u,v=(frac-base).T
        k=base[:,0]+base[:,1]*w+1
        nodes=np.stack([k,k+1,k+w,k+w+1],axis=-1).astype("<u2")
        weights=np.stack([(1-u)*(1-v),u*(1-v),(1-u)*v,u*v],axis=-1).astype("<f4")
        p["attributes"]["JOINTS_0"]=append(nodes,"VEC4",5123,34962)
        p["attributes"]["WEIGHTS_0"]=append(weights,"VEC4",5126,34962)
inv=np.repeat(np.eye(4,dtype="<f4")[None,:,:],len(joints),axis=0)
inv[1:,3,:3]=-rest
doc.setdefault("skins",[]).append({"name":"AfterlightLinen","skeleton":root_joint,"joints":joints,
                                    "inverseBindMatrices":append(inv,"MAT4",5126)})
doc["buffers"][0]["byteLength"]=len(binary)
meta=json.dumps(doc,separators=(",",":"),ensure_ascii=False).encode()
meta+=b" "*((-len(meta))%4)
binary+=b"\0"*((-len(binary))%4)
new=struct.pack("<4sII",b"glTF",2,28+len(meta)+len(binary))+struct.pack("<I4s",len(meta),b"JSON")+meta+struct.pack("<I4s",len(binary),b"BIN\0")+binary
temp=PATH.with_suffix(".building")
temp.write_bytes(new)
temp.replace(PATH)
PATH.with_name("duvet_cage.json").write_text(json.dumps({"columns":w,"rows":h,
    "loose":np.round(rest.astype(float),6).tolist(),"made":np.round(made.astype(float),6).tolist()},separators=(",",":")),encoding="utf8")
print("Rigged",len(ids),"cloth surfaces with",len(rest),"control particles")
