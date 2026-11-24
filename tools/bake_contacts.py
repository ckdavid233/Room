"""Bake short-range cosine-weighted ambient visibility on the floor and back wall.
Run tools/export-occluders.gd first. Input is world-space triangle vertices (float32).
"""
import os
from pathlib import Path
import sys
import math
import numpy as np
from numba import njit, prange
from PIL import Image

tri=np.fromfile(sys.argv[1],dtype='<f4').reshape(-1,3,3)
center=tri.mean(axis=1)
lo=tri.min(axis=1)
hi=tri.max(axis=1)
nodes=[]; bounds=[]; indices=[]
def split(ids):
    idx=len(nodes)
    mn=lo[ids].min(axis=0);mx=hi[ids].max(axis=0)
    nodes.append([0,0,0,0]); bounds.append([*mn,*mx])
    if len(ids)<=10:
        nodes[idx][2:]=[len(indices),len(ids)];indices.extend(ids)
    else:
        axis=int(np.argmax(np.ptp(center[ids],axis=0)))
        mid=len(ids)//2
        ordered=ids[np.argpartition(center[ids,axis],mid)]
        nodes[idx][:2]=[split(ordered[:mid]),split(ordered[mid:])]
    return idx
split(np.arange(len(tri),dtype=np.int32))
nodes=np.asarray(nodes,dtype=np.int32);bounds=np.asarray(bounds,dtype=np.float32)
tri=tri[np.asarray(indices)]
tri[:,1]-=tri[:,0];tri[:,2]-=tri[:,0]
print('BVH',len(nodes),'nodes,',len(tri),'triangles',flush=True)

@njit(fastmath=True)
def ray(ox,oy,oz,dx,dy,dz,tree,bb,faces):
    best=1.05
    stack=np.empty(64,np.int32); stack[0]=0;n=1
    ix=1./(dx+1e-12);iy=1./(dy+1e-12);iz=1./(dz+1e-12)
    while n:
        n-=1;node=stack[n]
        b=bb[node]
        x1=(b[0]-ox)*ix;x2=(b[3]-ox)*ix
        y1=(b[1]-oy)*iy;y2=(b[4]-oy)*iy
        z1=(b[2]-oz)*iz;z2=(b[5]-oz)*iz
        if max(min(x1,x2),min(y1,y2),min(z1,z2),0.)>min(max(x1,x2),max(y1,y2),max(z1,z2),best):continue
        leaf=tree[node,3]
        if leaf==0:
            stack[n]=tree[node,0];stack[n+1]=tree[node,1];n+=2
            continue
        start=tree[node,2]
        for f in range(start,start+leaf):
            edge=faces[f,2];a=faces[f,1];v=faces[f,0]
            px=dy*edge[2]-dz*edge[1];py=dz*edge[0]-dx*edge[2];pz=dx*edge[1]-dy*edge[0]
            det=a[0]*px+a[1]*py+a[2]*pz
            if abs(det)<1e-9:continue
            tx=ox-v[0];ty=oy-v[1];tz=oz-v[2];inv=1./det
            u=(tx*px+ty*py+tz*pz)*inv
            if u<0 or u>1:continue
            qx=ty*a[2]-tz*a[1];qy=tz*a[0]-tx*a[2];qz=tx*a[1]-ty*a[0]
            w=(dx*qx+dy*qy+dz*qz)*inv
            if w<0 or u+w>1:continue
            t=(edge[0]*qx+edge[1]*qy+edge[2]*qz)*inv
            if .003<t<best:best=t
    return best

@njit(parallel=True,fastmath=True)
def bake(width,height,wall,tree,bb,faces,house=False):
    image=np.empty((height,width),np.uint8)
    samples=48
    for y in prange(height):
        for x in range(width):
            ox=(x+.5)/width*6.4-3.2
            oy=.026 if not wall else (1-(y+.5)/height)*3
            oz=(y+.5)/height*5.6-2.8 if not wall else -2.787
            if house:
                ox=.4+(x+.5)/width*9.2
                oz=-5.61+(y+.5)/height*10.55
                oy=.023
            spin=6.283*((x*29+y*37)%127)/127.
            occ=0.
            for s in range(samples):
                radius=math.sqrt((s+.5)/samples);normal=math.sqrt(1-radius*radius)
                phi=s*2.399963229728653+spin
                dx=radius*math.cos(phi);side=radius*math.sin(phi)
                d=ray(ox,oy,oz,dx,side if wall else normal,normal if wall else side,tree,bb,faces)
                occ+=1-d/1.05
            image[y,x]=round(255*max(.17,1.-.94*occ/samples))
    return image
dest=Path(__file__).resolve().parents[1]/'native/surfaces'
house='--house' in sys.argv
outputs=[('floor-visibility',640,560,False),('back-visibility',640,300,True)]
if house:
    dest=dest.parent/'home'
    outputs=[('contact-shadows',736,844,False)]
for filename,w,h,wall in outputs:
    img=bake(w,h,wall,nodes,bounds,tri,house)
    Image.fromarray(img).save(dest/(filename+'.png'))
    print(filename, img.min(),round(float(img.mean()),1),img.max(),flush=True)

