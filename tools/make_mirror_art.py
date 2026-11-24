"""Painted joinery and the measured wear on the edge of a silvered mirror."""
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw,ImageFont
from scipy.ndimage import gaussian_filter
root=Path(__file__).resolve().parents[1]
art=root/'artwork/mirror';art.mkdir(exist_ok=True,parents=True)
out=root/'native/mirror';out.mkdir(exist_ok=True,parents=True)
rng=np.random.default_rng(490)
im=Image.open(root/'native/surfaces/walnut-color.jpg').convert('L').resize((1280,1280))
g=np.asarray(im,float);g=(g-np.mean(g))/max(1,np.std(g))
m=rng.normal(size=g.shape)
cloud=gaussian_filter(m,20);cloud/=cloud.std()
base=np.array([104,115,103])+g[:,:,None]*[3.2,3.4,3.2]+m[:,:,None]*.9+cloud[:,:,None]*1.35
pores=np.clip((-g-1.35)*.13,0,.21)
base=base*(1-pores[:,:,None])+np.array([112,91,67])*pores[:,:,None]
Image.fromarray(np.uint8(np.clip(base,0,255))).save(art/'painted-wood.jpg',quality=93)
plate=Image.new('RGB',(520,245),'#dddbc3');d=ImageDraw.Draw(plate)
d.rounded_rectangle((6,6,513,238),radius=25,outline='#34504a',width=6)
d.text((260,100),'07',font=ImageFont.truetype('C:/Windows/Fonts/georgiab.ttf',123),fill='#36504c',anchor='mm')
d.text((260,194),'E S T U A R Y   H O U S E',font=ImageFont.truetype('C:/Windows/Fonts/bahnschrift.ttf',18),fill='#526854',anchor='mm')
plate.save(art/'number-seven.jpg',quality=94)
h,w=1024,480
y,x=np.mgrid[0:h,0:w];u=(x+.5)/w;v=(y+.5)/h
# The outer line follows the physical arched crown, not the UV rectangle.
distance=np.minimum(np.minimum(u,1-u)*.69,(1-v)*1.47)
rise=.69/2
above=(1-v)*1.47-(1.47-rise)
arc=rise-np.sqrt(((u-.5)*.69)**2+np.maximum(0,above)**2)
distance=np.minimum(distance,arc)
grain=rng.normal(size=(h,w));cloud=gaussian_filter(grain,3.1);cloud/=cloud.std()
tarnish=np.clip((.005+cloud*.0017-distance)*250,0,1)*(.64+.30*rng.random((h,w)))
tarnish+=((distance<.026)&(grain>2.7))*.45
oil=np.zeros_like(grain)
for cx,cy,angle in [(.13,.70,-.26),(.86,.62,.41)]:
    xx=(u-cx)*np.cos(angle)+(v-cy)*2.12*np.sin(angle);yy=-(u-cx)*np.sin(angle)+(v-cy)*2.12*np.cos(angle)
    r=np.sqrt((xx*1.24)**2+(yy*.68)**2)
    oil+=np.exp(-(r/.055)**2)*(.40+.52*np.sin(r*1760+.68*np.sin(xx*57))**2)
Image.fromarray(np.uint8(np.clip(np.stack([tarnish,oil,rng.random((h,w))],axis=-1),0,1)*255)).save(out/'silver-patina.png')
