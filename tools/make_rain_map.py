"""Tileable bead heights, meniscus normals and drainage traces for window glass."""
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

n=768
rng=np.random.default_rng(2914)
height=np.zeros((n,n),np.float32)
trail=np.zeros_like(height)
for i in range(2350):
    x,y=rng.integers(0,n,2)
    r=rng.uniform(1.3,3.8) if i>148 else rng.uniform(4.2,10.2)
    ry=r*rng.uniform(.92,1.58)
    extent=int(np.ceil(ry*1.6))+2
    yy,xx=np.mgrid[-extent:extent+1,-extent:extent+1]
    d=((xx+.12*r*np.sin(yy/r))/(r*(1+.08*np.sin(i))))**2+(yy/ry)**2
    cap=np.sqrt(np.clip(1-d,0,1))*min(r/3,1.4)
    ix=np.ix_((y+yy[:,0])%n,(x+xx[0])%n)
    height[ix]=np.maximum(height[ix],cap)
    if i<110:
        length=rng.integers(14,110)
        dy=np.arange(length)
        dx=np.round(1.7*np.sin(dy*.073+i*.55)).astype(int)
        for k in [-1,0,1]:
            trail[(y-dy)%n,(x+dx+k)%n]=np.maximum(trail[(y-dy)%n,(x+dx+k)%n],.82*(1-dy/length)**.5)
h=gaussian_filter(height,.65,mode="wrap")
gx=(np.roll(h,-1,1)-np.roll(h,1,1))*.5
gy=(np.roll(h,-1,0)-np.roll(h,1,0))*.5
rgba=np.stack([.5+gx*1.72,.5+gy*1.72,np.clip(h,0,1),gaussian_filter(trail,1.,mode='wrap')],axis=-1)
out=Path(__file__).resolve().parents[1]/"native"/"atmosphere"
out.mkdir(exist_ok=True)
Image.fromarray(np.uint8(255*np.clip(rgba,0,1))).save(out/"rain-beads.png",optimize=True)
