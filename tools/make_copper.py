"""Generate a tileable hand-hammered and brushed copper PBR set in tool space."""
from pathlib import Path
import numpy as np
from scipy.ndimage import gaussian_filter
from scipy.spatial import cKDTree
from PIL import Image
out=Path(__file__).resolve().parents[1]/"artwork/tea"
w,h=1408,640
y,x=np.mgrid[:h,:w]
rng=np.random.default_rng(820)
# Almost periodic courses with hand spacing and overlapping peen footprints.
nx,ny=58,24
centres=[]
for j in range(ny):
    for i in range(nx):
        centres.append((((i+.5*(j%2)+rng.normal(0,.17))/nx*w)%w,((j+rng.normal(0,.17))/ny*h)%h))
tree=cKDTree(np.asarray(centres),boxsize=[w,h])
query=np.column_stack((x.ravel(),y.ravel()))
r,idx=tree.query(query,k=3)
gains=rng.uniform(.58,1.03,len(centres))
relief=-np.sum(gains[idx]*np.exp(-((r/12.)**2)),axis=1).reshape(h,w)
relief=gaussian_filter(relief,1.35,mode="wrap")
grain=gaussian_filter(rng.normal(0,1,(h,w)),[.4,4.1],mode="wrap")
mottle=gaussian_filter(rng.normal(0,1,(h,w)),9.,mode="wrap")
mottle/=max(.0001,mottle.std())
gy,gx=np.gradient(relief+.024*grain)
n=np.dstack([-gx*2.85,gy*2.85,np.ones_like(gx)])
n/=np.linalg.norm(n,axis=-1)[:,:,None]
Image.fromarray(((n*.5+.5)*255).astype("uint8")).save(out/"copper-normal.png")
tone=.96+.032*mottle+.042*(relief-relief.mean())+.022*grain
rgb=np.array([196,131,91])[None,None,:]*tone[...,None]
Image.fromarray(np.clip(rgb,0,255).astype("uint8")).save(out/"copper-color.jpg",quality=95)
rough=np.clip(.27+.042*mottle+.035*relief+.05*grain,.16,.42)
metal=np.clip(.81+.012*mottle,.75,.88)
orm=np.uint8(np.clip(np.dstack([np.ones_like(rough),rough,metal]),0,1)*255)
Image.fromarray(orm).save(out/"copper-orm.png")
