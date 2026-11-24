"""Letterpress scales and neutral photographic paper for the desk photometer."""
from pathlib import Path
from PIL import Image,ImageDraw,ImageFont
import numpy as np,math
out=Path(__file__).resolve().parents[1]/'artwork/lighting';out.mkdir(exist_ok=True,parents=True)
def font(size,bold=False):
    return ImageFont.truetype('C:/Windows/Fonts/'+('georgiab.ttf' if bold else 'georgia.ttf'),size)
def mono(size):return ImageFont.truetype('C:/Windows/Fonts/consola.ttf',size)
rng=np.random.default_rng(714)
def paper(w,h,col):
    base=np.empty((h,w,3),float);base[:]=col
    base+=rng.normal(0,1.15,(h,w,1))
    return Image.fromarray(np.uint8(base.clip(0,255)))
im=paper(1200,680,(219,211,183));d=ImageDraw.Draw(im)
ink=(42,51,47);rust=(151,58,40)
def pt(a,r):return (600+math.sin(math.radians(a))*r,670-math.cos(math.radians(a))*r)
for j in range(-24,25):
    a=j*1.84;major=j%6==0
    d.line([pt(a,567),pt(a,534 if major else (544 if j%3==0 else 552))],fill=rust if j>18 else ink,width=5 if major else 3)
    if major:d.text(pt(a,493),str(abs(j)//6) if j==0 else ('+' if j>0 else '−')+str(abs(j)//6),font=mono(42),fill=ink,anchor='mm')
for r,col in [(576,ink),(590,(137,130,106))]:
    d.line([pt(float(a),r) for a in np.linspace(-44.8,44.8,151)],fill=col,width=3)
d.text((600,370),'Nami',fill=ink,font=font(85,True),anchor='mm')
d.text((600,447),'REFLECTED  LIGHT',fill=ink,font=mono(26),anchor='mm')
d.text((600,500),'D I F F E R E N T I A L   E V',fill=rust,font=mono(24),anchor='mm')
im.save(out/'photometer-dial.jpg',quality=97,subsampling=0)
im=paper(1024,720,(118,118,118));d=ImageDraw.Draw(im)
d.line((39,68,984,68),fill=(151,151,148),width=2)
d.text((40,27),'STUDIO STANDARD   /   N° 07',font=mono(23),fill=(182,182,179))
d.text((40,645),'N18   /   NEUTRAL REFLECTANCE',font=mono(22),fill=(183,183,179))
for j,v in enumerate([38,60,85,118,150,185,220]):
    d.rectangle((698+j*41,637,735+j*41,663),fill=(v,v,v))
for x,y,sx,sy in [(363,219,1,1),(661,219,-1,1),(363,492,1,-1),(661,492,-1,-1)]:
    d.line((x+sx*18,y,x,y,x,y+sy*18),fill=(145,145,144),width=3)
im.save(out/'gray-card.jpg',quality=98,subsampling=0)
