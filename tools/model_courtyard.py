"""Build an articulated birch spray for parallax and real directional shadows."""
import bpy, sys, math, random
from mathutils import Vector
from pathlib import Path
root=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(root/'tools'))
from blender_parts import material, mesh
bpy.ops.wm.read_factory_settings(use_empty=True)
assets=root/'artwork/courtyard'
rng=random.Random(4071)
B=lambda p: Vector((p[0],-p[2],p[1]))
leafmat=material('Birch blade • veins and cuticle',(.18,.24,.07),.59,image=assets/'birch-leaf.jpg')
p=leafmat.node_tree.nodes.get('Principled BSDF')
tex=leafmat.node_tree.nodes.new('ShaderNodeTexImage')
tex.image=bpy.data.images.load(str(assets/'birch-normal.png'))
tex.image.colorspace_settings.name='Non-Color'
n=leafmat.node_tree.nodes.new('ShaderNodeNormalMap')
n.inputs['Strength'].default_value=.51
leafmat.node_tree.links.new(tex.outputs['Color'],n.inputs['Color'])
leafmat.node_tree.links.new(n.outputs['Normal'],p.inputs['Normal'])
leafmat.use_backface_culling=False
bark=material('Birch • ridged twig',(.16,.13,.08),.85,image=assets/'birch-bark.jpg')

def skyvec(scale):
    return Vector((rng.uniform(-1,1),rng.uniform(-1,1),rng.uniform(-1,1)))*scale

def make_spray(name,points,spread):
    bv,bf,bu=[],[],[]
    lv,lf,lu,flex=[],[],[],[]
    base=Vector(points[0])
    def tube(points,radii):
        start=len(bv)
        for k,point in enumerate(points):
            d=(points[min(k+1,len(points)-1)]-points[max(0,k-1)]).normalized()
            right=d.cross(Vector((0,0,1)))
            if right.length<.12:right=d.cross(Vector((1,0,0)))
            right.normalize()
            up=d.cross(right)
            for l in range(9):
                angle=l*2*math.pi/8
                bv.append(B(point-base+(right*math.cos(angle)+up*math.sin(angle))*radii[k]))
                bu.append((l/8,k*.47))
                if k and l:
                    a=start+k*9+l
                    bf.append((a-10,a-9,a,a-1))
    def leaf(stem,forward,size,seed):
        length=size*rng.uniform(.92,1.2)
        width=size*rng.uniform(.30,.39)
        direction=(forward+skyvec(.52)+Vector((0,-.31,0))).normalized()
        normal=(Vector((rng.uniform(-.9,.6),rng.uniform(.2,.95),rng.uniform(-.7,.91)))).normalized()
        across=normal.cross(direction)
        if across.length<.1:across=Vector((1,0,0)).cross(direction)
        across.normalize()
        normal=direction.cross(across).normalized()
        first=len(lv); rows=24
        for j in range(rows+1):
            t=j/rows
            radius=max(.008,math.sin(math.pi*t)**.72*(1.10-.26*t))
            serrated=(1 if j%2==0 else .907)
            for side in [-1,0,1]:
                edge=side*width*radius*serrated
                curve=.13*math.sin(t*math.pi)-.20*t*t
                pt=stem+direction*(t*length)+across*(edge+.028*length*math.sin(4*t+seed)*t)+normal*(length*curve-abs(edge)*(.20+.13*t))
                lv.append(B(pt-base))
                lu.append((.5+side*radius*serrated*.47, t))
                flex.append(B(normal*(t**1.4)*length*.085*math.sin(seed)+across*t*length*.035))
            if j:
                q=first+j*3
                lf.extend([(q-3,q-2,q+1,q),(q-2,q-1,q+2,q+1)])
    path=[Vector(v) for v in points]
    tube(path,[.027*(1-.90*j/(len(path)-1)) for j in range(len(path))])
    for j in range(1,len(path)):
        for k in range(3 if j>1 else 2):
            f=(k+.18+rng.random()*.41)/3
            start=path[j-1].lerp(path[j],f)
            tangent=(path[j]-path[j-1]).normalized()
            side=(-1)**(k+j)
            direction=(.52*tangent+Vector((rng.uniform(-.51,.5),rng.uniform(-.48,.65),side*rng.uniform(.24,1.)))).normalized()
            extent=rng.uniform(.28,.63)*spread
            twig=[start]
            for l in range(1,6):
                t=l/5
                twig.append(start+direction*extent*t+Vector((.04*math.sin(3*t),.085*math.sin(math.pi*t)-.085*t*t,0))+skyvec(.016))
            tube(twig,[.0041,.0034,.0026,.0021,.0015,.0008])
            for l in range(1,6):
                origin=twig[l]
                side_axis=direction.cross(Vector((0,1,0))).normalized()*(-1)**l
                stalk=(side_axis*rng.uniform(.048,.096)+direction*rng.uniform(.018,.045)+skyvec(.022))
                node=origin+stalk
                tube([origin,origin+stalk*.63+Vector((0,.008,0)),node],[.00115,.00082,.00058])
                leaf(node,stalk.normalized(),rng.uniform(.060,.109),rng.uniform(0,6.3))
                if l in [2,4]:
                    arm=origin-side_axis*.043+direction*.066+Vector((0,.017,0))
                    tube([origin,arm],[.0012,.00065])
                    leaf(arm,(arm-origin).normalized(),rng.uniform(.061,.094),rng.uniform(0,6.3))
    branch=mesh(name+'Wood',bv,bf,bark,bu)
    leaves=mesh(name+'Blades',lv,lf,leafmat,lu)
    for obj in [branch,leaves]:
        for p in obj.data.polygons:p.use_smooth=True
    leaves.shape_key_add(name='Basis')
    key=leaves.shape_key_add(name='Flutter')
    for k,delta in enumerate(flex):key.data[k].co+=delta
    branch.location=B(base)
    leaves.parent=branch
    return branch
make_spray('EastBirch',[(-4.86,.84,3.20),(-4.66,1.26,2.64),(-4.68,1.63,2.30),(-4.35,1.97,1.91),(-4.24,2.16,1.63),(-4.04,2.32,1.29),(-4.09,2.66,1.11)],.89)
make_spray('HighBirch',[(-5.22,3.72,2.81),(-5.02,3.42,2.01),(-4.73,3.26,1.25),(-4.66,3.10,.66),(-4.41,2.93,.23),(-4.27,2.92,-.24),(-4.22,3.03,-.67)],.88)
for img in bpy.data.images:
    if img.source=='FILE' and img.filepath:img.pack()
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(assets/'BirchOutside.blend'))
bpy.ops.export_scene.gltf(filepath=str(root/'native/atmosphere/birch.glb'),export_format='GLB',export_morph=True,export_yup=True)
