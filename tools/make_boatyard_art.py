"""Dimensioned builder's drawing, box lid and cutting mat for the S-07 launch."""
from pathlib import Path
from PIL import Image,ImageFont,ImageDraw,ImageFilter
import numpy as np,math
root=Path(__file__).resolve().parents[1];art=root/'artwork/boatyard';art.mkdir(parents=True,exist_ok=True)
rng=np.random.default_rng(709)
fontdir=Path('C:/Windows/Fonts')
def f(n,s):return ImageFont.truetype(str(fontdir/(n+'.ttf')),s)
def stock(w,h,colour):
    base=np.array(colour)[None,None,:]+rng.normal(0,1.7,(h,w,1))
    return Image.fromarray(base.clip(0,255).astype('uint8'))
def boat(d,x,y,s,ink,fill=None):
    outline=[(0,0),(14,20),(85,35),(420,34),(491,21),(513,-3),(482,-3),(465,-7),(40,-7)]
    def poly(ps):
        p=[(x+a*s,y+b*s) for a,b in ps];d.polygon(p,fill=fill);d.line(p+[p[0]],fill=ink,width=max(1,round(2.8*s)))
    def line(ps,width=2):
        d.line([(x+a*s,y+b*s) for a,b in ps],fill=ink,width=max(1,round(width*s)))
    poly(outline);line([(16,10),(102,18),(441,17),(505,3)],1.6)
    poly([(89,-7),(99,-49),(357,-49),(376,-6)])
    for j in range(8):
        sx=108+j*32;poly([(sx,-40),(sx+22,-40),(sx+22,-18),(sx,-18)])
    poly([(81,-47),(91,-55),(365,-55),(372,-48)])
    poly([(114,-56),(117,-83),(160,-83),(167,-56)])
    poly([(111,-84),(164,-84),(169,-81),(109,-81)])
    poly([(258,-55),(259,-90),(278,-90),(280,-55)])
    line([(64,-7),(65,-110),(69,-110),(71,-7)]);line([(66,-103),(136,-51)],1)
    line([(65,-105),(22,-7)],1);line([(70,-106),(97,-100),(70,-91)])
    for k in range(7):line([(381+k*15,-6),(381+k*15,-21)],1.6)
    line([(379,-22),(478,-22)],1.7)
    line([(441,30),(450,41),(473,40),(467,31)])
im=stock(1560,826,(33,62,66));d=ImageDraw.Draw(im)
l=(173,192,177);cream=(221,218,190);sand=(184,154,106)
for i in range(0,1560,24):
    d.line((i,0,i,826),fill=(57,79,80) if i%120==0 else (42,69,71))
for i in range(0,827,24):
    d.line((0,i,1560,i),fill=(57,79,80) if i%120==0 else (42,69,71))
d.rectangle((32,31,1528,793),outline=l,width=3)
d.text((60,50),'ESTUARY  /  SHIPWRIGHTS',font=f('consolab',32),fill=cream)
d.text((61,101),'S–07    PASSENGER LAUNCH',font=f('georgiab',64),fill=cream)
d.text((63,189),'GENERAL ARRANGEMENT     •     HULL NO. 1938–07',font=f('consola',25),fill=l)
boat(d,88,519,2.13,cream)
d.line((92,645,1180,645),fill=l,width=2)
for x in [92,1180]:d.line((x,629,x,658),fill=l,width=2)
d.text((600,651),'352  mm',font=f('consola',23),fill=cream)
d.text((64,718),'FRAME  06     /     LOA  14.08 m      /      SCALE  1 : 40',font=f('consola',26),fill=l)
d.rectangle((1255,362,1487,690),outline=l,width=2)
d.text((1279,395),'S 07',font=f('georgiab',56),fill=sand)
for j,n in enumerate(['DECK','CABIN','BRIDGE','CANOPY','FUNNEL','MAST']):d.text((1280,474+j*31),f'{j+1:02}   '+n,font=f('consola',20),fill=cream)
im.save(art/'rigging-plan.jpg',quality=96,subsampling=0)
im=stock(1450,460,(219,211,181));d=ImageDraw.Draw(im)
d.rectangle((18,15,1432,445),outline=(51,81,74),width=3)
d.text((45,28),'AOI',font=f('georgiab',105),fill=(32,74,67))
d.text((49,160),'MODEL WORKS',font=f('consolab',26),fill=(101,99,76))
d.text((49,316),'S-07 / 1:40',font=f('consolab',33),fill=(143,71,46))
boat(d,350,282,1.94,(49,73,68))
d.text((350,370),'HARBOR LAUNCH    /    THE GLASS HALL SERVICE',font=f('consola',26),fill=(68,80,69))
im.save(art/'kit-label.jpg',quality=96,subsampling=0)
