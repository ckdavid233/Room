"""Localized, repeatable head sculpt for the existing Afterlight resident.

blender -b artwork/mirror/Resident.blend --python-exit-code 1 --python tools/sculpt_resident_face.py -- ART_TRIAL NATIVE_GLB [baseline|candidate]
This creates review files only; promote the candidate .blend and .glb after QA.
Coordinates are in glTF metres (Blender X, Blender Z, negative Blender Y).
"""
import json
import struct
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix, Vector

out, stock, mode = sys.argv[sys.argv.index("--") + 1:]
out, stock = Path(out).resolve(), Path(stock).resolve()
out.mkdir(parents=True, exist_ok=True)
rig = bpy.data.objects["ResidentRig"]
scene = bpy.context.scene
names = ("ResidentSkin", "Brows")


def bell(value, center, spread):
    return np.exp(-np.square((value - center) / spread))


def smooth(value, start, end):
    u = np.clip((value - start) / (end - start), 0., 1.)
    return u*u*(3.-2.*u)


def deformation(p, name):
    """Separate anatomy volumes, fading smoothly before the neck and scalp."""
    x, y, z = p.T
    dx = x - .001
    ax = np.sqrt(dx*dx+1e-10)
    side = dx / np.sqrt(dx*dx+.000030)
    face = smooth(z,.067,.129)*smooth(y,1.448,1.478)*(1.-smooth(y,1.641,1.662))
    cheek = bell(ax,.047,.020)*bell(y,1.570,.022)*smooth(z,.094,.144)
    buccal = bell(ax,.048,.019)*bell(y,1.541,.018)*smooth(z,.095,.137)
    # A clearer mandibular corner and broader parabolic chin front replace the
    # near-continuous rounded football oval. Preserve the submandibular neck.
    jaw = bell(ax,.049,.029)*bell(y,1.508,.029)*smooth(z,.057,.119)
    chin = bell(dx,.001,.030)*bell(y,1.490,.015)*smooth(z,.112,.148)
    chin_sides = bell(ax,.020,.012)*bell(y,1.490,.014)*smooth(z,.113,.147)
    lid_stop = 1.-.84*bell(ax,.032,.020)*bell(y,1.601,.0065)
    orbital_rim = bell(ax,.044,.026)*bell(y,1.612,.012)*smooth(z,.107,.143)*lid_stop
    inferior = bell(ax,.032,.025)*bell(y,1.587,.0075)*smooth(z,.106,.144)*lid_stop
    radix = bell(dx,.001,.014)*bell(y,1.588,.022)*smooth(z,.138,.154)
    tip = bell(dx,0,.016)*bell(y,1.562,.012)*smooth(z,.153,.173)
    ala = bell(ax,.019,.010)*bell(y,1.552,.009)*smooth(z,.134,.158)
    # Same continuous field across both lips and the internal seam. Retain
    # closed mouth while reducing lip protrusion and refining the philtrum.
    mouth = bell(dx,.001,.026)*bell(y,1.522,.012)*smooth(z,.129,.158)
    cupid = bell(ax,.007,.006)*bell(y,1.531,.006)*smooth(z,.148,.163)
    lip_corner = bell(ax,.025,.010)*bell(y,1.525,.008)*smooth(z,.116,.140)
    lip_seam = 1.5265 - .0045*smooth(ax,.005,.031)
    close_mouth = -(y-lip_seam)*.26*bell(y,1.525,.008)*bell(ax,.009,.024)*smooth(z,.139,.159)
    layer = 1. if name=="ResidentSkin" else .99
    delta = np.column_stack((
        side*(.0055*jaw+.0039*chin_sides+.0039*cheek-.0015*ala-.0017*radix+.0016*lip_corner),
        -.0040*chin+.0015*cheek-.0010*buccal-.0018*tip+.0015*cupid+.0008*lip_corner+close_mouth,
        .0041*jaw+.0060*chin+.0052*cheek-.0043*buccal+.0038*orbital_rim-.0019*inferior+
            .0037*radix-.0042*tip+.0010*ala-.0034*mouth+.0027*cupid-.0012*lip_corner
    )) * (face*layer)[:,None]
    # Do not alter the temple hair attachment, the ear silhouette or scalp.
    delta *= (1.-smooth(ax,.069,.086))[:,None]
    return delta


def transform(x):
    return x[:, [0,2,1]] * [1,1,-1]


def render(label):
    # Same neutral rig, lighting, lens and crop before / after (no poses).
    active, saved = scene.camera, {
        b.name:b.matrix_basis.copy() for b in rig.pose.bones
    }
    settings = (scene.cycles.device, scene.cycles.samples, scene.render.threads_mode,
                scene.render.threads, scene.render.resolution_x, scene.render.resolution_y,
                scene.render.resolution_percentage, scene.render.filepath,
                scene.render.image_settings.file_format)
    for b in rig.pose.bones:
        b.matrix_basis = Matrix.Identity(4)
    lens = bpy.data.cameras.new("Face comparison")
    lens.type = "ORTHO"
    lens.ortho_scale = .326
    camera = bpy.data.objects.new("Face comparison", lens)
    scene.collection.objects.link(camera)
    scene.camera = camera
    scene.cycles.device = "CPU"
    scene.cycles.samples = 14
    scene.render.threads_mode = "FIXED"
    scene.render.threads = 6
    scene.render.resolution_x = scene.render.resolution_y = 640
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    for label2, offset in (("front",(0.,-1.35,0.)),("three-quarter",(.84,-1.05,0.))):
        target = Vector((0.,-.087,1.59))
        camera.location = target + Vector(offset)
        camera.rotation_euler = (target-camera.location).to_track_quat("-Z","Y").to_euler()
        bpy.context.view_layer.update()
        scene.render.filepath = str(out/f"{label}-{label2}.png")
        bpy.ops.render.render(write_still=True)
    scene.camera = active
    bpy.data.objects.remove(camera, do_unlink=True)
    bpy.data.cameras.remove(lens)
    for b in rig.pose.bones:
        b.matrix_basis = saved[b.name]
    (scene.cycles.device, scene.cycles.samples, scene.render.threads_mode,
     scene.render.threads, scene.render.resolution_x, scene.render.resolution_y,
     scene.render.resolution_percentage, scene.render.filepath,
     scene.render.image_settings.file_format) = settings
    bpy.context.view_layer.update()


def sculpt_blend():
    report = {}
    for name in names:
        mesh = bpy.data.objects[name].data
        assert not mesh.shape_keys, f"{name}: shape keys require separate transform"
        coords = np.empty(len(mesh.vertices)*3, dtype=np.float32)
        mesh.vertices.foreach_get("co",coords)
        points=transform(coords.reshape(-1,3))
        edit=deformation(points,name)
        new=(points+edit)[:,[0,2,1]]*[1,-1,1]
        mesh.vertices.foreach_set("co", np.ascontiguousarray(new,dtype=np.float32).ravel())
        mesh.update()
        report[name]=points[np.linalg.norm(edit,axis=1)>.0001]
        print(f"Face sculpt {name}: {len(report[name])} vertices over 0.1 mm, max {1000*np.linalg.norm(edit,axis=1).max():.2f} mm")
    return report


def patch_gltf(blend_reports):
    raw=stock.read_bytes()
    size, type_=struct.unpack_from("<I4s",raw,12)
    assert type_==b"JSON"
    n, type_=struct.unpack_from("<I4s",raw,20+size)
    assert type_==b"BIN\0" and len(raw)==28+size+n
    doc=json.loads(raw[20:20+size])
    old=raw[28+size:]
    new=bytearray(old)
    modified=[]
    json_paths=[]
    def accessor(mesh,attr):
        ident=mesh["primitives"][0]["attributes"][attr]
        ac=doc["accessors"][ident]
        view=doc["bufferViews"][ac["bufferView"]]
        assert view.get("buffer",0)==0 and "byteStride" not in view and ac["componentType"]==5126
        dims={"VEC3":3,"VEC4":4}[ac["type"]]
        offset=ac.get("byteOffset",0)+view.get("byteOffset",0)
        return ac,np.frombuffer(new,dtype="<f4",count=ac["count"]*dims,offset=offset).reshape(-1,dims),offset,ident
    for name in names:
        mesh,=(m for m in doc["meshes"] if m["name"]==name)
        ac,xyz,offset,ident=accessor(mesh,"POSITION")
        orig=xyz.copy().astype("f8")
        scaled=deformation(orig,name)
        changed=(scaled!=0.).any(axis=1)
        moved=np.linalg.norm(scaled,axis=1)
        overlap=set(tuple(x) for x in np.round(orig[moved>.00011],5))
        expected=set(tuple(x) for x in np.round(blend_reports[name],5))
        overlap=set(tuple(np.round(x,4)) for x in overlap)
        expected=set(tuple(np.round(x,4)) for x in expected)
        assert len(overlap.intersection(expected))>.80*len(expected), name
        xyz[changed]=(orig+scaled)[changed]
        idx=doc["accessors"][mesh["primitives"][0]["indices"]]
        idx_view=doc["bufferViews"][idx["bufferView"]]
        assert "byteStride" not in idx_view
        tri=np.frombuffer(old,dtype={5123:"<u2",5125:"<u4"}[idx["componentType"]],
                          count=idx["count"],offset=idx_view.get("byteOffset",0)+idx.get("byteOffset",0)).reshape(-1,3)
        tri=tri[changed[tri].any(1)]
        def triangle_normals(p):
            q,r,s=p[tri].transpose((1,0,2))
            return np.cross(r-q,s-q)
        before=triangle_normals(orig)
        after=triangle_normals(xyz)
        pre_area=np.linalg.norm(before,axis=1)
        post_area=np.linalg.norm(after,axis=1)
        stable=pre_area>1e-10
        assert min(post_area[stable]/pre_area[stable])>.62, name
        assert min((before[stable]*after[stable]).sum(1))>0., name
        assert not changed[orig[:,1]<1.448].any() and not changed[orig[:,1]>=1.662].any()
        modified.append((offset,offset+xyz.nbytes))
        # Transform the existing smooth shading frames by the local
        # deformation Jacobian (inverse transpose for surface normals).
        t=orig[changed]
        eps=2e-5
        e=np.eye(3)*eps
        jac=np.eye(3)+np.stack([(deformation(t+d,name)-deformation(t-d,name))/(2.*eps) for d in e],axis=2)
        det=np.linalg.det(jac)
        assert det.min()>.46, (name,float(det.min()))
        _,nr,nr_off,_=accessor(mesh,"NORMAL")
        normal=np.linalg.solve(jac.transpose(0,2,1),nr[changed,:,None]).squeeze(2)
        normal/=np.linalg.norm(normal,axis=1)[:,None]
        nr[changed]=normal
        modified.append((nr_off,nr_off+nr.nbytes))
        if "TANGENT" in mesh["primitives"][0]["attributes"]:
            _,tg,tg_off,_=accessor(mesh,"TANGENT")
            tangent=(jac@tg[changed,:3,None]).squeeze(2)
            tangent-=normal*(normal*tangent).sum(1)[:,None]
            tangent/=np.linalg.norm(tangent,axis=1)[:,None]
            tg[changed,:3]=tangent
            modified.append((tg_off,tg_off+tg.nbytes))
        bounds=(xyz.min(0).tolist(),xyz.max(0).tolist())
        for bound, key in zip(bounds,("min","max")):
            if key in ac:
                ac[key]=bound
                json_paths.append((ident,key))
        print(f"GLB {name}: {np.count_nonzero(moved>.0001)} vertices over 0.1 mm, min local Jacobian {det.min():.3f}")
    end=0
    for lo,hi in sorted(modified):
        assert old[end:lo]==new[end:lo]
        end=hi
    assert old[end:]==new[end:]
    original=json.loads(raw[20:20+size])
    for i,key in json_paths:
        original["accessors"][i][key]=doc["accessors"][i][key]
    assert original==doc, "non-face glTF metadata unexpectedly changed"
    meta=json.dumps(doc,separators=(",",":"),ensure_ascii=False).encode("utf8")
    meta+=b" "*((-len(meta))%4)
    target=struct.pack("<4sII",b"glTF",2,28+len(meta)+n)+struct.pack("<I4s",len(meta),b"JSON")+meta+struct.pack("<I4s",n,b"BIN\0")+new
    (out/"resident.glb").write_bytes(target)
    print("Verified every non-face buffer byte, UV/skin weights, images, and skeleton unchanged.")


if mode=="baseline":
    render("before")
elif mode=="candidate":
    moved=sculpt_blend()
    patch_gltf(moved)
    render("after")
    bpy.ops.wm.save_as_mainfile(filepath=str(out/"Resident.blend"),compress=True)
else:
    raise RuntimeError("Expected baseline or candidate")
