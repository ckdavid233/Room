"""Original shortwave harbour horn and a loopable twin-cylinder ferry engine."""
from pathlib import Path
import numpy as np,subprocess
from scipy.signal import butter,sosfilt
from scipy.io.wavfile import write
sr=24000
out=Path(__file__).resolve().parents[1]/"native/audio"
rng=np.random.default_rng(703)
def save(id,x,ogg=False):
    x=.70*x/(max(np.max(abs(x)),.001))
    if ogg:
        subprocess.run(["ffmpeg","-v","error","-y","-f","f32le","-ar",str(sr),"-ac","1","-i","pipe:","-c:a","libvorbis","-q:a","4",str(out/(id+".ogg"))],input=x.astype("<f4").tobytes(),check=True)
    else:write(out/(id+".wav"),sr,(x*32767).astype("<i2"))
t=np.arange(sr*6)/sr
rpm=17.5;phase=t*rpm+.014*np.sin(t*2*np.pi/3)
cycle=np.mod(phase,1)
puff=(np.exp(-cycle*12)+.67*np.exp(-np.mod(phase+.45,1)*15))-.14
noise=sosfilt(butter(3,[110,1390],btype='bandpass',output='sos',fs=sr),rng.normal(size=t.size))
motor=.61*puff*np.sin(2*np.pi*(phase*3+.025*np.sin(phase*2*np.pi)))+.47*puff*noise+.082*np.sin(phase*2*np.pi)
motor+=.029*np.sin(phase*4*2*np.pi)
save("harbour_diesel",motor,True)
t=np.arange(int(sr*1.4))/sr
en=(1-np.exp(-t/.056))*np.exp(-np.maximum(0,t-.71)/.21)
horn=np.zeros_like(t)
for f,g in [(166.8,1),(221.7,.48),(333.6,.27),(497.3,.10),(665.2,.09),(830.,.043)]:
    horn+=g*np.sin(2*np.pi*(f*t-.28*(1-np.exp(-t/.08))+.01*np.sin(t*9.)))*en
save("harbour_horn",horn)
