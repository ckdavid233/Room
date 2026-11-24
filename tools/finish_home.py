"""Grade photographed surfaces to the measured finish of each interior material.

Diffuse grading works on scan luminance and retains the original wear. Mipmapped
roughness bands keep distant grain from sparkling in a moving reflection.
"""
from pathlib import Path
from PIL import Image, ImageFilter
import numpy as np
ROOT=Path(__file__).resolve().parents[1]/'native'
S=ROOT/'surfaces';H=ROOT/'home'
def tinted(src,target,base,contrast,soft=0):
    im=Image.open(src).convert('RGB')
    if soft:im=im.filter(ImageFilter.GaussianBlur(soft))
    a=np.asarray(im,dtype=float)/255
    lum=np.maximum(a@np.array([.2126,.7152,.0722]),.008)
    gain=np.clip((lum/np.median(lum))**contrast,.66,1.40)
    out=np.asarray(base)[None,None,:]*gain[:,:,None]
    Image.fromarray(np.uint8(out.clip(0,255))).save(H/(target+'-color.jpg'),quality=94,subsampling=0)
def rough(src,target,lo,hi):
    a=np.asarray(Image.open(src).convert('L'),dtype=float)
    p,q=np.percentile(a,[3,97]);a=np.clip((a-p)/max(1,q-p),0,1)
    Image.fromarray(np.uint8(lo+(hi-lo)*a)).save(H/(target+'-rough.jpg'),quality=94)
def slab():
    # Extract a single continuous stone face, then mirror-match the four edges.
    for channel in ['color','normal','rough']:
        im=Image.open(H/('marble-'+channel+'.jpg')).convert('RGB')
        w,h=im.size
        piece=im.crop((int(.038*w),int(.19*h),int(.462*w),int(.327*h))).resize((768,340),Image.Resampling.LANCZOS)
        a=np.asarray(piece,dtype=float)
        if channel=='color':
            v=a@np.array([.2126,.7152,.0722]);a=np.array([187,181,165])*(v/np.median(v))[:,:,None]**.84
        if channel=='rough':
            v=a[:,:,0];a=np.repeat((112+(v-np.median(v))*.28)[:,:,None],3,axis=2)
        # Flipping a tangent-space normal also flips its corresponding component.
        flipx=a[:,::-1].copy()
        if channel=='normal':flipx[:,:,0]=255-flipx[:,:,0]
        strip=np.concatenate((a,flipx),axis=1);flipy=strip[::-1].copy()
        if channel=='normal':flipy[:,:,1]=255-flipy[:,:,1]
        Image.fromarray(np.uint8(np.clip(np.concatenate((strip,flipy),axis=0),0,255))).save(H/('honed-'+channel+'.jpg'),quality=94)
if __name__=='__main__':
    tinted(S/'limewash.jpg','paint',(201,202,185),.25,1.1)
    rough(S/'plaster-rough.jpg','paint',216,249)
    tinted(H/'hide-color.jpg','saddle',(139,83,53),.54)
    rough(H/'hide-rough.jpg','saddle',150,195)
    tinted(S/'linen-color.jpg','unbleached',(199,191,167),.49)
    rough(S/'linen-rough.jpg','unbleached',200,238)
    tinted(H/'terrazzo-color.jpg','aggregate',(147,149,134),.73)
    rough(H/'terrazzo-rough.jpg','aggregate',145,202)
    slab()
