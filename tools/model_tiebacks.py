"""Two plied cotton ropes, stopper knots and a cut tassel at the gathered waist."""
import bpy,math,sys,random
from math import pi,sin,cos
from mathutils import Vector
from pathlib import Path
root=Path(__file__).resolve().parents[1];sys.path.insert(0,str(root/'tools'))
from blender_parts import material,mesh,group
bpy.ops.wm.read_factory_settings(use_empty=True);bpy.context.preferences.filepaths.save_version=0
mats=[material('Flax warp '+str(i),rgb,.94) for i,rgb in enumerate([(.32,.231,.128),(.43,.330,.199),(.54,.433,.278)])]
rng=random.Random(36)
def rope(name,pieces,r,mat,sides=6):
    v=[];f=[]
    centers=[Vector(a) for a in pieces]
    for i,pos in enumerate(centers):
        n=(centers[min(i+1,len(centers)-1)]-centers[max(0,i-1)]).normalized()
        a=n.cross(Vector((0,0,1)))
        if a.length<.05:a=n.cross(Vector((1,0,0)))
        a.normalize();b=n.cross(a).normalized()
        for k in range(sides):
            v.append(pos+r*(a*cos(k*2*pi/sides)+b*sin(k*2*pi/sides)))
            if i:
                j=i*sides+k;q=i*sides+(k+1)%sides
                f.append((j-sides,q-sides,q,j))
    o=mesh(name,v,f,mat)
    for p in o.data.polygons:p.use_smooth=True
    return o
parts=[]
for lap in range(2):
    for ply in range(3):
        points=[]
        for j in range(353):
            t=j*2*pi/352
            th=47*t+ply*2*pi/3
            radial=.0022*cos(th)
            points.append(((.067+radial)*cos(t),(.199+radial)*sin(t),.005*lap-.013*sin(t)+.007*cos(2*t-.2)+.0022*sin(th)))
        parts.append(rope('Twisted linen waist band',points,.00175,mats[ply]))
for tail in range(2):
    end=.156+.046*tail
    for ply in range(3):
        points=[]
        for j in range(71):
            t=j/70;th=t*2*pi*11+ply*2*pi/3
            points.append((.065+.018*sin(t*pi)-.018*t+.002*cos(th),-.008+.029*tail+.041*t+.002*sin(th),.008-end*t))
        parts.append(rope('Twin hanging cords',points,.0020,mats[ply]))
    x=.047;y=.033+.029*tail;z=.008-end
    for row in range(5):
        radius=.007+.002*sin(row*pi/4)
        points=[(x+radius*cos(k*2*pi/32),y+radius*sin(k*2*pi/32),z-.0025*row) for k in range(33)]
        parts.append(rope('Whipped neck',points,.00165,mats[row%3],5))
    for strand in range(56):
        a=strand*2.39996;r=.007*math.sqrt(strand/56)
        tip=r*(1.5+rng.random()*.55);length=.043+rng.uniform(-.006,.007)
        points=[]
        for j in range(6):
            t=j/5;radius=r*(1-t)+tip*t
            points.append((x+radius*cos(a)+.0025*sin(5*t+a)*t,y+radius*sin(a)+.004*t*t,z-.010-length*t))
        parts.append(rope('Cut fringe',points,.00073,mats[strand%3],5))
group('WovenTieback',parts)
bpy.ops.wm.save_as_mainfile(filepath=str(root/'artwork/courtyard/CurtainTies.blend'))
bpy.ops.export_scene.gltf(filepath=str(root/'native/atmosphere/linen-ties.glb'),export_format='GLB',export_yup=True)
