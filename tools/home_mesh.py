"""Build indexed, metre-scaled glTF meshes. The axes match the game's floor plan."""
from pathlib import Path
from collections import defaultdict
from math import cos, sin, pi, sqrt
import struct, json
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "native/home"
OUT.mkdir(exist_ok=True)
materials = {}
parts = defaultdict(dict)
origins = {}
group = "Envelope"

def finish(name, color, rough=.55, metal=0):
    rgb = [int(color[i:i+2],16)/255 for i in (0,2,4)]
    linear = [v/12.92 if v<=.04045 else ((v+.055)/1.055)**2.4 for v in rgb]
    materials[name] = dict(name=name,pbrMetallicRoughness=dict(baseColorFactor=linear+[1],roughnessFactor=rough,metallicFactor=metal))
    return name

def select(name, at=(0,0,0)):
    global group
    group = name
    origins[name] = np.array(at)

def patch(mat, points, faces, normals=None, uv=None):
    p=np.asarray(points,dtype=float)
    ix=np.asarray(faces,dtype=int)
    if normals is None:
        normals=np.zeros_like(p)
        n=np.cross(p[ix[:,1]]-p[ix[:,0]],p[ix[:,2]]-p[ix[:,0]])
        for col in range(3): np.add.at(normals,ix[:,col],n)
        normals/=np.maximum(np.linalg.norm(normals,axis=1)[:,None],1e-10)
    if uv is None: uv=np.column_stack((p[:,0],-p[:,1]))
    section=parts[group].setdefault(mat,[[],[],[],[],0])
    section[0].append(p-origins.get(group,0))
    section[1].append(normals)
    section[2].append(uv)
    section[3].append(ix+section[4])
    section[4]+=len(p)

def box(m,at,size,r=.0,turn=0):
    # Face grids project onto a rounded cuboid, preserving physically scaled UVs.
    at=np.array(at); half=np.asarray(size)*.5
    r=min(r,float(min(half))*.96)
    rot=np.array([[cos(turn),0,sin(turn)],[0,1,0],[-sin(turn),0,cos(turn)]])
    def ticks(h):
        if r<.0001:return [-h,h]
        return [-h,-h+r*.48,-h+r,h-r,h-r*.48,h]
    for a,b,c in [(0,1,2),(1,2,0),(2,0,1)]:
        for side in [1,-1]:
            u=ticks(half[b]);v=ticks(half[c])
            p=np.zeros((len(u)*len(v),3));p[:,a]=side*half[a]
            p[:,b]=np.tile(u,len(v));p[:,c]=np.repeat(v,len(u))
            if r>.0001:
                core=np.clip(p,-half+r,half-r)
                n=p-core
                n/=np.maximum(np.linalg.norm(n,axis=1)[:,None],1e-10)
                p=core+n*r
            else:
                n=np.zeros_like(p);n[:,a]=side
            indices=[]
            for j in range(len(v)-1):
                for i in range(len(u)-1):
                    k=j*len(u)+i
                    tris=[(k,k+1,k+len(u)+1),(k,k+len(u)+1,k+len(u))]
                    indices.extend(tris if side>0 else [t[::-1] for t in tris])
            # Horizontal faces keep a coherent grain across adjoining boards.
            uv=np.column_stack((p[:,2],-p[:,1])) if a==0 else np.column_stack((p[:,0],p[:,2] if a==1 else -p[:,1]))
            uv+=np.array([at[2] if a==0 else at[0],at[2] if a==1 else -at[1]])
            patch(m,p@rot.T+at,indices,n@rot.T,uv)

def loft(m,rings,wrap=True,cap=True):
    arr=np.asarray(rings,dtype=float); rows,cols,_=arr.shape
    pts=arr.reshape(-1,3); faces=[]
    for j in range(rows-1):
        for i in range(cols if wrap else cols-1):
            k=j*cols+i;b=j*cols+(i+1)%cols
            faces.extend([(k,b,b+cols),(k,b+cols,k+cols)])
    if cap:
        pts=np.vstack([pts,arr[0].mean(0),arr[-1].mean(0)])
        for i in range(cols):
            b=(i+1)%cols
            faces.extend([(len(pts)-2,b,i),(len(pts)-1,(rows-1)*cols+i,(rows-1)*cols+b)])
    uv=np.column_stack([pts[:,0]+pts[:,2]*.67,-pts[:,1]+pts[:,2]*.39])
    patch(m,pts,faces,uv=uv)

def lathe(m,x,z,profile,n=48):
    loft(m,[[(x+rad*cos(i*2*pi/n),y,z-rad*sin(i*2*pi/n)) for i in range(n)] for y,rad in profile])

def tube(m,points,r,n=12):
    p=np.asarray(points,dtype=float)
    axis=p[-1]-p[0];axis/=max(np.linalg.norm(axis),1e-8)
    ref=np.eye(3)[np.argmin(abs(axis))]
    rings=[]
    for j,pt in enumerate(p):
        d=p[min(j+1,len(p)-1)]-p[max(j-1,0)];d/=max(np.linalg.norm(d),1e-8)
        a=np.cross(d,ref)
        if np.linalg.norm(a)<1e-5:a=np.cross(d,[1,0,0])
        a/=max(np.linalg.norm(a),1e-8); b=np.cross(d,a)
        rings.append([pt+r*(a*cos(i*2*pi/n)+b*sin(i*2*pi/n)) for i in range(n)])
    loft(m,rings)

def ellipsoid(m,at,radii,turn=0,n=32,rings=16,power=1,wrinkle=0):
    layers=[]
    def sp(x,p):return np.sign(x)*abs(x)**p
    for j in range(rings+1):
        phi=-pi*.5+.0001+(pi-.0002)*j/rings
        ring=[]
        for i in range(n):
            a=-2*pi*i/n
            dent=1+wrinkle*(.52*sin(13*a+3*phi)+.28*sin(19*a-5*phi)+.2*cos(9*a+10*phi))*abs(cos(phi))**2
            x=radii[0]*sp(cos(phi),power)*sp(cos(a),power)*dent
            z=radii[2]*sp(cos(phi),power)*sp(sin(a),power)*dent
            y=radii[1]*sp(sin(phi),power)
            ring.append([at[0]+cos(turn)*x+sin(turn)*z,at[1]+y,at[2]-sin(turn)*x+cos(turn)*z])
        layers.append(ring)
    loft(m,layers)

def panel(m,verts,uv=None):
    patch(m,verts,[(0,1,2),(0,2,3)],uv=uv if uv is not None else [(0,1),(1,1),(1,0),(0,0)])

def export(path):
    doc=dict(asset=dict(version="2.0",generator="Afterlight House Workshop"),scene=0,scenes=[dict(nodes=[])],nodes=[],meshes=[],materials=list(materials.values()),buffers=[],bufferViews=[],accessors=[])
    buf=bytearray()
    def acc(a,typ,component,bounds=False):
        a=np.asarray(a,dtype='<u4' if component==5125 else '<f4')
        while len(buf)%4:buf.append(0)
        view=len(doc['bufferViews'])
        doc['bufferViews'].append(dict(buffer=0,byteOffset=len(buf),byteLength=a.nbytes))
        buf.extend(a.tobytes())
        rec=dict(bufferView=view,componentType=component,count=len(a),type=typ)
        if bounds:rec.update(min=a.min(0).tolist(),max=a.max(0).tolist())
        idx=len(doc['accessors']);doc['accessors'].append(rec);return idx
    for name,surfs in parts.items():
        prim=[]
        for m,arrays in surfs.items():
            p,n,uv,ix=[np.concatenate(a) for a in arrays[:4]]
            attrs=dict(POSITION=acc(p,'VEC3',5126,True),NORMAL=acc(n,'VEC3',5126),TEXCOORD_0=acc(uv,'VEC2',5126))
            if m in ('Oak','Terrazzo','Kilim','WetStone','OutdoorOak'):
                world=p+origins[name]
                attrs['TEXCOORD_1']=acc(np.column_stack(((world[:,0]-.4)/9.2,(world[:,2]+5.61)/10.55)),'VEC2',5126)
            prim.append(dict(attributes=attrs,indices=acc(ix.reshape(-1),'SCALAR',5125),material=list(materials).index(m)))
        i=len(doc['nodes']);doc['nodes'].append(dict(name=name,mesh=i,translation=origins.get(name,np.zeros(3)).tolist()))
        doc['meshes'].append(dict(name=name,primitives=prim));doc['scenes'][0]['nodes'].append(i)
    doc['buffers']=[dict(byteLength=len(buf))]
    info=json.dumps(doc,separators=(',',':')).encode()
    info+=b' '*(-len(info)%4);buf.extend(b'\0'*(-len(buf)%4))
    path.write_bytes(struct.pack('<4sIIII',b'glTF',2,28+len(info)+len(buf),len(info),0x4e4f534a)+info+struct.pack('<II',len(buf),0x004e4942)+buf)
    print(path.name,len(doc['nodes']),len(buf)//1024,"KiB")
