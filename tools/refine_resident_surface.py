"""Afterlight resident polish: reversible skin, hairline and shoulder pass.

Run Blender background with an existing Resident.blend; pass an output folder
after --. Source .blend stays untouched. Blender Studio Project Heist's base
mesh workflow and eyelid contour guide inspired the separate anatomy pass.
No third-party mesh, texture or rig is imported by this script.
"""
from pathlib import Path
import sys
import bpy
import numpy as np
from mathutils.bvhtree import BVHTree

out = Path(sys.argv[sys.argv.index("--") + 1])
out.mkdir(parents=True, exist_ok=True)
scene = bpy.context.scene
rig = bpy.data.objects["ResidentRig"]
pose = {bone.name: bone.matrix_basis.copy() for bone in rig.pose.bones}
portrait = scene.camera
profile = next(o for o in scene.objects if o.type == "CAMERA" and o.name.startswith("03"))
body = next(o for o in scene.objects if o.type == "CAMERA" and o.name.startswith("02"))
skin, hair, jacket = (bpy.data.objects[n] for n in ("ResidentSkin", "Hair", "Wardrobe"))
original = (scene.cycles.device, scene.cycles.samples, scene.render.threads_mode,
            scene.render.threads, scene.render.resolution_percentage, scene.render.filepath)
scene.cycles.device = "CPU"
scene.cycles.samples = 16
scene.render.threads_mode = "FIXED"
scene.render.threads = 4
scene.render.resolution_percentage = 62
scene.render.image_settings.file_format = "PNG"

def take(camera, file):
    scene.camera = camera
    scene.render.filepath = str(out / file)
    bpy.ops.render.render(write_still=True)

if not (out / "01-face-before.png").exists():
    take(portrait, "01-face-before.png")
    take(profile, "02-profile-before.png")
    take(body, "03-stance-before.png")

def g(v, center, spread):
    return np.exp(-np.square((v - center) / spread))

def ramp(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t*t*(3-2*t)

def uv_space(obj, width, height, extra=None):
    m = obj.data
    uv = m.uv_layers.active.data
    atlas = np.full((height, width, 4), np.nan, dtype=np.float32)
    positions = np.array([(*v.co, 0. if extra is None else extra[v.index]) for v in m.vertices], dtype=np.float32)
    for poly in m.polygons:
        coords = np.array([tuple(uv[l].uv) for l in poly.loop_indices], dtype=np.float32)
        coords *= [width, height]
        coords -= .5
        xyz = positions[list(poly.vertices)]
        for i in range(1, len(coords)-1):
            p,q,r=coords[[0,i,i+1]]
            mat=np.stack((q-p,r-p),axis=1)
            if abs(np.linalg.det(mat))<1e-6:
                continue
            xl,yl=np.maximum(np.floor(np.min((p,q,r),axis=0)).astype(int),[0,0])
            xr,yr=np.minimum(np.ceil(np.max((p,q,r),axis=0)).astype(int)+1,[width,height])
            if xl>=xr or yl>=yr:
                continue
            yy,xx=np.mgrid[yl:yr,xl:xr]
            weights=(np.stack((xx,yy),axis=-1)-p)@np.linalg.inv(mat).T
            valid=(weights>=-.008).all(axis=-1)&(weights.sum(axis=-1)<=1.008)
            rows, cols=yy[valid],xx[valid]
            atlas[rows,cols]=xyz[0]+weights[valid]@(xyz[[i,i+1]]-xyz[0])
    # Pad boundaries for texture filtering without wrap or cross-island overwrite.
    for _ in range(2):
        valid=np.isfinite(atlas[...,0])
        current=atlas.copy()
        for dst, src in ((np.s_[1:,:],np.s_[:-1,:]),(np.s_[:-1,:],np.s_[1:,:]),
                         (np.s_[:,1:],np.s_[:,:-1]),(np.s_[:,:-1],np.s_[:,1:])):
            use=~valid[dst]&valid[src]&~np.isfinite(atlas[dst][...,0])
            atlas[dst][use]=current[src][use]
    return atlas

def image_node(obj, file):
    return next(n for n in obj.data.materials[0].node_tree.nodes if n.type=="TEX_IMAGE" and n.image.name==file)

def pixels(node):
    image=node.image
    w,h=image.size
    a=np.empty(w*h*4,dtype=np.float32)
    image.pixels.foreach_get(a)
    return a.reshape((h,w,4))

def install(node, rgba, name):
    h,w,_=rgba.shape
    new=bpy.data.images.new(name,w,h,alpha=True,float_buffer=False)
    new.colorspace_settings.name="sRGB"
    new.alpha_mode="STRAIGHT"
    new.file_format="PNG"
    new.pixels.foreach_set(np.ascontiguousarray(rgba,dtype=np.float32).ravel())
    new.filepath_raw=str(out / (name+".png"))
    new.save()
    new.pack()
    node.image=new

skin_color=image_node(skin,"ResidentSkin.jpg")
face=pixels(skin_color)
atlas=uv_space(skin,face.shape[1],face.shape[0])
x,y,z,_=np.nan_to_num(atlas).transpose((2,0,1))
valid=np.isfinite(atlas[...,0])
xx=np.abs(x)
front=ramp(-y,.108,.139)
orbital=g(xx,.033,.024)*g(z,1.603,.011)*front*valid
upper_fold=orbital*g(z,1.607,.0042)
lower_fold=orbital*g(z,1.591,.0047)
outer=g(xx,.055,.014)*g(z,1.598,.008)*front*valid
# Keep the shadow narrow and follow anatomical position, not image lighting.
shade=np.clip(.23*upper_fold+.105*lower_fold+.074*outer,0,.26)
face[...,:3]*=(1-shade[...,None]*np.array([.70,.95,1.04],dtype=np.float32))
# Faint cool stubble at the transition so low density shows roots, not a fake shadow band.
temple=g(xx,.067,.014)*g(y,-.095,.033)*g(z,1.587,.027)*valid
noise=.45+.55*np.sin(5263*x+3622*z+455*y)**2
face[...,:3]*=1-(.082*temple*noise)[...,None]
install(skin_color, face, "ResidentSkinOrbital")

# Do not reduce opacity where the shell does not have a real scalp underneath.
tree=BVHTree.FromPolygons([v.co.copy() for v in skin.data.vertices],
                          [tuple(f.vertices) for f in skin.data.polygons])
gaps=[tree.find_nearest(v.co)[3] for v in hair.data.vertices]
hair_color=image_node(hair,"Hair.png")
rgba=pixels(hair_color)
atlas=uv_space(hair,rgba.shape[1],rgba.shape[0],gaps)
x,y,z,gap=np.nan_to_num(atlas).transpose((2,0,1))
valid=np.isfinite(atlas[...,0])
side=ramp(np.abs(x),.042,.065)*valid
temple_density=1-ramp(z,1.566,1.642)
under_scalp=1-ramp(gap,.002,.0055)
flow=1+.065*np.sin(2681*z-1127*y+1.42*np.sin(y*1580))
fade=side*temple_density*under_scalp*ramp(-y,.035,.078)*flow
rgba[...,3]*=1-.64*fade
tone=side*(1-ramp(z,1.59,1.657))*ramp(-y,.036,.082)
rgba[...,:3]*=1+tone[...,None]*np.array([-.13,-.035,.065],dtype=np.float32)
install(hair_color,rgba,"ResidentTempleDensity")

# Round the padded-looking outer shoulder line; keep seam/arm skin bindings.
# Limit to shoulder band; the wrist, elbow, collar and hands are unchanged.
for v in jacket.data.vertices:
    x,y,z=v.co
    sh=float(g(abs(x),.186,.061)*g(z,1.393,.047))
    v.co.x=x*(1-.033*sh)
    v.co.z=z-.0065*sh
jacket.data.update()
bpy.context.view_layer.update()
take(portrait, "04-face-after.png")
take(profile, "05-profile-after.png")
take(body, "06-stance-after.png")

scene.camera=portrait
(scene.cycles.device, scene.cycles.samples, scene.render.threads_mode,
 scene.render.threads, scene.render.resolution_percentage, scene.render.filepath)=original
for bone in rig.pose.bones:
    bone.matrix_basis.identity()
bpy.context.view_layer.update()
bpy.ops.object.select_all(action="DESELECT")
rig.select_set(True)
for ob in scene.objects:
    if ob.type=="MESH" and ob.parent==rig:
        ob.select_set(True)
bpy.ops.export_scene.gltf(filepath=str(out/"resident.glb"),export_format="GLB",export_yup=True,
                         export_skins=True,export_animations=False,export_def_bones=True,
                         export_cameras=False,export_lights=False,use_selection=True)
for bone in rig.pose.bones:
    bone.matrix_basis=pose[bone.name]
bpy.context.view_layer.update()
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(out/"Resident.blend"),compress=True)
print("AFTERLIGHT_ORBITAL_GROOM_COMPLETE",flush=True)
