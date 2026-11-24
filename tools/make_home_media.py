"""Print workshop graphics and synthesise the four diegetic kitchen sounds."""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import signal
import soundfile as sf
ROOT=Path(__file__).resolve().parents[1]
out=ROOT/'native/home'
out.mkdir(exist_ok=True)
rng=np.random.default_rng(708)
def font(n,bold=False):
    return ImageFont.truetype("C:/Windows/Fonts/"+("georgiab.ttf" if bold else "georgia.ttf"),n)
def poster():
    w,h=768,1030
    y,x=np.mgrid[0:h,0:w];xn=x/w;yn=y/h
    field=1.2*np.sin(xn*5.5+.8*np.cos(4*yn))+.75*np.cos(yn*8+xn*3)+.34*np.sin(xn*16-yn*7)+.15*np.cos(xn*23+yn*10)
    palette=np.array([[55,79,73],[95,124,108],[156,165,133],[190,179,145],[221,205,166],[230,215,181]])
    idx=np.clip(np.floor((field+2)*1.12),0,5).astype(int)
    rgb=palette[idx].astype(float)
    rgb[np.abs(np.sin(field*38))<.09]*=.86
    rgb[(yn<.057)|(yn>.775)]=[228,217,186]
    rgb+=rng.normal(0,2.4,(h,w,1))
    im=Image.fromarray(np.uint8(np.clip(rgb,0,255)));d=ImageDraw.Draw(im)
    d.text((42,22),"SURVEY OFFICE    /    COASTAL SERIES           PLATE  VII",font=font(20),fill='#324f47')
    d.text((40,811),"The Estuary",font=font(82),fill='#294c44')
    d.line((42,927,726,927),fill='#485f4e',width=3)
    d.text((42,950),"LITTORAL SURVEY      •      35° N       /       139° E",font=font(23),fill='#354c43')
    im.save(out/'estuary-print.jpg',quality=95)
    recipe=Image.new('RGB',(768,1024),'#dfd5b8');d=ImageDraw.Draw(recipe)
    d.text((66,60),"KITCHEN   /   NO. 07",font=font(38),fill='#69745e')
    d.line((65,146,700,146),fill='#81755b',width=3)
    d.multiline_text((61,180),"Morning\nEggs",font=font(89,True),fill='#344c42',spacing=1)
    d.ellipse((186,518,572,800),fill='#ede9d5',outline='#ab9d75',width=7)
    d.ellipse((304,592,447,725),fill='#d19438',outline='#aa7f3b',width=5)
    d.text((65,881),"LOW HEAT   /   TURN ONCE",font=font(32),fill='#52654e')
    recipe.save(out/'morning-eggs.jpg',quality=94)
def acoustics():
    fs=24000
    for name,seconds in [('simmer',4.0),('shower',4.0),('faucet',3.0),('flush',2.4),('egg-crack',.28)]:
        n=int(fs*seconds);t=np.arange(n)/fs
        noise=rng.normal(size=n)
        def band(lo,hi):return signal.sosfilt(signal.butter(3,[lo,hi],btype='bandpass',fs=fs,output='sos'),noise)
        if name=='simmer':
            a=band(1800,9900)*.10
            for _ in range(124):
                start=rng.integers(0,n-1300);q=np.arange(1200)/fs
                a[start:start+1200]+=rng.uniform(.13,.65)*np.exp(-q*rng.uniform(90,260))*np.sin(2*np.pi*rng.uniform(950,5500)*q)
        elif name=='shower':a=band(710,8900)*(.38+.035*np.sin(2*np.pi*t/seconds))
        elif name=='faucet':a=band(680,5800)*.34+band(160,430)*.16
        elif name=='flush':a=(band(110,1800)*.71+band(1400,6600)*.33)*np.sin(np.pi*t/seconds)**.87
        else:a=band(900,10200)*(np.exp(-110*t)+.47*np.exp(-115*np.abs(t-.055)))
        a[:200]*=np.linspace(0,1,200);a[-200:]*=np.linspace(1,0,200)
        sf.write(out/(name+'.ogg'),a*.67,fs,format='OGG',subtype='VORBIS')
if __name__=='__main__':poster();acoustics()
