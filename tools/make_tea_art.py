"""Slip-glaze and ink artwork for the tea trolley, physically sized in the model."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
from scipy.ndimage import gaussian_filter
import numpy as np
ROOT=Path(__file__).resolve().parents[1]
out=ROOT/"artwork/tea"
out.mkdir(parents=True,exist_ok=True)
rng=np.random.default_rng(610)
w,h=1536,512
yy,xx=np.mgrid[:h,:w]
u=xx/w;v=yy/h
def noise(sigma):
    n=gaussian_filter(rng.normal(0,1,(h,w)),sigma,mode="wrap")
    return n/(n.std()+.001)
fine=noise(.55); orange=noise(1.5); tide=noise((4.4,11.))
flow=noise((14,4))
# The foot, body and rim are turned separately. Iron blooms break the pale glaze.
tone=.60+.047*flow+.036*tide+.022*orange+.013*fine
base=np.stack([123+tone*65,146+tone*62,144+tone*49],axis=-1)
boundary=.205+.012*tide+.007*np.sin(u*16*np.pi)
bare=np.clip((boundary-v)*170+.5,0,1)
clay=np.stack([151+fine*10,110+fine*9,73+fine*8],axis=-1)
base=base*(1-bare[...,None])+clay*bare[...,None]
iron=np.maximum(0,noise(.85)-1.95)*35+np.maximum(0,noise(1.6)-2.45)*28
base-=iron[...,None]*np.array([1.,1.12,1.20])
rim=.65*np.exp(-((v-.965)/(.011+.002*tide))**2)
base=base*(1-rim[...,None])+np.array([107,82,55])*rim[...,None]
# Cobalt double line and a small maker's mark at the edge.
for z in [.304,.314]:
    band=np.exp(-((v-z-.0008*flow)/.0026)**2)*.72
    base=base*(1-band[...,None])+np.array([60,91,103])*band[...,None]
Image.fromarray(np.uint8(np.clip(base[::-1],0,255))).save(out/"celadon.jpg",quality=94)
def f(size,serif=False,cjk=False):
    name="simsun.ttc" if cjk else ("georgia.ttf" if serif else "consola.ttf")
    return ImageFont.truetype("C:/Windows/Fonts/"+name,size)
def card(file,top,mid,number,color):
    im=Image.new("RGB",(650,600),(215,207,174))
    d=ImageDraw.Draw(im)
    d.rectangle((15,15,634,584),outline=color,width=5)
    d.rectangle((30,30,619,569),outline=color,width=1)
    d.text((57,56),"PIER TEA COMPANY",font=f(34,True),fill=color)
    d.line((57,112,588,112),fill=color,width=3)
    d.text((60,154),mid,font=f(108,cjk=True),fill=color)
    d.text((65,324),top,font=f(39,True),fill=color)
    d.line((61,396,591,396),fill=color,width=2)
    d.text((63,433),"HARBOUR BLEND",font=f(25),fill=color)
    d.text((63,486),"LOT   "+number+"      NET  60 g",font=f(25),fill=color)
    im.save(out/file,quality=94)
card("jasmine.jpg","Jasmine Green","茉莉","07",(62,91,68))
card("oolong.jpg","Roasted Oolong","焙茶","12",(113,75,54))
card("black.jpg","Osmanthus Black","金桂","21",(113,75,42))
im=Image.new("RGB",(520,520),(210,200,166));d=ImageDraw.Draw(im)
d.ellipse((8,8,511,511),outline=(66,69,62),width=4)
from math import sin,cos,pi
for i in range(51):
    a=(-217+i*5.05)*pi/180
    x,y=cos(a),sin(a)
    r=204 if i%5==0 else 217
    d.line((260+x*r,260+y*r,260+x*234,260+y*234),fill=(105,53,44) if i>=40 else (62,68,62),width=4 if i%5==0 else 2)
    if i%10==0:
        s=str(i*2)
        d.text((260+x*161,260+y*161),s,font=f(39),fill=(60,64,58),anchor='mm')
d.text((260,334),"°C",font=f(39),fill=(89,70,51),anchor='mm')
d.text((260,386),"FIELD  /  100",font=f(19),fill=(89,70,51),anchor='mm')
im.save(out/"thermometer.jpg",quality=94)
