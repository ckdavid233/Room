"""Author a reversible portrait finish on the verified MIT Rocketbox asset.

Only crown POSITION/NORMAL and the body atlas are edited. Animated eye cards,
skin/face geometry, all FACS buffers, rig, weights and interactions stay intact.
"""
import io
import json
import struct
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

root=Path(__file__).resolve().parents[1]/"native/mirror"
src=root/"rocketbox_male04.glb"
target=root/"rocketbox_male04_portrait.glb"
original=src.read_bytes()
n,code=struct.unpack_from("<I4s",original,12)
assert code==b"JSON"
info=json.loads(original[20:20+n])
old=json.loads(original[20:20+n])
bin_=original[28+n:]
parts=[bytearray(bin_[v.get("byteOffset",0):v.get("byteOffset",0)+v["byteLength"]]) for v in info["bufferViews"]]
shell=next(v for v in info["meshes"] if v["name"]=="Mesh")
which=lambda name: next(p for p in shell["primitives"] if info["materials"][p["material"]]["name"]==name)
types={5126:"<f4",5123:"<u2",5125:"<u4"}
dims={"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4}
def acc(i):
    a=info["accessors"][i]
    v=a["bufferView"]
    k=dims[a["type"]]
    assert "byteStride" not in info["bufferViews"][v]
    raw=np.frombuffer(parts[v],dtype=types[a["componentType"]],count=a["count"]*k,offset=a.get("byteOffset",0))
    return raw.reshape(-1,k)

def smooth(x,a,b):
    x=np.clip((x-a)/(b-a),0.,1.)
    return x*x*(3.-2.*x)

hair=which("m006_opacity")["attributes"]
vertices=acc(hair["POSITION"])
normals=acc(hair["NORMAL"])
before=vertices.copy().astype(float)
vx,vy,vz=before.T
# The brow and lash cards share this primitive. Guard them geometrically:
# above-eye band starts 45mm higher than the eyebrow region; side bulk
# blends in only beyond the temples, where cards bind to the scalp.
top=smooth(vy,1.665,1.773)
side=smooth(np.abs(vx),.071,.114)*smooth(vy,1.665,1.708)
affected=(top+side)>0.
assert np.count_nonzero(affected)>250
assert not affected[vy<1.665].any()
vertices[:,0]=vx*(1.-.068*side-.022*top)
vertices[:,1]=vy-.018*top
vertices[:,2]=vz-(vz-.008)*(.039*top+.023*side)
vec=(vertices-np.array([0.,1.676,.012]))/np.array([.116,.113,.122])**2
vec/=np.maximum(1e-8,np.linalg.norm(vec,axis=1,keepdims=True))
src_n=normals.copy()
# Across the broad overlapping cards use smooth scalp volume normals.
# Preserve a larger fraction near roots and the tips of individual curls.
mix=np.clip(.60*top+.42*side,0.,.78)[:,None]
new_n=(1.-mix)*src_n+mix*vec
new_n/=np.maximum(1e-8,np.linalg.norm(new_n,axis=1,keepdims=True))
normals[affected]=new_n[affected]
for key,value in (("min",vertices.min(0)),("max",vertices.max(0))):
    info["accessors"][hair["POSITION"]][key]=value.tolist()
assert np.array_equal(vertices[~affected],before[~affected].astype("<f4"))
assert np.array_equal(normals[~affected],src_n[~affected])

def getsample(name):
    return next(v for v in info["images"] if v.get("name")==name)
def texture(name):
    return Image.open(io.BytesIO(parts[getsample(name)["bufferView"]])).convert("RGB")

# Refinish only the visibly saturated printed shirt material; use a UV
# raster mask restricted to torso-front triangles to preserve skin, jacket,
# baked shadows and the patterned sneakers in the same original atlas.
body=which("m006_body")
body_mesh=acc(body["attributes"]["POSITION"])
body_uv=acc(body["attributes"]["TEXCOORD_0"])
tris=acc(body["indices"]).reshape(-1,3)
centroid=body_mesh[tris].mean(1)
selected=(abs(centroid[:,0])<.22)&(centroid[:,1]>.94)&(centroid[:,1]<1.52)&(centroid[:,2]>.048)
colour=texture("m006_body_color")
ensure=Image.new("L",colour.size)
d=ImageDraw.Draw(ensure)
for tri in body_uv[tris[selected]]:
    coords=[(float(x)*colour.width,float(y)*colour.height) for x,y in tri]
    d.polygon(coords,fill=255)
mask=np.asarray(ensure.filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(1.55)),float)/255.
rgb=np.asarray(colour).astype(float)
r,g,b=rgb.transpose(2,0,1)
teal=smooth(np.minimum(g-r,b-r),13.,78.)
print_tone=smooth(np.minimum(r-g,b-g),8.,44.)
strength=(np.maximum(teal,print_tone)*mask*.91)[...,None]
grey=(.2126*r+.7152*g+.0722*b)[...,None]
neutral=np.clip(grey*.56+np.array([19.,32.,34.]),0.,255.)
finished=np.uint8(np.clip(rgb+(neutral-rgb)*strength+.5,0.,255.))
tex=getsample("m006_body_color")
encoded=io.BytesIO()
Image.fromarray(finished).save(encoded,format="PNG",optimize=True)
parts[tex["bufferView"]]=encoded.getvalue()
tex["mimeType"]="image/png"

# The source specular atlas contains the original photographic face
# zones. A conservative remap gives a matte cheek, believable bridge and
# t-zone, without making the eyes or skin into metallic surfaces.
spec=np.asarray(texture("m006_head_specular").convert("L").filter(ImageFilter.GaussianBlur(1.7)),float)/255.
rough=np.clip(.86-.40*smooth(spec,.04,.83),.48,.86)
Image.fromarray(np.uint8(rough*255.+.5)).save(root/"rocketbox-portrait-skin-rough.png",optimize=True)

# Pack all other binary buffers byte-for-byte, including every face morph.
bl=bytearray()
for idx,(v,part) in enumerate(zip(info["bufferViews"],parts)):
    prev=old["bufferViews"][idx]
    if idx not in (info["accessors"][hair["POSITION"]]["bufferView"],info["accessors"][hair["NORMAL"]]["bufferView"],tex["bufferView"]):
        assert bytes(part)==bin_[prev.get("byteOffset",0):prev.get("byteOffset",0)+prev["byteLength"]],idx
    v["byteOffset"]=len(bl)
    v["byteLength"]=len(part)
    bl.extend(part)
    bl.extend(b"\0"*((-len(bl))%4))
info["buffers"][0]["byteLength"]=len(bl)
assert old["nodes"]==info["nodes"] and old["skins"]==info["skins"]
j=json.dumps(info,separators=(",",":"),ensure_ascii=False).encode("utf-8")
j+=b" "*((-len(j))%4)
out=struct.pack("<4sII",b"glTF",2,28+len(j)+len(bl))+struct.pack("<I4s",len(j),b"JSON")+j+struct.pack("<I4s",len(bl),b"BIN\0")+bl
target.write_bytes(out)
print(f"PORTRAIT: {np.count_nonzero(affected)} crown vertices; {np.count_nonzero(strength>.25)} shirt texels; all rig/morph/unrelated buffers identical; {len(out)} bytes")
