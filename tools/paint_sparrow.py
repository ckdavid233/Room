"""Paint the room's tree sparrow plumage and synthesize four original courtyard calls."""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy.io.wavfile import write
root=Path(__file__).resolve().parents[1]
out=root/'artwork/courtyard';audio=root/'native/atmosphere';out.mkdir(exist_ok=True,parents=True)
rng=np.random.default_rng(4711)
n=1024
u,v=np.meshgrid(np.arange(n)/n,(.5-(np.arange(n)+.5)/n)*np.pi)
phi=u*2*np.pi
x=np.cos(v)*np.cos(phi); y=np.cos(v)*np.sin(phi); z=np.sin(v)
def mix(img,color,f):
    return img*(1-f[...,None])+np.array(color)*f[...,None]
def ramp(a,lo,hi):
    f=np.clip((a-lo)/(hi-lo),0,1);return f*f*(3-2*f)
# Irregular pigment boundaries follow the feather grain around the face.
noise=rng.normal(0,1,(n,n)).astype('f')
cards=Image.new('L',(n,n),128);pen=ImageDraw.Draw(cards)
for i in range(24000):
    px,py=rng.integers(0,n,2);length=int(rng.integers(4,21))
    pen.line([(int(px),int(py)),(int(px)+round(2*np.sin(px/n*2*np.pi)),int(py)+length)],fill=int(rng.integers(15,239)),width=int(rng.choice([1,1,2])))
silk=(np.asarray(cards.filter(ImageFilter.GaussianBlur(.47)),dtype=float)-128)/128
fray=.021*silk+.012*np.sin(54*phi+9*z)
base=np.zeros((n,n,3))+np.array([203,190,160])
head=mix(base,[126,72,46],ramp(z+.15*(-x)+fray,.17,.34))
head=mix(head,[83,51,38],ramp(z,.69,1.)*.39)
cheek=(1-ramp(((x+.08)/.35)**2+((z+.17)/.37)**2+fray,.69,1.11))*ramp(abs(y),.63,.83)
head=mix(head,[54,47,42],cheek)
bib=ramp(x,.40,.80)*(1-ramp(z+.03*np.cos(phi*11)+fray,-.41,-.24))
head=mix(head,[57,51,45],bib)
mask=ramp(x,.5,.83)*(1-ramp(abs(z-.05)+fray,.112,.24))
head=mix(head,[66,51,40],mask)
body=mix(base,[153,132,105],ramp(z+.15*(-x),-.50,.62))
body=mix(body,[116,78,45],ramp(z+.14*(-x),.24,.69))
streak=np.cos(21*phi+9*z+2*np.sin(5*phi))
body=mix(body,[61,45,34],ramp(streak,.44,.94)*ramp(z,.30,.83)*.80)
# Overlapping, individually scalloped contour feathers on the flanks and belly.
vellum=Image.new('L',(n,n),128);draw=ImageDraw.Draw(vellum)
for y0 in range(258,1000,11):
    for x0 in range(-15,n+15,13):
        px=x0+((y0//11)%2)*6+int(rng.integers(-4,5));py=y0+int(rng.integers(-4,5))
        lean=round(3*np.cos(px/n*np.pi*2))
        lum=int(rng.integers(51,111));length=int(rng.integers(4,10))
        draw.line([(px-4,py),(px+lean,py+length),(px+lean+3,py+length-3)],fill=lum,width=1)
        draw.line([(px+1,py+2),(px+lean+1,py+length-2)],fill=int(rng.integers(145,195)),width=1)
texture=(np.asarray(vellum.filter(ImageFilter.GaussianBlur(.62)),dtype=float)-128)
body+=texture[...,None]*.70
for label,img in [('chestnut',head),('mantle',body)]:
    im=np.clip(img+(silk*17+noise*2.1)[...,None],0,255).astype('uint8')
    Image.fromarray(im).save(out/('sparrow-'+label+'.jpg'),quality=93)
# A single barb pattern is mapped along each individual curved flight feather.
fx,fy=np.meshgrid(np.linspace(-1,1,384),np.linspace(1,0,768))
shaft=np.exp(-abs(fx)*36)
edge=ramp(abs(fx),.71,.99)
barb=(.5+.5*np.sin((fy-.20*abs(fx)-.1*fx*fx)*570+np.sin(fy*70)*.7))
pen=np.zeros((*fx.shape,3))+[78,60,48]
pen=mix(pen,[168,132,84],edge*.82)
pen=mix(pen,[171,143,103],shaft*.77)
pen=mix(pen,[151,124,93],barb*.145)
Image.fromarray(np.clip(pen,0,255).astype('uint8')).save(out/'sparrow-remex.jpg',quality=93)
sr=24000
for i in range(4):
    song=np.zeros(int(sr*.78));at=.027
    for j in range(1+(i in (1,3))):
        dur=.105+.034*(i%3)+.015*j;t=np.arange(int(sr*dur))/sr;p=t/dur
        freq=(2850+180*i)+(800+210*j)*np.sin(p*np.pi*.93)-880*p+130*np.sin(8*p)
        ph=np.cumsum(freq*2*np.pi/sr)
        env=np.sin(np.pi*p)**1.12*(.9+.1*np.sin(t*2*np.pi*53))
        call=(np.sin(ph)+.19*np.sin(2*ph+.7)+.053*np.sin(3*ph))*env*.54
        start=int(at*sr);song[start:start+len(call)]+=call
        at+=dur+.064+.021*i
    write(audio/('sparrow-call-%d.wav'%i),sr,(song*30200).astype('int16'))
