"""Build fitted upholstery and a draped wool blanket for the scanned settee.

Run with Blender in background mode. The arm support is sampled from the
actual production sofa so the textile meets the leather at the right height.
"""
import math
from pathlib import Path

import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

ROOT = Path(__file__).resolve().parents[1]
SCANS = ROOT / "native/home/scans"
NATIVE = ROOT / "native/home"
ART = ROOT / "artwork/living"
ART.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.import_scene.gltf(filepath=str(SCANS / "settee.glb"))
imported = list(bpy.context.scene.objects)
def xyz(x, y, z):
    return Vector((x, -z, y))

placement = Matrix.Translation(xyz(4.77, .009, 1.20)) @ Matrix.Rotation(math.pi / 2, 4, "Z")
points, polygons = [], []
for sofa in (obj for obj in imported if obj.type == "MESH"):
    offset = len(points)
    points.extend(placement @ sofa.matrix_world @ vertex.co for vertex in sofa.data.vertices)
    polygons.extend(tuple(offset+index for index in face.vertices) for face in sofa.data.polygons)
support = BVHTree.FromPolygons(points, polygons)

def wool(name, palette, roughness, normal_strength, stripe=False):
    material = bpy.data.materials.new(name)
    material.diffuse_color = (*palette, 1.)
    material.use_nodes = True
    shader = material.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Sheen Weight"].default_value = .19
    shader.inputs["Specular IOR Level"].default_value = .32
    texture = bpy.data.images.new(name + " Weave", width=192, height=192, alpha=False)
    pixels = []
    for row in range(192):
        for column in range(192):
            weave = (.82 + .16 * math.cos(row * math.pi * .5) * math.cos(column * math.pi))
            knots = .94 + .075 * math.sin(column * 1.661 + row * 2.977)
            band = 1.
            if stripe:
                row_fraction = (row / 192) % .50
                if .065 < row_fraction < .105: band = .39
                elif .125 < row_fraction < .138 or .298 < row_fraction < .314: band = .56
            pixels.extend([*(channel * weave * knots * band for channel in palette), 1.])
    texture.pixels.foreach_set(pixels)
    texture.pack()
    image = material.node_tree.nodes.new("ShaderNodeTexImage")
    image.image = texture
    material.node_tree.links.new(image.outputs["Color"], shader.inputs["Base Color"])
    normal = material.node_tree.nodes.new("ShaderNodeTexImage")
    normal.image = bpy.data.images.load(str(ROOT / "native/surfaces/linen-normal.jpg"), check_existing=True)
    normal.image.colorspace_settings.name = "Non-Color"
    strength = material.node_tree.nodes.new("ShaderNodeNormalMap")
    strength.inputs["Strength"].default_value = normal_strength
    material.node_tree.links.new(normal.outputs["Color"], strength.inputs["Color"])
    material.node_tree.links.new(strength.outputs["Normal"], shader.inputs["Normal"])
    return material

def mesh(name, vertices, faces, coordinates, material):
    data = bpy.data.meshes.new(name)
    data.from_pydata(vertices, [], faces)
    data.update()
    uv = data.uv_layers.new()
    for poly in data.polygons:
        poly.use_smooth = True
        for vertex, loop in zip(poly.vertices, poly.loop_indices):
            uv.data[loop].uv = coordinates[vertex]
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    data.materials.append(material)
    return obj

def seam(name, points, thickness, material, closed=True):
    curve = bpy.data.curves.new(name, "CURVE")
    curve.dimensions = "3D"
    curve.bevel_depth = thickness
    curve.bevel_resolution = 2
    line = curve.splines.new("POLY")
    line.points.add(len(points) - 1)
    for vertex, point in zip(line.points, points):
        vertex.co = (*point, 1.)
    line.use_cyclic_u = closed
    obj = bpy.data.objects.new(name, curve)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(material)
    return obj

cream = wool("Flax cushion", (.50, .395, .259), .91, .20)
moss = wool("Moss herringbone", (.197, .248, .167), .86, .24)
throw = wool("Rust and oat jacquard", (.52, .371, .240), .92, .29, True)
thread = bpy.data.materials.new("Dark flax piping")
thread.diffuse_color = (.26, .159, .085, 1.)

def pillow(name, center, size, angle, thickness, material):
    n = 27
    vertices, faces, coordinates = [], [], []
    for side in [-1, 1]:
        for row in range(n):
            for column in range(n):
                u, v = 2. * column / (n - 1) - 1., 2. * row / (n - 1) - 1.
                seam_distance = max(abs(u), abs(v))
                puff = max(0., (1.-u*u) * (1.-v*v)) ** .48
                crease = (.006 * math.sin(u*12.+v*10.) + .004*math.sin(23.*v-4.*u))
                depth = .006 + thickness * puff + crease * (1. - puff) * (1. - seam_distance)
                y = (u * math.sin(angle) + v * math.cos(angle)) * size * .5
                z = (u * math.cos(angle) - v * math.sin(angle)) * size * .5
                pinch = (1. - .082 * abs(u*v))
                x = center[0] - .25*y + side*depth
                vertices.append(xyz(x, center[1]+y*pinch, center[2]+z*pinch))
                coordinates.append((column/(n-1)*2., row/(n-1)*2.))
    edge = list(range(n)) + [r*n+n-1 for r in range(1,n)] + list(range(n*n-2,(n-1)*n-1,-1)) + [r*n for r in range(n-2,0,-1)]
    for offset in [0, n*n]:
        for row in range(n-1):
            for column in range(n-1):
                i = offset + row*n + column
                face = (i,i+1,i+n+1,i+n)
                faces.append(face if offset==0 else face[::-1])
    for i, k in zip(edge, edge[1:] + edge[:1]):
        faces.append((i,k,n*n+k,n*n+i))
    mesh(name, vertices, faces, coordinates, material)
    seam(name + " welt", [(vertices[i]+vertices[i+n*n])*.5 for i in edge], .0021, thread)

pillow("Flax pillow", (4.686,.563,.535), .475, -.20, .079, cream)
pillow("Moss pillow", (4.709,.515,1.742), .420, .16, .067, moss)

# Path in metres across the lip, supported by the scanned roll up to its
# outer tangent. A hand-authored fold leaves the outside edge hanging down.
path = [(1.889,.280),(1.962,.285),(2.028,.338),(2.075,.47),(2.115,.667),
        (2.155,.757),(2.205,.834),(2.257,.885),(2.324,.878),(2.385,.815),
        (2.429,.710),(2.451,.615),(2.468,.519),(2.477,.387),(2.485,.252)]
rows, cols = (len(path)-1)*4+1, 44
vertices, faces, coordinates = [], [], []
for row in range(rows):
    section = min(row//4,len(path)-2)
    blend = (row-section*4)/4
    z, y = (a+(b-a)*blend for a,b in zip(path[section], path[section+1]))
    for column in range(cols):
        u = column / (cols-1)
        x = 4.69+.54*u+.031*math.cos((z-2.2)*7.4)
        w = math.sin(u*math.tau*3.3+z*6.4)*.009 + math.sin(u*math.tau*6.0-z*7.7)*.006
        scan = support.ray_cast(xyz(x,1.65,z), Vector((0,0,-1)))[0] if 1.95<z<2.393 else None
        surface = max(y, scan.z+.014 if scan else y)
        soft = (surface + w * (1.8 if z>2.392 else .70))
        vertices.append(xyz(x,soft,z+w*(1.2 if z>2.39 else .46)))
        coordinates.append((u*4.,row/(rows-1)*1.6))
for row in range(rows-1):
    for column in range(cols-1):
        i = row*cols+column
        faces.append((i,i+cols,i+cols+1,i+1))
blanket = mesh("Draped jacquard", vertices, faces, coordinates, throw)
solid = blanket.modifiers.new("Bound wool thickness", "SOLIDIFY")
solid.thickness = .0055
solid.offset = 0
edge = list(range(cols)) + [r*cols+cols-1 for r in range(1,rows)] + list(range(rows*cols-2,(rows-1)*cols-1,-1)) + [r*cols for r in range(rows-2,0,-1)]
seam("Blanket selvage", [vertices[i] for i in edge], .0028, thread)

# Bake light mesh data and embedded textures into portable assets.
for obj in imported:
    bpy.data.objects.remove(obj, do_unlink=True)
bpy.data.orphans_purge(do_local_ids=True, do_linked_ids=False, do_recursive=True)
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=str(ART/"SetteeTextiles.blend"), compress=True)
bpy.ops.export_scene.gltf(filepath=str(NATIVE/"settee-textiles.glb"), export_format="GLB",
                          export_yup=True, export_apply=True, export_animations=False)
print("AFTERLIGHT TEXTILES", len(vertices), "blanket vertices", flush=True)
