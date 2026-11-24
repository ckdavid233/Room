"""Synthesize close-miked, original tea-room foley as dry mono spatial sources."""
import subprocess
from pathlib import Path
import numpy as np
from scipy.signal import butter,sosfilt
from scipy.io.wavfile import write
out=Path(__file__).resolve().parents[1]/"native/audio"
sr=32000
rng=np.random.default_rng(692)
def band(n,a,b):
    x=sosfilt(butter(3,[a,b],btype="bandpass",fs=sr,output="sos"),rng.normal(size=n))
    return x/max(.001,x.std())
def bubble(f,d):
    t=np.arange(int(sr*d))/sr
    return np.sin(2*np.pi*f*(t+.53*t*t/d))*np.exp(-t/(d*.14))*(1-np.exp(-t/.0007))
def on(a,pos,b,gain):
    start=int(pos*sr);length=min(len(a)-start,len(b))
    if length>0:a[start:start+length]+=b[:length]*gain
def store(name,x,loop=False):
    if loop:
        n=int(sr*.25)
        gain=np.linspace(0.,1.,n)
        x[:n]=x[:n]*gain+x[-n:]*(1-gain)
        x=x[:-n]
    x-=x.mean()
    x*=.70/max(abs(x).max(),.001)
    if loop:
        subprocess.run(["ffmpeg","-v","error","-y","-f","f32le","-ar",str(sr),"-ac","1","-i","pipe:","-c:a","libvorbis","-q:a","5",str(out/(name+".ogg"))],input=x.astype("<f4").tobytes(),check=True)
    else:write(out/(name+".wav"),sr,(x*32767).astype("<i2"))
sec=7.25;t=np.arange(int(sec*sr))/sr
heat=band(t.size,135,1300)*.047+band(t.size,1800,7800)*(.022+.008*np.sin(1.8*t))
for _ in range(470):
    on(heat,rng.uniform(0,sec),bubble(rng.uniform(410,2000),rng.uniform(.012,.061)),rng.uniform(.03,.15))
heat+=.014*np.sin(2*np.pi*101*t)+.008*np.sin(2*np.pi*203*t)
store("simmer",heat,True)
pour=band(t.size,560,5300)*(.15+.027*np.sin(8*t)+.023*np.sin(11.3*t))
for _ in range(660):
    on(pour,rng.uniform(0,sec),bubble(rng.uniform(620,2600),rng.uniform(.012,.068)),rng.uniform(.11,.5))
store("tea_pour",pour,True)
t=np.arange(int(.72*sr))/sr
leaves=band(t.size,1600,8100)*.013
for _ in range(58):
    w=rng.uniform(.003,.025)
    n=int(sr*w);st=rng.uniform(.07,.43)
    on(leaves,st,band(n,950,9600)*np.exp(-np.arange(n)/(n*.25)),rng.uniform(.08,.23))
on(leaves,.025,bubble(1160,.10),.12)
store("tea_leaves",leaves*np.sin(np.pi*t/.72)**.45)
t=np.arange(int(.84*sr))/sr
drink=.12*band(t.size,320,1850)*np.exp(-((t-.24)/.16)**2)+.04*band(t.size,1600,6600)*np.exp(-((t-.45)/.13)**2)
on(drink,.56,bubble(425,.12),.09)
store("tea_sip",drink*np.sin(np.pi*t/.84)**.4)
