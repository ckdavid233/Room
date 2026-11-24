"""Revoice Afterlight's original footfalls for stone, damp boards and hollow decking."""
from pathlib import Path
import numpy as np
from scipy import signal
import soundfile as sf
ROOT=Path(__file__).resolve().parents[1]/'native'
for i in range(1,5):
    x,fs=sf.read(ROOT/'audio'/('step_%d.wav'%i))
    if x.ndim>1:x=x.mean(1)
    x=np.pad(x,(0,round(.085*fs)))
    t=np.arange(len(x))/fs
    def band(a,b):return signal.sosfilt(signal.butter(3,[a,b],fs=fs,btype='bandpass',output='sos'),x)
    def echo(src,ms):
        n=round(ms*fs/1000);return np.pad(src,(n,0))[:len(src)]
    click=band(1000,5800)
    stone=x*.72+click*.73+echo(click,17)*.14+echo(x,31)*.09
    board=x*.72+band(120,470)*.61+echo(band(240,1250),11)*.19
    for name,src in [('stone',stone),('deck',board)]:
        sf.write(ROOT/'home'/('step_'+name+'_%d.ogg'%i),src/max(.99,np.abs(src).max()*1.05),fs,format='OGG',subtype='VORBIS')
