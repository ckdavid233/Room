"""Soft fabric snap, air and feather impact for the physical scatter cushion."""
from pathlib import Path
import numpy as np,soundfile as sf
from scipy.signal import butter,sosfilt
sr=44100;t=np.arange(int(sr*.48))/sr;rng=np.random.default_rng(311);n=rng.normal(size=t.size)
buff=sosfilt(butter(3,[55,720],fs=sr,btype='bandpass',output='sos'),n)*np.exp(-21*t)*(1-np.exp(-60*t))
wash=sosfilt(butter(3,[690,5700],fs=sr,btype='bandpass',output='sos'),n)*(.16*np.exp(-((t-.068)/.041)**2)+.046*np.exp(-((t-.20)/.080)**2))
sf.write(Path(__file__).resolve().parents[1]/'native/bedding/pillow-fluff.ogg',(buff+wash)*.84,sr)
