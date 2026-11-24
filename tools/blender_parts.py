"""Machined, printed and bent components in Blender metres."""
import bpy
from math import cos, sin, pi, radians
from mathutils import Vector

def material(name, rgb, rough=.52, metal=0, image=None):
    m=bpy.data.materials.new(name)
    m.diffuse_color=(*rgb,1)
    m.use_nodes=True
    p=m.node_tree.nodes.get("Principled BSDF")
    p.inputs["Base Color"].default_value=(*rgb,1)
    p.inputs["Roughness"].default_value=rough
    p.inputs["Metallic"].default_value=metal
    if image:
        tex=m.node_tree.nodes.new("ShaderNodeTexImage")
        tex.image=bpy.data.images.load(str(image),check_existing=True)
        m.node_tree.links.new(tex.outputs["Color"],p.inputs["Base Color"])
    return m

def assign(o,name,mat):
    o.name=name
    o.data.materials.append(mat)
    return o

def bevel(o,width,segments=3):
    if width<=0:return
    mod=o.modifiers.new("Edge radius","BEVEL")
    mod.width=width
    mod.segments=segments
    mod.limit_method='ANGLE'
    mod.harden_normals=True
    n=o.modifiers.new("Face weighted normals","WEIGHTED_NORMAL")
    n.keep_sharp=True

def box(name,p,size,mat,r=.002):
    bpy.ops.mesh.primitive_cube_add(size=1,location=p)
    o=bpy.context.object
    o.dimensions=size
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    assign(o,name,mat)
    bevel(o,r)
    return o

def cylinder(name,p,r,depth,mat,axis="Z",be=.0009,verts=40):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts,radius=r,depth=depth,location=p)
    o=bpy.context.object
    if axis=="Y":o.rotation_euler.x=pi/2
    if axis=="X":o.rotation_euler.y=pi/2
    assign(o,name,mat)
    for poly in o.data.polygons:
        if len(poly.vertices)==4:poly.use_smooth=True
    bevel(o,be,2)
    return o

def rod(name,a,b,r,mat):
    offset=Vector(b)-Vector(a)
    o=cylinder(name,(Vector(a)+Vector(b))/2,r,offset.length,mat,be=.0004,verts=16)
    o.rotation_euler=offset.to_track_quat('Z','Y').to_euler()
    return o

def path(name,points,r,mat):
    curve=bpy.data.curves.new(name,'CURVE')
    curve.dimensions='3D'
    curve.resolution_u=8
    curve.bevel_depth=r
    curve.bevel_resolution=2
    spline=curve.splines.new('BEZIER')
    spline.bezier_points.add(len(points)-1)
    for h,p in zip(spline.bezier_points,points):
        h.co=p
        h.handle_left_type=h.handle_right_type='AUTO'
    o=bpy.data.objects.new(name,curve)
    bpy.context.collection.objects.link(o)
    o.data.materials.append(mat)
    return o

def mesh(name,verts,faces,mat,uv=None):
    m=bpy.data.meshes.new(name)
    m.from_pydata(verts,[],faces)
    m.update()
    if uv:
        layer=m.uv_layers.new()
        for i,loop in enumerate(m.loops):layer.data[i].uv=uv[loop.vertex_index]
    o=bpy.data.objects.new(name,m)
    bpy.context.collection.objects.link(o)
    return assign(o,name,mat)

def label(name,x,y,z,w,h,mat,face="front"):
    if face=="front":
        v=[(x-w/2,y,z-h/2),(x+w/2,y,z-h/2),(x+w/2,y,z+h/2),(x-w/2,y,z+h/2)]
    else:
        v=[(x-w/2,y-h/2,z),(x+w/2,y-h/2,z),(x+w/2,y+h/2,z),(x-w/2,y+h/2,z)]
    return mesh(name,v,[(0,1,2,3)],mat,[(0,0),(1,0),(1,1),(0,1)])

def rings(name,layers,mat,smooth=True):
    """Connect similarly sampled rings, including the rear and front faces."""
    count=len(layers[0])
    faces=[tuple(reversed(range(count)))]
    for j in range(len(layers)-1):
        for i in range(count):
            a=j*count+i
            b=j*count+(i+1)%count
            faces.append((a,b,b+count,a+count))
    faces.append(tuple(range((len(layers)-1)*count,len(layers)*count)))
    o=mesh(name,[v for layer in layers for v in layer],faces,mat)
    if smooth:
        for f in o.data.polygons[1:-1]:f.use_smooth=True
    return o

def revolution(name,x,y,profile,mat):
    return rings(name,[[(x+r*cos(2*pi*i/48),y+r*sin(2*pi*i/48),z) for i in range(48)]
                       for z,r in profile],mat)

def rounded_ring(x,y,z,w,d,r):
    pts=[]
    for sx,sy,start in [(1,1,0),(-1,1,90),(-1,-1,180),(1,-1,270)]:
        for i in range(6):
            t=radians(start+i*18)
            pts.append((x+sx*(w/2-r)+r*cos(t),y+sy*(d/2-r)+r*sin(t),z))
    return pts


def group(name,items,origin=(0,0,0)):
    bpy.ops.object.select_all(action='DESELECT')
    for obj in items:obj.select_set(True)
    bpy.context.view_layer.objects.active=items[0]
    bpy.ops.object.convert(target='MESH')
    bpy.ops.object.join()
    obj=bpy.context.object
    bpy.context.scene.cursor.location=origin
    bpy.ops.object.origin_set(type='ORIGIN_CURSOR')
    obj.name=name
    return obj
