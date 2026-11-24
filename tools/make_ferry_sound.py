"""Original location-inspired foley and a second record for the ferry archive."""
from pathlib import Path
import numpy as np
from scipy.signal import butter, sosfilt, fftconvolve
import soundfile as sf
import subprocess

ROOT=Path(__file__).resolve().parents[1]/"native"/"audio"
S=32000
rng=np.random.default_rng(17481)

def filt(x,cut,btype):
    return sosfilt(butter(3,cut,btype=btype,fs=S,output='sos'),x)
def noise(n,low,high):
    z=filt(rng.normal(size=n),[low,high],'bandpass')
    return z/(np.std(z)+.001)
def window(t,a=.003,r=.10):
    return (1-np.exp(-t/a))*np.exp(-t/r)
def resonant(w,f,decay=.08):
    t=np.arange(int(S*w))/S
    return np.sin(t*2*np.pi*f)*window(t,.002,decay)
def add(buf,offset,sound,gain=1.):
    n=round(offset*S)
    end=min(len(buf),n+len(sound))
    if end>n:buf[n:end]+=gain*sound[:end-n]
def space(a,tail=.19):
    t=np.arange(round(S*tail))/S
    ir=noise(t.size,150,5200)*np.exp(-t/(tail*.18))
    ir*=.063/np.sqrt(np.sum(ir*ir))
    ir[0]=1
    return fftconvolve(a,ir,mode="full")
def save(name,wave,peak=.64,ogg=False):
    wave=np.asarray(wave,dtype=float)
    wave-=np.mean(wave,axis=0)
    wave*=peak/(np.max(np.abs(wave))+.00001)
    if ogg:
        subprocess.run(["ffmpeg","-v","error","-y","-f","f32le","-ar",str(S),"-ac",str(wave.shape[1] if wave.ndim==2 else 1),"-i","pipe:0","-c:a","libvorbis","-q:a","5",str(ROOT/(name+".ogg"))],input=np.ascontiguousarray(wave,dtype="<f4").tobytes(),check=True)
    else:
        sf.write(ROOT/(name+".wav"),wave,S,format="WAV",subtype="PCM_16")
def clicks(name,length,events,materials):
    t=np.arange(round(S*.20))/S
    a=np.zeros(round(length*S))
    for j,t0 in enumerate(events):
        f=materials[j%len(materials)]
        c=(.23*noise(len(t),750,7800)*np.exp(-t/.009)+resonant(.20,f,.025)+.28*resonant(.20,f*1.62,.017))
        add(a,t0,c,rng.uniform(.60,1))
    save(name,space(a))
clicks("dial",.13,[.012],[863])
clicks("peg",.30,[.031,.082],[912,450])
clicks("clock",.57,[.015,.16,.33,.48],[632,710])
clicks("tongs",.49,[.011,.128,.169],[1594,2031,930])
t=np.arange(int(.85*S))/S
swish=noise(len(t),450,7800)*np.sin(np.pi*np.minimum(1,t/.67))**2
for start in [.07,.16,.25,.401,.514]:add(swish,start,resonant(.13,rng.uniform(770,1650),.012),.7)
save("paper",space(swish*.32))
t=np.arange(int(.73*S))/S
slide=(.35*noise(len(t),86,970)+.09*noise(len(t),1550,4300))*(np.sin(np.pi*np.minimum(1,t/.64))**.85)
for offset,f in [(0.024,158),(.574,115),(.609,260)]:add(slide,offset,resonant(.115,f,.023),1.2)
save("drawer",space(slide))
t=np.arange(int(.7*S))/S
water=.09*noise(len(t),420,2700)*np.sin(np.pi*t/.7)**2
for offset in [.02,.09,.22,.29,.44]:
    u=np.arange(int(.09*S))/S
    drop=np.sin(2*np.pi*(420*u+2260*u*u))*window(u,.002,.020)
    add(water,offset,drop,.36)
save("water",space(water))
for kind,base in [('ceramic',732),('brass_hit',1253),('book_hit',153)]:
    t=np.arange(int(.49*S))/S
    hit=(np.sin(2*np.pi*base*t)*np.exp(-t/.048)+.29*np.sin(2*np.pi*base*2.64*t)*np.exp(-t/.066)
        +.15*noise(len(t),140,4700)*np.exp(-t/.012))
    save(kind,space(hit))
for i in range(3):
    t=np.arange(int(.38*S))/S
    step=(.35*noise(len(t),46,240)*np.exp(-((t-.054)/.035)**2)
          +.21*noise(len(t),470,1500)*np.exp(-((t-.143)/.064)**2))
    save("wool_"+str(i+1),space(step),.56)
# Two neighbouring, detuned bells with a low hull resonance make the ending cue.
t=np.arange(round(4.7*S))/S
chime=np.zeros(len(t))
for delay,f in [(0,690),(.71,865),(1.45,1034)]:
    u=np.arange(round(2.9*S))/S
    bell=(np.sin(2*np.pi*f*u)+.26*np.sin(2*np.pi*f*2.71*u)+.09*np.sin(2*np.pi*f*4.07*u))*window(u,.008,.64)
    add(chime,delay,bell,.42)
save("ferry",space(chime,.4),.68)
# Continuous loop: independently filtered glass impacts under a sloping roof.
length=21
n=length*S
rain=[]
for phase in [0,1.9]:
    u=np.arange(n)/S
    bed=.19*noise(n,220,5200)*(.80+.11*np.cos(2*np.pi*u/length+phase))
    for _ in range(2100):
        j=rng.uniform(0,length-.035)
        r=np.arange(round(S*.032))/S
        drip=noise(len(r),900,7800)*window(r,.0006,.004)
        add(bed,j,drip,rng.uniform(.053,.18))
    rain.append(bed)
save("rain",np.stack(rain,axis=1),.54,True)
# Side B: an original sixteen-bar score for felt piano and rubbed metal,
# under a ferry engine and a small swell recorded as a noise process.
bpm=73.
beat=60/bpm
length=32*beat*2
n=round(S*length)
music=np.zeros((n,2))
u=np.arange(n)/S
for ch in range(2):
    music[:,ch]=.014*noise(n,63,495)*(.78+.18*np.cos(2*np.pi*u/length*5+ch*.3))
def note(midi,dur,soft=False):
    t=np.arange(round(S*dur))/S
    f=440*2**((midi-69)/12)
    attack=.013 if soft else .006
    partial=[(1,1,1.),(2.001,.32,.57),(3.005,.12,.39),(4.012,.04,.28)]
    snd=np.zeros(len(t))
    for mult,volume,tail in partial:
        snd+=volume*np.sin(2*np.pi*f*mult*t)*window(t,attack,(1.17 if soft else .83)*tail)
    return snd
chords=[(45,52,59,64),(41,48,55,60),(48,55,59,62),(43,50,57,62),
        (45,52,60,64),(41,48,55,62),(38,45,53,60),(43,50,55,59)]
melody=[(0,69),(2.5,71),(3.5,72),(6,67),(9,65),(10.5,67),(13,64),
        (16,69),(18,72),(19.5,74),(22,71),(24.5,69),(27,65),(29.5,67)]
for half in range(2):
    for i,chord in enumerate(chords):
        for j,m in enumerate(chord):
            start=half*32+i*4+j*.14
            snd=note(m,2.24,True)
            for ch in range(2):add(music[:,ch],start*beat+ch*.005,snd,.075*(.90+ch*.06))
    for b,m in melody:
        snd=note(m+(0 if half==0 else -12 if b<6 else 0),1.93)
        for ch in range(2):add(music[:,ch],(half*32+b)*beat+ch*.006,snd,.12*(1-.10*ch))
# Loop ends at the same soft ambient level as the first sample.
fade=min(round(1.2*S),n//10)
music[:fade]*=np.linspace(0,1,fade)[:,None]
music[-fade:]*=np.linspace(1,0,fade)[:,None]
save("ferry_side_b",music,.68,True)
