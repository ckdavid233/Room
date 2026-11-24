"""Create a linear-radiance studio panorama with two softboxes and a fill card."""
from pathlib import Path
import numpy as np,subprocess
root=Path(__file__).resolve().parents[1]
w,h=1024,512
v,u=np.mgrid[0:h,0:w]
az=(u+.5)/w*2*np.pi-np.pi
el=np.pi/2-(v+.5)/h*np.pi
direction=np.stack((np.cos(el)*np.sin(az),np.sin(el),np.cos(el)*np.cos(az)),axis=-1)
rgb=np.zeros((h,w,3)) + np.stack((.08+.09*np.maximum(-direction[:,:,1],0),.088+.10*np.maximum(-direction[:,:,1],0),.09+.105*np.maximum(-direction[:,:,1],0)),axis=-1)
def box(azimuth,elevation,half_w,half_h,radiance):
    a=np.deg2rad(azimuth);e=np.deg2rad(elevation)
    n=np.array((np.cos(e)*np.sin(a),np.sin(e),np.cos(e)*np.cos(a)))
    right=np.array((np.cos(a),0,-np.sin(a)))
    up=np.cross(n,right)
    depth=direction@n
    x=(direction@right)/np.maximum(depth,.01)
    y=(direction@up)/np.maximum(depth,.01)
    edge=np.minimum((half_w-abs(x))*40,(half_h-abs(y))*40)
    weight=np.clip(edge,0,1)*(depth>0)
    rgb[:]+=weight[:,:,None]*np.array(radiance)[None,None,:]
box(-53,27,.31,.60,[4.1,3.82,3.35])
box(109,43,.11,.55,[4.8,5.45,6.22])
box(5,71,.50,.13,[1.72,1.72,1.60])
box(177,6,.59,.19,[.71,.63,.49])
plane=np.stack((rgb[:,:,1],rgb[:,:,2],rgb[:,:,0])).astype('<f4')
subprocess.run(['ffmpeg','-v','error','-y','-f','rawvideo','-pixel_format','gbrpf32le','-video_size',f'{w}x{h}','-i','pipe:','-frames:v','1',str(root/'native/optics/softboxes.hdr')],input=plane.tobytes(),check=True)
