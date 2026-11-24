"""Print a luminous bedside dial and synthesize its escapement and twin bells."""
from pathlib import Path
from PIL import Image,ImageDraw,ImageFont,ImageFilter
import math,numpy as np,soundfile as sf
from scipy.signal import butter,sosfilt
root=Path(__file__).resolve().parents[1];art=root/'artwork/clock';art.mkdir(exist_ok=True,parents=True)
out=root/'native/clock';out.mkdir(exist_ok=True,parents=True)
N=1200;c=N/2;rng=np.random.default_rng(672)
y,x=np.mgrid[:N,:N];dist=np.hypot(x-c,y-c)/c
noise=rng.normal(0,1.5,(N,N))+np.maximum(dist-.71,0)**2*122
a=np.array([224,216,184])[None,None,:]-noise[:,:,None]
im=Image.fromarray(a.clip(0,255).astype('uint8'));d=ImageDraw.Draw(im)
def font(f,s):return ImageFont.truetype('C:/Windows/Fonts/'+f+'.ttf',s)
def at(ang,r):return(c+math.sin(ang)*r,c-math.cos(ang)*r)
for i in range(60):
    a=math.tau*i/60;r=511 if i%5==0 else 530
    d.line((at(a,r),at(a,549)),fill=(54,57,45),width=7 if i%5==0 else 3)
for i in range(1,13):
    p=at(math.tau*i/12,433)
    d.text((p[0],p[1]-3),str(i),font=font('georgiab',100 if i<10 else 91),fill=(44,49,40),anchor='mm')
    p=at(math.tau*i/12,564);d.ellipse((p[0]-5,p[1]-5,p[0]+5,p[1]+5),fill=(128,132,89))
d.text((600,374),'NAGISA',font=font('timesbd',48),fill=(61,65,50),anchor='mm')
d.text((600,425),'T W I N   B E L L',font=font('consola',22),fill=(95,93,70),anchor='mm')
d.text((600,788),'17  JEWELS',font=font('times',30),fill=(99,99,77),anchor='mm')
d.text((600,832),'M O D E L   0 7',font=font('consola',16),fill=(118,111,84),anchor='mm')
im.save(art/'nagisa-dial.jpg',quality=96,subsampling=0)
sr=44100
for m in range(2):
    t=np.arange(int(sr*.100))/sr
    n=rng.normal(size=t.size)
    raw=sosfilt(butter(3,[1750,7300],fs=sr,btype='bandpass',output='sos'),n)*np.exp(-t*320)*.18
    for hz,amp in [(1890,.26),(3070,.21),(6120,.066)]:
        raw+=amp*np.sin(2*np.pi*hz*(1+.054*m)*t)*np.exp(-t*(155+60*m))
    sf.write(out/('tick.ogg' if m==0 else 'tock.ogg'),raw,sr)
t=np.arange(int(sr*1.2))/sr;sound=np.zeros_like(t)
for k in range(12):
    start=k*.0805;u=np.maximum(0,t-start);base=785 if k%2==0 else 983
    strike=sum(mag*np.sin(2*np.pi*base*ratio*u)*np.exp(-damp*u) for ratio,mag,damp in [(1,.50,20),(2.67,.30,12),(4.12,.19,13),(5.69,.11,22)])
    sound+=strike*(t>=start)*(1-np.exp(-u*1700))
sound*=np.minimum(1,np.maximum(0,(1.2-t)*8))
sf.write(out/'twin-bell.ogg',sound*.69/max(.8,np.abs(sound).max()),sr)
