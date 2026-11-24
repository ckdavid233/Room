"""Original birch leaf and branch textures, and small mechanical room sounds."""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy.ndimage import gaussian_filter
from scipy.signal import butter, sosfilt
from scipy.io.wavfile import write

root=Path(__file__).resolve().parents[1]
dest=root/'artwork/courtyard'
dest.mkdir(exist_ok=True,parents=True)
rng=np.random.default_rng(4173)
s=640
def noise(shape,sigma):
    a=gaussian_filter(rng.normal(size=shape),sigma,mode='wrap')
    return a/max(.001,a.std())
v,u=np.mgrid[0:s,0:s]/s
tip=1-v
mid=.5+.026*np.sin(tip*3.6)
var=noise((s,s),12)*.044+noise((s,s),2.8)*.018+noise((s,s),.4)*.019
yellow=np.clip((.25+.37*tip+.22*noise((s,s),43)),0,1)
a=np.zeros((s,s,3))
a[:]=[62,78,39]
a+=yellow[:,:,None]*[63,42,14]+var[:,:,None]*[97,102,65]
veins=Image.new('L',(s,s))
pen=ImageDraw.Draw(veins)
def branch(x0,y0,x1,y1,width,value,bow=0):
    points=[]
    for t in np.linspace(0,1,34):
        points.append(((x0+(x1-x0)*t)*s,(y0+(y1-y0)*t+bow*np.sin(t*np.pi))*s))
    pen.line(points,fill=value,width=width)
for side in [-1,1]:
    for j in range(10):
        y=.19+.079*j+rng.uniform(-.012,.012)
        x=.5+.026*np.sin((1-y)*3.6)
        span=(np.sin(y*np.pi)**.85)*.43
        dx=side*span
        endy=max(.007,y-.12-.06*np.sin(np.pi*y))
        branch(x,y,x+dx,endy,2,150,-.024)
        for t in [.28,.48,.66,.80,.92]:
            xx=x+t*dx
            yy=y+t*(endy-y)-.024*np.sin(np.pi*t)
            branch(xx,yy,xx+dx*.12,yy-.052,1,75,-.012)
pen.line([(int((.5+.026*np.sin((1-y)*3.6))*s),int(y*s)) for y in np.linspace(0,1,90)],fill=237,width=4)
vein=np.asarray(veins.filter(ImageFilter.GaussianBlur(.7)))/255.
a+=vein[:,:,None]*[44,31,13]
for j in range(136):
    x,y=rng.integers(0,s,size=2);r=rng.integers(1,5)
    a[max(0,y-r):y+r,max(0,x-r):x+r]*=rng.uniform(.79,.96)
Image.fromarray(np.uint8(np.clip(a,0,255))).save(dest/'birch-leaf.jpg',quality=94)
gy,gx=np.gradient(vein*1.1+var*.35)
normal=np.dstack((-gx*2.7,gy*2.7,np.ones_like(gx)))
normal/=np.linalg.norm(normal,axis=2)[:,:,None]
Image.fromarray(np.uint8((normal*.5+.5)*255)).save(dest/'birch-normal.png')
bark=noise((s,s),(42,1.8))*.09+noise((s,s),(9,.8))*.11+noise((s,s),2)*.045
b=np.zeros((s,s,3))+np.array([99,92,71])+bark[:,:,None]*[104,100,88]
for j in range(460):
    x,y=rng.integers(0,s,size=2);w=rng.integers(2,23);h=rng.integers(1,4)
    b[y:y+h,x:x+w]*=rng.choice([.59,.74,1.17])
Image.fromarray(np.uint8(np.clip(b,0,255))).save(dest/'birch-bark.jpg',quality=92)

sr=32000
def band(n,lo,hi):
    samples=sosfilt(butter(3,[lo,hi],btype='bandpass',fs=sr,output='sos'),rng.normal(size=n))
    return samples/max(.0001,samples.std())
def out(name,signal):
    signal=signal/max(.01,np.abs(signal).max())*.65
    write(root/'native/audio'/(name+'.wav'),sr,np.asarray(signal*32767,dtype='<i2'))
def tone(t,hz,decay):
    return np.sin(2*np.pi*hz*t)*np.exp(-t/decay)*(1-np.exp(-t/.00045))
t=np.arange(int(sr*.92))/sr
cloth=band(t.size,230,2050)*np.sin(np.pi*t/.92)**1.9*.14+band(t.size,1700,6800)*np.exp(-((t-.43)/.24)**2)*.095
for when in [.088,.162,.232,.273,.385,.442,.491,.617,.691,.73]:
    ix=int(when*sr); z=t[:t.size-ix]
    cloth[ix:]+=.05*tone(z,rng.uniform(1620,2640),.012)+.12*tone(z,rng.uniform(640,1140),.007)
out('curtain',cloth)
t=np.arange(int(sr*.33))/sr
needle=.29*band(t.size,105,8200)*np.exp(-t/.0036)+.16*tone(t,528,.026)+.09*tone(t,1105,.013)
out('stylus',needle)
t=np.arange(int(sr*.86))/sr
envelope=np.sin(np.pi*t/.86)**1.6
out('breath',(band(t.size,220,2100)*.47+band(t.size,1800,4900)*.14)*envelope*(.89+.11*np.sin(t*13.)))
