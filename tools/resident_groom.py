"""Build a game-ready groom on the fitted resident scalp in Blender."""
import math
import random

import bpy
from mathutils import Quaternion, Vector
from mathutils.bvhtree import BVHTree

CROWN = Vector((-.004, -.054, 1.646))


def surface_sample(index, theta, polar):
    normal = Vector((math.sin(theta) * math.sin(polar),
                     -math.cos(theta) * math.sin(polar), math.cos(polar)))
    hit, _, _, _ = index.ray_cast(CROWN + normal * .28, -normal, .35)
    if hit is None or hit.z < 1.573:
        return None
    return hit, normal


def hair_material():
    material = bpy.data.materials.new("Resident groom")
    material.diffuse_color = (.031, .019, .012, 1.)
    material.use_nodes = True
    shader = material.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (1., 1., 1., 1.)
    shader.inputs["Roughness"].default_value = .51
    shader.inputs["Specular IOR Level"].default_value = .25
    shader.inputs["Anisotropic"].default_value = .47
    dye = material.node_tree.nodes.new("ShaderNodeVertexColor")
    dye.layer_name = "Pigment"
    material.node_tree.links.new(dye.outputs["Color"], shader.inputs["Base Color"])
    mask=bpy.data.images.new("Tapered hair fibres",width=128,height=64,alpha=True)
    texels=[]
    for row in range(64):
        t=row/63.
        for column in range(128):
            u=column/127.
            fibre=.25+.53*max(0.,math.cos(t*math.tau*7.))
            ribbon=min(1.,u*12.,(1.-u)*24.)*min(1.,t*12.,(1.-t)*12.)
            texels.extend((1.,1.,1.,fibre*ribbon))
    mask.pixels.foreach_set(texels)
    mask.pack()
    alpha=material.node_tree.nodes.new("ShaderNodeTexImage")
    alpha.image=mask
    material.node_tree.links.new(alpha.outputs["Alpha"],shader.inputs["Alpha"])
    return material


def add_groom(rig):
    source = bpy.data.objects["Hair"].data
    scalp = BVHTree.FromPolygons([v.co.copy() for v in source.vertices],
                                  [tuple(p.vertices) for p in source.polygons])
    rng = random.Random(71091)
    points, triangles, coordinates, dye = [], [], [], []

    def add_lock(theta, start, sweep, length, width, rise, loose):
        path = []
        count = 8
        for row in range(count):
            t = row / (count - 1)
            angle = theta + sweep * (t + .17 * math.sin(t*math.pi))
            sampled = surface_sample(scalp, angle, start + length*t)
            if not sampled:
                return
            point, normal = sampled
            offset = .0004 + rise * math.sin(math.pi * (t*.81 + .08))
            if loose:
                offset += .0042 * t*t
            path.append((point + normal*offset, normal))
        beginning = len(points)
        brown = rng.uniform(.69,1.42)
        for row, (point, normal) in enumerate(path):
            t = row / (count - 1)
            after = path[min(row+1,count-1)][0]
            before = path[max(row-1,0)][0]
            right = (after-before).normalized().cross(normal).normalized()
            taper = max(.08, math.sin(math.pi*(t*.86+.10))**.58) * (1. - .72*t**3)
            for side in (-1,0,1):
                bump = width*.18 if side==0 else 0.
                points.append(point+right*(side*width*taper)+normal*bump)
                coordinates.append((t,(side+1)*.5))
                tint = brown * (.80 if side else 1.09) * (.88+.24*t)
                dye.append((.030*tint,.020*tint,.013*tint,1.))
        for row in range(count-1):
            for col in range(2):
                a=beginning+row*3+col
                triangles.extend(((a,a+4,a+3),(a,a+1,a+4)))

    for ring in range(5):
        density = 33 + ring*7
        for j in range(density):
            theta = math.tau*(j+rng.uniform(-.39,.39))/density
            start = .18 + .245*ring + rng.uniform(-.07,.08)
            toward_front = .64+.36*math.cos(theta)
            length = rng.uniform(.20,.38) * toward_front
            sweep = rng.uniform(.18,.42)*(1.0 if math.sin(theta)>-.4 else -.70)
            add_lock(theta,start,sweep,length,rng.uniform(.00045,.00105),rng.uniform(.0004,.0012),False)

    for j in range(31):
        theta = j*2.39996
        add_lock(theta,rng.uniform(.12,1.20),rng.uniform(-.29,.32),.24,
                 rng.uniform(.00019,.00040),rng.uniform(.0007,.0025),True)
    for j in range(37):
        theta=-1.17+2.31*j/36.+rng.uniform(-.055,.055)
        add_lock(theta,rng.uniform(.40,1.14),rng.uniform(.37,.70),rng.uniform(.12,.27),
                 rng.uniform(.00083,.0018),rng.uniform(.0045,.010),True)

    geometry = bpy.data.meshes.new("Sculpted crown and flyaways")
    geometry.from_pydata(points, [], triangles)
    geometry.update()
    texture = geometry.uv_layers.new()
    color = geometry.color_attributes.new(name="Pigment",type="FLOAT_COLOR",domain="POINT")
    for element, pigment in zip(color.data, dye):
        element.color = pigment
    for poly in geometry.polygons:
        poly.use_smooth = True
        for vertex, loop in zip(poly.vertices, poly.loop_indices):
            texture.data[loop].uv = coordinates[vertex]
    node = bpy.data.objects.new("HairStrands",geometry)
    bpy.context.collection.objects.link(node)
    node.parent = rig
    node.vertex_groups.new(name="head").add(list(range(len(points))),1.,"REPLACE")
    skin = node.modifiers.new("Head attachment","ARMATURE")
    skin.object = rig
    geometry.materials.append(hair_material())
    print("RESIDENT GROOM",len(geometry.polygons),"triangles")
    return scalp


def add_studio_fibres(rig,scalp):
    """Fine Cycles curves that stay on the head while the game uses cards."""
    rng=random.Random(381902)
    bundles=bpy.data.curves.new("Individual crown fibres","CURVE")
    bundles.dimensions="3D"
    bundles.resolution_u=2
    bundles.bevel_resolution=1
    bundles.bevel_depth=.000070
    for index in range(10400):
        theta=rng.uniform(0.,math.tau)
        polar=rng.uniform(.11,1.49)
        length=rng.uniform(.12,.31)
        sweep=(.24+.29*rng.random())*(1. if math.sin(theta)>-.66 else -.84)
        lift=rng.uniform(.0007,.0112)*(1.0 if polar<1.17 else .54)
        phase=rng.uniform(0.,math.tau)
        if index>=8600:
            group=(index-8600)//60
            theta=-1.18+group*.082+rng.uniform(-.06,.06)
            polar=.49+(group%5)*.131+rng.uniform(-.043,.043)
            length=.20+(group%3)*.060+rng.uniform(-.028,.034)
            sweep=.44+(group%4)*.085
            lift=.009+.0022*(group%5)+rng.uniform(-.002,.002)
        positions=[]
        for step in range(7):
            u=step/6.
            sample=surface_sample(scalp,theta+sweep*u+.037*math.sin(phase+u*7.8)*u,polar+length*u)
            if not sample:break
            point,direction=sample
            displacement=.00035+lift*math.sin(u*math.pi*.88)
            positions.append(point+direction*displacement)
        if len(positions)<4:continue
        strand=bundles.splines.new("POLY")
        strand.points.add(len(positions)-1)
        for j,(control,position) in enumerate(zip(strand.points,positions)):
            control.co=(*position,1.)
            control.radius=(.65+.24*rng.random())*(1.-.80*(j/(len(positions)-1))**2)
    material=bpy.data.materials.new("Studio keratin")
    material.use_nodes=True
    nodes=material.node_tree.nodes
    shader=nodes.new("ShaderNodeBsdfHairPrincipled")
    shader.parametrization="MELANIN"
    shader.inputs["Melanin"].default_value=.91
    shader.inputs["Melanin Redness"].default_value=.17
    shader.inputs["Roughness"].default_value=.37
    shader.inputs["Radial Roughness"].default_value=.43
    shader.inputs["Random Color"].default_value=.21
    material.node_tree.links.new(shader.outputs[0],nodes.get("Material Output").inputs["Surface"])
    strands=bpy.data.objects.new("Studio only · individual hair fibres",bundles)
    bpy.context.collection.objects.link(strands)
    bundles.materials.append(material)
    strands.parent=rig
    strands.parent_type="BONE"
    strands.parent_bone="head"
    bpy.context.view_layer.update()
    from mathutils import Matrix
    strands.matrix_world=Matrix.Identity(4)
    print("RESIDENT STUDIO",len(bundles.splines),"individual fibres")


def add_studio():
    scene = bpy.context.scene
    scene.world = bpy.data.worlds.new("Soft neutral studio")
    scene.world.use_nodes = True
    scene.world.node_tree.nodes.get("Background").inputs["Color"].default_value = (.105,.119,.139,1.)
    scene.world.node_tree.nodes.get("Background").inputs["Strength"].default_value = .36
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 48
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 1000
    scene.render.resolution_y = 1100
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.exposure=-.30
    def point(obj, target):
        obj.rotation_euler = (Vector(target)-obj.location).to_track_quat("-Z","Y").to_euler()
    def camera(name, at, subject, focal):
        lens = bpy.data.cameras.new(name)
        lens.lens = focal
        node = bpy.data.objects.new(name, lens)
        bpy.context.collection.objects.link(node)
        node.location = at
        point(node,subject)
        return node
    def light(name, at, subject, power, size, color):
        source = bpy.data.lights.new(name,"AREA")
        source.energy = power
        source.shape = "DISK"
        source.size = size
        source.color = color
        node = bpy.data.objects.new(name, source)
        bpy.context.collection.objects.link(node)
        node.location = at
        point(node,subject)
    scene.camera = camera("01 · Portrait",(.275,-.745,1.660),(0.,-.082,1.613),85)
    camera("02 · Full length",(.79,-3.95,1.37),(0.,-.02,.904),64)
    camera("03 · Hair profile",(.760,-.227,1.725),(0.,-.04,1.632),76)
    light("Softbox",(.58,-1.04,2.16),(0.,-.02,1.40),48.,.65,(1.0,.96,.90))
    light("Window fill",(-.71,-.48,1.70),(0.,0.,1.40),21.,.72,(.84,.91,1.0))
    light("Edge bounce",(.23,.45,1.96),(0.,0.,1.51),28.,.46,(1.,.88,.78))
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type=="VIEW_3D":
                area.spaces.active.region_3d.view_perspective="CAMERA"
                area.spaces.active.overlay.show_overlays=False


def pose_studio(rig):
    def orient(name, axis, amount):
        bone=rig.pose.bones[name]
        local=bone.bone.matrix_local.to_quaternion().inverted()@Vector(axis)
        bone.rotation_mode="QUATERNION"
        bone.rotation_quaternion=Quaternion(local,amount)
    orient("head",(0,0,1),.154)
    orient("neck01",(0,1,0),-.025)
    orient("spine03",(0,1,0),.021)
    orient("shoulder01.L",(0,1,0),-.037)
    for side in ("L","R"):
        orient("eye."+side,(0,0,1),.065)
        orient("orbicularis03."+side,(1,0,0),.167)
        orient("orbicularis04."+side,(1,0,0),-.070)
