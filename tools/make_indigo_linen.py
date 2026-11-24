"""Weave the duvet's unique cut panel over a CC0 scan of washed rough linen.

The whole cloth has one unwrapped colour, normal and roughness map. Stitched
selvedge, yarn changes and soft compression folds stay attached while it moves.
"""
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw,ImageFont
from scipy.ndimage import gaussian_filter, map_coordinates
root=Path(__file__).resolve().parents[1]
out=root/"native/bedding"
out.mkdir(parents=True,exist_ok=True)
n=2048
v,u=np.mgrid[:n,:n].astype(np.float32)/(n-1)
rng=np.random.default_rng(210)
def smo(s):
    z=gaussian_filter(rng.standard_normal((n,n)).astype(np.float32),s,mode="wrap")
    return z/(z.std()+1e-5)
def file(channel):
    path=root/"public/bedding"/("rough_linen-"+channel+".jpg")
    return np.asarray(Image.open(path).convert("RGB"),np.float32)/255.
def layer(im,warp,weft):
    size=np.array(im.shape[:2])
    uv=np.array([np.mod(weft,1)*size[0],np.mod(warp,1)*size[1]])
    return np.stack([map_coordinates(im[:,:,c],uv,order=1,mode='wrap') for c in range(3)],axis=2)
warp=u*3.5+.0009*np.sin(v*17)+.0005*np.sin(v*83)
weft=v*3.2+.0012*np.sin(u*24+v*3)
source=layer(file("color"),warp,weft)
s=source@np.array([.24,.62,.14],np.float32);s/=s.mean()
herring=np.sin(np.pi*2*(v*232+(np.abs((u*47)%1-.5)*1.28)))
macro=smo(51)*.014+smo((3,35))*.008
fabric=np.array([106.,129.,134.])*np.clip(.99+.88*(s-1.)+.017*herring+macro,.52,1.45)[...,None]
# Two restrained bands on the long edges of the duvet and a narrow woven
# selvedge. No new grid of painted shadows is baked into the textile.
side=np.minimum(u,1-u)
for at,width,ink in [(.019,.0042,[64,85,91]),(.028,.0015,[179,182,163]),(.036,.0017,[63,81,86]),(.087,.00085,[153,165,156])]:
    amount=np.exp(-((side-at)/(width+.00022*np.sin(v*18)))**4)*.73
    tinted=np.array(ink)*(s[...,None]*.71+.29)
    fabric=fabric*(1-amount[...,None])+tinted*amount[...,None]
relief=np.zeros_like(u)
for x,y,length,width,yaw,strength in [(0.15,.22,.17,.007,.58,.27),(.34,.56,.20,.009,-.51,.28),(.61,.29,.12,.007,.85,.33),
                                      (.78,.57,.23,.007,-.92,.26),(.44,.80,.16,.008,.15,.22),(.92,.31,.17,.006,.43,.28),
                                      (.21,.72,.13,.004,-.61,.32),(.64,.81,.19,.008,.55,.17)]:
    dx,dy=u-x,v-y
    a=dx*np.cos(yaw)+dy*np.sin(yaw);b=-dx*np.sin(yaw)+dy*np.cos(yaw)+.006*np.sin(a*24.)
    relief+=strength*np.exp(-(b/width)**2-(a/length)**2)
# The near-selvedge twin-needle seam leaves a real normal-map depression.
for at in [.010,.014]:relief-=.066*np.exp(-((side-at)/.0015)**2)
gy,gx=np.gradient(relief)
scanned=layer(file("normal"),warp,weft)*2-1
normal=np.stack([scanned[:,:,0]*.50-gx*12.,scanned[:,:,1]*.50+gy*12.,np.maximum(.64,scanned[:,:,2])],axis=-1)
normal/=np.linalg.norm(normal,axis=-1)[...,None]
thread=np.exp(-((side-.014)/.00065)**2)*(.5+.5*np.tanh(np.sin(v*2*np.pi*540)*3.1))
fabric+=thread[...,None]*11.
im=Image.fromarray(np.uint8(np.clip(fabric,0,255)))
# A tiny size tab sewn at the foot: useful as an orientation marker.
d=ImageDraw.Draw(im)
xx,yy=int(n*.875),int(n*.082)
d.rounded_rectangle((xx,yy,xx+82,yy+36),radius=2,fill=(163,161,137),outline=(117,120,104),width=2)
d.text((xx+9,yy+7),"AF / 07",font=ImageFont.truetype("C:/Windows/Fonts/consola.ttf",15),fill=(72,78,70))
im.save(out/"estuary-indigo.jpg",quality=95)
Image.fromarray(np.uint8((normal*.5+.5)*255)).save(out/"estuary-normal.jpg",quality=95)
rough=np.clip(.84+.078*(1-s)+.018*macro,.72,.98)
Image.fromarray(np.uint8(rough*255)).save(out/"estuary-rough.jpg",quality=90)
