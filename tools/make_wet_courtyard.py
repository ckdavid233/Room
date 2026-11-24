"""Registered wet-weather panoramas, preserving HDR radiance and the courtyard geometry.

Requires OpenCV, numpy and Pillow. The pavement reflection uses the reflected
equirectangular ray, a wetness map and two independently blurred radiance levels.
Only the window glass and airborne rain animate during play.
"""
from pathlib import Path
import os,sys
local=Path(os.environ.get("LOCALAPPDATA","."))/"AfterlightTools/python-art"
if local.exists():sys.path.insert(0,str(local))
import cv2
import numpy as np
root=Path(__file__).resolve().parents[1]/"native/surfaces"
w,h=3072,1536
source=cv2.resize(cv2.imread(str(root/"urban_courtyard_02.hdr"),cv2.IMREAD_UNCHANGED),(w,h),interpolation=cv2.INTER_AREA)[...,::-1]
y,x=np.mgrid[:h,:w].astype("float32")
u=x/w
v=y/h
rng=np.random.default_rng(76)
def smooth(a,b,val):
    t=np.clip((val-a)/(b-a),0,1)
    return t*t*(3-2*t)
def noise(cols,rows):
    a=rng.normal(0.,.45,(rows,cols+1)).astype("float32")
    a[:,-1]=a[:,0]
    return cv2.resize(a,(w,h),interpolation=cv2.INTER_CUBIC)
l=source@np.array([.2126,.7152,.0722],np.float32)
sky=smooth(.65,1.1,l)*(1-smooth(.46,.50,v))
# Blue-grey low cloud scatters the previous bright patches. Tree silhouettes,
# rooflines and lit windows remain in their surveyed positions.
cloud=np.clip(1.+.235*noise(12,5)+.085*noise(31,11)+.025*noise(85,32),.70,1.36)
sky_l=(.77+.28*np.log1p(np.minimum(l,3.)))*cloud
wet_base=(.44*source+.56*l[...,None])*np.array([.63,.76,.89],np.float32)
sky_rgb=sky_l[...,None]*np.array([.77,.91,1.02],np.float32)
day=wet_base*(1-sky[...,None])+sky_rgb*sky[...,None]
mist=(1-smooth(.02,.24,np.abs(v-.45)))*.065
day+=mist[...,None]*np.array([.56,.65,.72],np.float32)
# Narrow ripples stretch parallel to the horizon under a grazing view.
nx=noise(180,225); ny=noise(120,135)
mapx=np.mod(x+2.1*nx+1.75*np.sin(v*590.+5.3*ny),w).astype("float32")
mapy=np.clip((.985-v)*h+ny*4.3+1.45*np.sin(v*1140.+u*65.),0,h-1).astype("float32")
patch=noise(48,63)*.46+noise(17,21)*.61+noise(121,110)*.095
wet=smooth(.00,.42,patch+.18)*smooth(.54,.625,v)
# The far curb has a fine sheen while low spots on the nearer paving form pools.
wet=np.clip(wet+.080*smooth(.515,.575,v),0,.93)
fresnel=.14+.48*np.maximum(0,1-(v-.50)*2.)**3
def puddles(image,night):
    filtered=cv2.GaussianBlur(image,(0,0),2.4 if night else 2.9)
    soft=cv2.GaussianBlur(image,(0,0),8.4)
    mirror=.74*cv2.remap(filtered,mapx,mapy,cv2.INTER_LINEAR)+.26*cv2.remap(soft,mapx,mapy,cv2.INTER_LINEAR)
    amount=(wet*fresnel)[...,None]
    floor=image*(1-wet[...,None]*(.32 if night else .42))
    return floor*(1-amount)+mirror*amount
rain=puddles(day.astype(np.float32),False)
cv2.imwrite(str(root/"courtyard-rain.hdr"),rain[...,::-1].astype(np.float32))
night=cv2.resize(cv2.imread(str(root/"courtyard-night.jpg")),(w,h)).astype(np.float32)[...,::-1]/255.
night=np.where(night<=.04045,night/12.92,((night+.055)/1.055)**2.4)
night*=np.array([.70,.82,.94],np.float32)
night+=mist[...,None]*np.array([.030,.046,.067],np.float32)
night=puddles(night,True)
srgb=np.where(night<=.0031308,12.92*night,1.055*np.maximum(night,0)**(1/2.4)-.055)
cv2.imwrite(str(root/"courtyard-rain-night.jpg"),(np.clip(srgb[...,::-1],0,1)*255).astype("uint8"),[cv2.IMWRITE_JPEG_QUALITY,94])
