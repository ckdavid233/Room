"""Lathed, slanted material standard used by the room's live shading workbench."""
import bpy,sys,math
from pathlib import Path
from mathutils import Vector,Matrix
root=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(root/'tools'))
from blender_parts import material,mesh,bevel,box,cylinder,group,rings
art=root/'artwork/optics'
out=root/'native/optics'
art.mkdir(parents=True,exist_ok=True);out.mkdir(parents=True,exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
shell=material('Sample finish',(.49,.55,.53),.23,.94)
brass=material('Machined brass',(.55,.31,.087),.26,.81)
gasket=material('Black nitrile gasket',(.016,.021,.020),.62)
base=material('Gunmetal stand',(.062,.073,.070),.37,.65)
ivory=material('Bone engraving',(.76,.73,.61),.62)
R=.319
tilt=Matrix.Rotation(math.radians(-26),3,'Y') @ Matrix.Rotation(math.radians(13),3,'X')
center=Vector((0,0,.474))
def layer(angle,r,spin=0):
    phi=math.radians(angle)
    return [center+tilt@Vector((r*math.cos(phi)*math.cos(j*math.tau/112+spin),r*math.cos(phi)*math.sin(j*math.tau/112+spin),r*math.sin(phi))) for j in range(112)]
def zone(name,a,b,mat,offset=0):
    count=max(round((b-a)/3),2)
    angles=[a+(b-a)*i/count for i in range(count+1)]
    o=rings(name,[layer(x,R+offset) for x in angles],mat)
    for p in o.data.polygons[1:-1]:p.use_smooth=True
    return o
top=zone('Specimen • upper shell',10.2,89.9,shell)
bottom=zone('Specimen • lower shell',-89.9,4.3,shell)
zone('Recessed equatorial gasket',4.3,10.2,gasket,-.008)
zone('Brass separator',6.6,7.6,brass,-.0064)
for a in [-28,-32,-36,-40,-44]:
    zone('Engraved latitude',a,a+.57,gasket,.0007)
normal=(tilt@Vector((.48,-.78,.39))).normalized()
for n,(u,v) in enumerate([(-.045,.020),(0,.044),(.046,.018),(0,-.017)]):
    t=normal.cross(Vector((0,0,1))).normalized();h=t.cross(normal).normalized()
    norm=(normal+t*u*4+h*v*4).normalized()
    p=center+norm*(R+.0006)
    mark=cylinder('Flush alignment stud',p,.007 if n!=1 else .009,.002,brass,be=.0006,verts=28)
    mark.rotation_euler=norm.to_track_quat('Z','Y').to_euler()
def profile(name,rows,mat):
    return rings(name,[[(r*math.cos(j*math.tau/96),r*math.sin(j*math.tau/96),z) for j in range(96)] for z,r in rows],mat)
profile('Foot with rolled edge',[(.005,.202),(.008,.219),(.012,.226),(.025,.226),(.034,.22),(.043,.191)],base)
profile('Inset gauge rim',[(.029,.222),(.031,.224),(.033,.223)],brass)
profile('Polished pedestal',[(.043,.14),(.048,.136),(.053,.111),(.058,.072),(.068,.061),(.107,.055),(.13,.067),(.145,.098),(.155,.105),(.163,.105)],brass)
for j in range(16):
    angle=j*math.tau/16
    p=(.208*math.cos(angle),.208*math.sin(angle),.036)
    line=box('Vernier graduation',p,(.013 if j%4==0 else .007,.0017,.001),ivory,.0004)
    line.rotation_euler.z=angle
bpy.ops.wm.save_as_mainfile(filepath=str(art/'SurfaceStandard.blend'))
group('SurfaceStandard',[o for o in bpy.context.scene.objects if o.type=='MESH'])
bpy.ops.export_scene.gltf(filepath=str(out/'standard.glb'),export_format='GLB',export_yup=True,export_apply=True)
