"""Press two original LP faces, a brushed top panel and a cueing scale."""
import math
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw,ImageFont
from scipy.ndimage import gaussian_filter
root=Path(__file__).resolve().parents[1]
out=root/'artwork/turntable'
out.mkdir(parents=True,exist_ok=True)
rng=np.random.default_rng(8333)
def font(size,name='bahnschrift.ttf'):
    return ImageFont.truetype('C:/Windows/Fonts/'+name,size)
size=1280
mid=size/2
yy,xx=np.mgrid[:size,:size]
rr=np.hypot(xx+.5-mid,yy+.5-mid)/mid
theta=np.arctan2(yy-mid,xx-mid)
grain=rng.normal(0,1.55,rr.shape)
spiral=np.sin(2*np.pi*(rr*242+.16*np.sin(theta*2+rr*10)+theta/(2*np.pi)))
bands=2.4*np.sin(34*rr)+4*np.cos(74*rr)**16
platter=19+grain+3.2*spiral+bands+3.6*np.sin(2*theta+.72)**12
for r in (.42,.55,.69,.805,.938):platter+=4*np.exp(-((rr-r)/.0020)**2)
for side,title,other,c1,c2 in [('A','WINDOW SEAT','Window reflections / 01', '#cb965e','#273d37'),('B','LAST CROSSING','Harbour after dusk / 02','#5d8586','#f0d5a4')]:
    im=Image.fromarray(np.uint8(np.clip(np.stack([platter*.97,platter,platter*1.08],axis=-1),3,255)))
    d=ImageDraw.Draw(im)
    def disc(radius,fill,outline=None,width=1):
        d.ellipse((mid-radius,mid-radius,mid+radius,mid+radius),fill=fill,outline=outline,width=width)
    disc(206,c1);disc(197,None,c2,2)
    d.chord((mid-186,mid-186,mid+186,mid+186),200,340,fill=c2)
    for j in range(8):
        d.arc((mid-168+j*3,mid-160+j*3,mid+168-j*3,mid+144-j*3),218,322,fill=c1,width=1 if j%2 else 2)
    def text(y,string,sz,f='bahnschrift.ttf',color=c2):
        d.text((mid,mid+y),string,font=font(sz,f),fill=color,anchor='mm')
    text(-82,'EASTERN  SOUNDINGS',20,'georgiab.ttf',c1)
    text(-41,'FIELD RECORDINGS   •   VOL. 07',12)
    d.line((mid-133,mid-24,mid+133,mid-24),fill=c2,width=1)
    text(54,title,32,'georgiab.ttf');text(87,other,15,'georgia.ttf')
    text(120,side+'    /    33 ⅓ RPM    /    STEREO',16)
    text(148,'ES  •  077     LONG PLAY',11)
    disc(12,'#252624');disc(5,'#101112')
    im.save(out/('press-'+side+'.jpg'),quality=94)
height=spiral*(rr>.325)*.10
gy,gx=np.gradient(height)
n=np.stack([-gx*1.7,gy*1.7,np.ones_like(rr)],axis=-1);n/=np.linalg.norm(n,axis=-1)[:,:,None]
Image.fromarray(np.uint8((n*.5+.5)*255)).save(out/'groove-normal.png')
flow=np.stack([.5-.5*np.sin(theta),.5+.5*np.cos(theta),np.clip((rr-.322)*63.,0,1)],axis=-1)
flow_path=root/'native/turntable'
flow_path.mkdir(parents=True,exist_ok=True)
Image.fromarray(np.uint8(flow*255)).resize((512,512),Image.Resampling.LANCZOS).save(flow_path/'radial-flow.png')
w,h=1536,1134
grain=rng.normal(0,1.1,(h,w));grain+=gaussian_filter(rng.normal(0,1,(h,w)),(.4,14))*15
metal=np.stack([154+grain,153+grain,139+grain],axis=-1)
im=Image.fromarray(np.uint8(np.clip(metal,0,255)));d=ImageDraw.Draw(im)
ink='#363934'; cream='#efe8ce'
def label(x,y,s,size,ft='bahnschrift.ttf',anchor='la'):
    d.text((x*w,y*h),s,font=font(size,ft),fill=ink,anchor=anchor)
label(.028,.04,'CHŌSEI',32,'georgiab.ttf')
label(.030,.083,'STUDIO   /   DIRECT DRIVE',12)
label(.70,.049,'SW—33',30,'georgiab.ttf');label(.70,.086,'STEREO TRANSCRIPTION',11)
label(.036,.90,'33⅓     45',15); label(.726,.883,'CUE   /   LIFT',16)
label(.775,.934,'QUARTZ   LOCK',13)
d.line((w*.027,h*.975,w*.972,h*.975),fill=ink,width=2)
im.save(out/'brushed-panel.jpg',quality=93)
