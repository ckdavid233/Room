"""Open the live room's static geometry in a packed, editable Cycles lighting scene."""
import bpy,sys,math,os
from pathlib import Path
from mathutils import Vector
root=Path(__file__).resolve().parents[1]
source=Path(os.environ['AFTERLIGHT_STUDY_GLB'])
art=root/'artwork'
bpy.ops.wm.read_factory_settings(use_empty=True);bpy.context.preferences.filepaths.save_version=0
bpy.ops.import_scene.gltf(filepath=str(source),import_pack_images=True)
scene=bpy.context.scene
room_model=bpy.data.objects.get('Afterlight Room 07')
categories={'room':'建筑与家具','interior_finish':'织物与室内木作','drapes':'窗帘与五金','venetian':'窗帘与五金','air':'窗帘与五金','canopy':'庭院与飞鸟','window_bird':'庭院与飞鸟','clockwork':'钟表与测光','desk_lamp':'钟表与测光','meter':'钟表与测光','recorder':'声响与通信','deck':'声响与通信','postbox':'声响与通信','atelier':'暗房与胶卷','rolls':'暗房与胶卷','slipway':'模型与船坞','station':'茶具与器皿','house':'客厅、厨房与浴室','room_props':'可移动物件','cushion':'床上织物'}
def collection(label):
    if label not in bpy.data.collections:
        result=bpy.data.collections.new(label);scene.collection.children.link(result)
    return bpy.data.collections[label]
def arrange(ob,where):
    if where not in ob.users_collection:where.objects.link(ob)
    for old in list(ob.users_collection):
        if old!=where:old.objects.unlink(ob)
if room_model:
    for parent in list(room_model.children):
        if parent.type in ('CAMERA','LIGHT'):continue
        target=collection(categories.get(parent.name,'室内陈设'))
        for item in [parent,*parent.children_recursive]:arrange(item,target)
def coord(v):return Vector((v[0],-v[2],v[1]))
def aim(obj,at):obj.rotation_euler=(Vector(at)-obj.location).to_track_quat('-Z','Y').to_euler()
lights=bpy.data.collections.new('采光与机位 • Lighting');scene.collection.children.link(lights)
def light(name,kind,where):
    data=bpy.data.lights.new(name,kind);ob=bpy.data.objects.new(name,data);lights.objects.link(ob);ob.location=where;return ob
def camera(name,where,target,lens):
    data=bpy.data.cameras.new(name);ob=bpy.data.objects.new(name,data);lights.objects.link(ob);ob.location=coord(where);aim(ob,coord(target));data.lens=lens;data.clip_start=.025;return ob
sun=next((o for o in scene.objects if o.type=='LIGHT' and o.data.type=='SUN'),None)
if sun is None:sun=light('Courtyard sunlight','SUN',Vector((0,0,3)))
sun.data.angle=math.radians(1.2)
world=bpy.data.worlds.new('同一片院落 • Courtyard light');world.use_nodes=True;scene.world=world
nodes=world.node_tree.nodes;links=world.node_tree.links;bg=nodes.get('Background')
tex=nodes.new('ShaderNodeTexEnvironment');tex.image=bpy.data.images.load(str(root/'native/surfaces/urban_courtyard_02.hdr'),check_existing=True);tex.image.pack()
mapping=nodes.new('ShaderNodeMapping');mapping.inputs['Rotation'].default_value[2]=math.radians(-125)
coordnode=nodes.new('ShaderNodeTexCoord');links.new(coordnode.outputs['Generated'],mapping.inputs['Vector']);links.new(mapping.outputs['Vector'],tex.inputs['Vector']);links.new(tex.outputs['Color'],bg.inputs['Color'])
night=nodes.new('ShaderNodeTexEnvironment');night.image=bpy.data.images.load(str(root/'native/surfaces/courtyard-night.jpg'),check_existing=True);night.image.pack()
twilight=nodes.new('ShaderNodeMixRGB');twilight.label='院落从日间过渡至夜间';twilight.blend_type='MIX'
links.new(mapping.outputs['Vector'],night.inputs['Vector']);links.new(tex.outputs['Color'],twilight.inputs[1]);links.new(night.outputs['Color'],twilight.inputs[2]);links.new(twilight.outputs[0],bg.inputs['Color'])
portal=light('窗洞补光 • Window bounce','AREA',coord((-3.225,1.72,-.07)));aim(portal,coord((.7,1.02,-.91)))
portal.data.shape='RECTANGLE';portal.data.size=2.72;portal.data.size_y=1.52;portal.data.color=(.82,.90,1.)
lamp=light('枕边灯 • Bedside bulb','POINT',coord((-2.56,.99,-2.4)));lamp.data.color=(1.,.60,.28);lamp.data.shadow_soft_size=.08
# In Cycles the arched glass can reflect rays from any camera.
w,h=.690,1.470
edge=[(-w*.5,-h*.5),(w*.5,-h*.5),(w*.5,h*.5-w*.5)]+[(w*.5*math.cos(i*math.pi/72),h*.5-w*.5+w*.5*math.sin(i*math.pi/72)) for i in range(1,73)]
verts=[(3.158,-1.70-u,1.40+v) for u,v in edge];mirror_mesh=bpy.data.meshes.new('Arched silver surface');mirror_mesh.from_pydata(verts,[],[tuple(range(len(verts)))]);mirror_mesh.update()
glass=bpy.data.objects.new('拱镜 • Silvered glass',mirror_mesh);collection('室内陈设').objects.link(glass)
silver=bpy.data.materials.new('镜面镀银');silver.use_nodes=True
principled=silver.node_tree.nodes.get('Principled BSDF');principled.inputs['Base Color'].default_value=(.86,.91,.88,1);principled.inputs['Metallic'].default_value=1.;principled.inputs['Roughness'].default_value=.054
mirror_mesh.materials.append(silver)
for f,title,where,energy,color,sky,fill,bulb in [
    (1,'07.12  晨光',(-5.3,3.20,-2.20),2.85,(1.,.81,.59),.51,58.,0.),
    (120,'15.46  午后',(-5.8,2.76,2.85),3.25,(1.,.80,.58),.63,88.,0.),
    (230,'18.24  日落',(-6.2,2.22,2.97),1.96,(1.,.54,.30),.27,33.,0.),
    (300,'21.08  夜灯',(-6,4.5,1),.027,(.45,.59,1.),.31,3.5,38.)]:
    scene.timeline_markers.new(title,frame=f)
    sun.location=coord(where);aim(sun,coord((.25,.94,-2.35)));sun.keyframe_insert('location',frame=f);sun.keyframe_insert('rotation_euler',frame=f)
    sun.data.energy=energy;sun.data.color=color;sun.data.keyframe_insert('energy',frame=f);sun.data.keyframe_insert('color',frame=f)
    bg.inputs['Strength'].default_value=sky;bg.inputs['Strength'].keyframe_insert('default_value',frame=f)
    twilight.inputs[0].default_value={1:0.,120:0.,230:.075,300:1.}[f];twilight.inputs[0].keyframe_insert('default_value',frame=f)
    portal.data.energy=fill;portal.data.keyframe_insert('energy',frame=f)
    lamp.data.energy=bulb;lamp.data.keyframe_insert('energy',frame=f)
camera('01　门口全景',(2.17,1.46,2.06),(-.56,1.02,-1.49),21.)
camera('02　布面与日照',(.48,1.22,-.47),(-1.32,.79,-2.10),35.)
camera('03　书桌与折臂灯',(.79,1.31,-.37),(1.99,1.19,-2.48),36.)
scene.camera=camera('04　院窗与客厅',(8.48,1.45,-1.05),(4.75,1.13,1.56),24.)
camera('05　清晨的厨房',(7.78,1.52,-1.80),(5.77,1.25,-4.65),24.)
camera('06　釉面与拉丝金属',(8.37,1.31,-4.19),(7.25,.99,-5.13),36.)
camera('07　洗漱间',(2.95,1.58,-3.65),(1.26,1.32,-4.90),21.)
camera('08　隔着玻璃看家',(6.35,1.50,4.56),(6.72,1.11,-.53),23.)
def practical(name,at,target,size,colour,watt):
    lamp=light(name,'AREA',coord(at))
    aim(lamp,coord(target));lamp.data.shape='RECTANGLE'
    lamp.data.size=size[0];lamp.data.size_y=size[1];lamp.data.color=colour
    for key,power in zip([1,120,230,300],watt):
        lamp.data.energy=power;lamp.data.keyframe_insert('energy',frame=key)
    return lamp
practical('窗光 · Loggia',(6.31,1.71,3.10),(6.31,1.1,-1.6),(4.1,1.68),(.85,.91,1.),(71,126,67,4))
practical('窗光 · Sink',(5.99,1.96,-5.49),(5.99,1.3,-3.5),(1.21,1.18),(.87,.93,1.),(51,69,33,2))
practical('落地灯 · Shade',(4.10,1.32,2.68),(4.10,.52,2.68),(.43,.43),(1.,.69,.40),(0,0,14,20))
practical('落地灯 · Uplight',(4.10,1.72,2.68),(4.10,2.7,2.68),(.30,.30),(1.,.73,.45),(0,0,10,16))
for x in [5.01,6.20]:
    practical('岛台吊灯 · Pendant',(x,1.99,-3.20),(x,.89,-3.20),(.35,.35),(1.,.80,.56),(0,0,17,27))
for x in [4.34,7.61]:
    practical('橱下工作灯 · Task',(x,1.754,-5.18),(x,.85,-5.18),(1.73,.06),(1.,.92,.8),(16,16,18,21))
practical('镜前灯 · Vanity',(1.91,2.095,-3.055),(1.91,1.2,-3.48),(.68,.076),(1.,.88,.70),(0,0,0,15))
scene.frame_end=300;scene.frame_set(120)
scene.render.engine='CYCLES';scene.cycles.samples=56;scene.cycles.use_denoising=True;scene.cycles.max_bounces=8
scene.render.resolution_x=1600;scene.render.resolution_y=934;scene.render.resolution_percentage=100
scene.view_settings.view_transform='AgX';scene.view_settings.exposure=.30
# Preserve room collections without duplicating thousands of instanced fasteners.
for area in bpy.context.screen.areas:
    if area.type=='VIEW_3D':
        area.spaces.active.region_3d.view_perspective='CAMERA'
        area.spaces.active.overlay.show_overlays=False
        area.spaces.active.shading.color_type='TEXTURE'
        area.spaces.active.shading.show_shadows=True
readme=bpy.data.texts.new('阅读 • Room 07')
readme.write('这是七号住宅的可编辑静态布光场景，包含卧室、客厅、开放厨房、浴室和阳台。数字键盘 0 查看主机位。时间线的四个书签控制太阳、院窗、落地灯、吊灯与工作灯。按 F12 进行 Cycles 渲染。电脑屏幕在这个布光场景中处于关屏状态，实时互动保存在 Godot 工程。\n')
# Large, fully embedded image assets make the project portable.
bpy.ops.file.pack_all()
file=art/'Home07.blend'
bpy.ops.wm.save_as_mainfile(filepath=str(file),compress=True)
print('STUDY MODEL',len([o for o in scene.objects if o.type=='MESH']),'mesh objects',len(bpy.data.materials),'materials',len(bpy.data.images),'images',file)
if os.environ.get('AFTERLIGHT_STUDY_PROOF'):
    scene.render.resolution_percentage=24;scene.cycles.samples=3;scene.cycles.max_bounces=4
    scene.render.filepath=os.environ['AFTERLIGHT_STUDY_PROOF'];bpy.ops.render.render(write_still=True)
