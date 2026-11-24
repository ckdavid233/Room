"""Original stamps and stationer's paper for the door postbox and correspondence."""
from pathlib import Path
import math
import numpy as np
from scipy.ndimage import gaussian_filter
from PIL import Image,ImageDraw,ImageFont,ImageOps
root=Path(__file__).resolve().parents[1]
out=root/'native/post';out.mkdir(exist_ok=True,parents=True)
art=root/'artwork/post';art.mkdir(exist_ok=True,parents=True)
rng=np.random.default_rng(20701)
def font(size,name='georgia.ttf'):
    return ImageFont.truetype('C:/Windows/Fonts/'+name,size)
def paper(w,h,base):
    n=rng.normal(size=(h,w))
    cloud=gaussian_filter(n,22);cloud/=max(.0001,cloud.std())
    grain=n*2.4+cloud*1.65
    a=np.array(base)[None,None,:]+grain[:,:,None]
    im=Image.fromarray(np.uint8(np.clip(a,0,255)))
    d=ImageDraw.Draw(im,'RGBA')
    for _ in range(w*h//107):
        x=rng.integers(0,w);y=rng.integers(0,h);l=rng.integers(2,11)
        d.line((x,y,x+l,y+rng.integers(-2,3)),fill=(103,83,46,int(rng.integers(8,27))),width=1)
    return im
paper(840,1000,(234,226,201)).save(out/'writing-paper.jpg',quality=90)
colors=[('#315c61','#e5dcb7'),('#8c4b38','#f0dfc8'),('#5c6140','#e5dfba'),('#403f59','#e6dcca')]
for i,(name,subject,denom) in enumerate([('ESTUARY','gate','08'),('NIGHT SOUND','crossing','12'),('TEA POST','return','16'),('SUNDAY POST','crossing','24')]):
    w,h=346,426;ink,pulp=colors[i];im=paper(w,h,tuple(bytes.fromhex(pulp[1:])))
    d=ImageDraw.Draw(im);d.rectangle((12,12,w-13,h-13),outline=ink,width=2)
    d.rectangle((19,19,w-20,h-20),outline=ink,width=1)
    src=Image.open(root/'native/archive'/(subject+'.jpg')).convert('L')
    frame=ImageOps.fit(src,(282,234),method=Image.Resampling.LANCZOS)
    lum=np.array(ImageOps.autocontrast(frame),float)/255.
    y,x=np.mgrid[:234,:282]
    hatch=.70*(.5+.5*np.sin(y*1.61+x*.59))+.30*(.5+.5*np.sin(y*.67-x*.98))
    shade=np.clip((1.-lum)*1.30-hatch*.45,0,1)
    a=np.array(tuple(bytes.fromhex(pulp[1:])))+(np.array(tuple(bytes.fromhex(ink[1:])))-np.array(tuple(bytes.fromhex(pulp[1:]))))*shade[:,:,None]
    im.paste(Image.fromarray(np.uint8(a)),(32,81))
    d=ImageDraw.Draw(im);d.rectangle((30,79,315,316),outline=ink,width=2)
    d.text((32,34),'HARBOUR  POST',font=font(24,'georgiab.ttf'),fill=ink)
    d.text((32,337),name,font=font(22,'georgiab.ttf'),fill=ink)
    d.text((32,375),'ISLAND LETTER SERVICE',font=font(12,'bahnschrift.ttf'),fill=ink)
    d.text((307,377),denom,font=font(51,'georgiab.ttf'),fill=ink,anchor='rs')
    im.save(out/('stamp-'+str(i)+'.jpg'),quality=95)
envelope=paper(1024,645,(218,207,172))
d=ImageDraw.Draw(envelope)
for x in range(-20,1024,53):
    for y in [14,609]:
        d.polygon([(x,y),(x+18,y),(x+32,y+18),(x+14,y+18)],fill=('#8b493c' if (x+20)//53%2 else '#355a60'))
stamp=Image.open(out/'stamp-0.jpg').resize((121,148),Image.Resampling.LANCZOS)
envelope.paste(stamp,(841,52))
d.ellipse((759,97,878,216),outline='#68624a',width=3)
d.text((780,143),'PIER 07',fill='#625d4b',font=font(18,'bahnschrift.ttf'))
for j in range(5):
    d.line([(871+k,130+j*11+3*math.sin(k*.098+j*.43)) for k in range(113)],fill='#69624f',width=2)
d.text((72,98),'P A R   A V I O N',fill='#416768',font=font(22,'georgiab.ttf'))
d.text((98,278),'To the next tenant',fill='#354d48',font=font(60,'georgiai.ttf'))
d.text((104,392),'Room No. 07, The Estuary House',fill='#4f5948',font=font(34,'georgia.ttf'))
d.line((103,447,747,447),fill='#91846a',width=1)
d.text((103,473),'PORT LETTER SERVICE     /     PERSONAL MAIL',fill='#615e4c',font=font(17,'bahnschrift.ttf'))
envelope.save(art/'envelope.jpg',quality=93)
plate=paper(1016,196,(134,117,77));d=ImageDraw.Draw(plate)
d.rounded_rectangle((4,4,1011,191),16,outline='#574a2f',width=3)
d.text((508,90),'L E T T R E S',font=font(74,'georgiab.ttf'),fill='#e4cea0',stroke_width=2,stroke_fill='#5d4d34',anchor='mm')
d.text((508,157),'ESTUARY HOUSE     •     No. 07',font=font(21,'bahnschrift.ttf'),fill='#463f2c',anchor='mm')
plate.save(art/'lettres.jpg',quality=92)
