extends Node3D
# Hand-placed on safe water beside each existing chart berth, not in its approach center.
const BERTH_LIGHTS:=[
	[Vector2(-.42,6.17),Vector2(1.62,6.38)],
	[Vector2(-8.04,-2.84),Vector2(-7.97,-4.93)],
	[Vector2(-2.06,-4.58),Vector2(.08,-4.48)],
	[Vector2(8.40,-2.19),Vector2(8.34,.03)]
]

var nav
var gate:SubViewport
var boat:Node3D
var launch:Node3D
var water:=ShaderMaterial.new()
var camera:=Camera3D.new()
var light:=DirectionalLight3D.new()
var env:=Environment.new()
var lights:Array[StandardMaterial3D]=[]
var marker:=Node3D.new()
var flag:=StandardMaterial3D.new()
var mast:MeshInstance3D
var flags:Array[MeshInstance3D]=[]
var camera_target:=Vector3.ZERO
var zoom:=21.
var weather:=-1
var built_hull:Node3D
var aboard:=false
var helm_station:Node3D
var wheel:Node3D
var compass:Node3D
var lever:Node3D
var glance:=0.
var bridge_lamp:OmniLight3D
var lamp_on:=true
var bridge_repeater:Node3D
var bearing_label:Label3D
var range_guides:Node3D
var range_posts:Array[Node3D]=[]
var marked_berth:=-1

func fit_launch(paint:int) -> void:
	var kit=preload("res://boatyard/model.gd")
	if built_hull:
		kit.paint(built_hull,paint)
		return
	var original:Node3D=boat
	boat=Node3D.new()
	original.get_parent().add_child(boat)
	boat.transform=original.transform
	original.hide()
	built_hull=kit.launch(paint)
	boat.add_child(built_hull)

func setup(view:SubViewport,sim) -> void:
	nav=sim
	gate=view
	var port:=preload("res://harbour/harbour.glb").instantiate()
	add_child(port)
	boat=port.find_child("NightFerry",true,false)
	launch=port.find_child("TrafficLaunch",true,false)
	helm_station=preload("res://harbour/flying-bridge.glb").instantiate()
	add_child(helm_station)
	helm_station.hide()
	wheel=helm_station.find_child("ShipsWheel",true,false)
	compass=helm_station.find_child("CompassRose",true,false)
	lever=helm_station.find_child("EngineLever",true,false)
	bridge_finish()
	var material_cache:Dictionary={}
	for child in port.find_children("*","MeshInstance3D",true,false):
		for i in child.mesh.get_surface_count():
			var mat:StandardMaterial3D=child.get_active_material(i)
			if mat and mat.emission_enabled:
				if not material_cache.has(mat):
					var copy:StandardMaterial3D=mat.duplicate()
					material_cache[mat]=copy
					lights.append(copy)
				child.set_surface_override_material(i,material_cache[mat])
	add_child(camera)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.near=.08
	camera.far=94
	camera.current=true
	var world:=WorldEnvironment.new()
	add_child(world)
	world.environment=env
	env.background_mode=Environment.BG_COLOR
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	env.sky=Sky.new()
	var sky:=ProceduralSkyMaterial.new()
	sky.sky_top_color=Color("#8bafb7")
	sky.sky_horizon_color=Color("#d0d2b5")
	sky.ground_horizon_color=Color("#b0beaf")
	env.sky.sky_material=sky
	env.tonemap_mode=Environment.TONE_MAPPER_ACES
	env.tonemap_exposure=.78
	env.ssao_enabled=true
	env.ssao_radius=.63
	env.ssao_intensity=1.24
	env.ssr_enabled=true
	env.ssr_max_steps=32
	env.ssr_fade_in=.12
	env.glow_enabled=true
	env.glow_intensity=.35
	add_child(light)
	light.shadow_enabled=true
	light.directional_shadow_max_distance=55
	light.shadow_bias=.037
	light.light_angular_distance=.42
	light.position=Vector3(-12,18,13)
	light.look_at(Vector3.ZERO)
	var surface:=MeshInstance3D.new()
	var mesh:=PlaneMesh.new()
	mesh.size=Vector2(80,62)
	mesh.subdivide_width=78
	mesh.subdivide_depth=58
	surface.mesh=mesh
	surface.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.shader=preload("res://harbour/water.gdshader")
	surface.material_override=water
	add_child(surface)
	add_child(marker)
	flag.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	flag.albedo_color=Color("#f3c77a")
	for k in 18:
		var node:=MeshInstance3D.new()
		var shape:=BoxMesh.new()
		shape.size=Vector3(.14,.016,.045)
		node.mesh=shape
		node.material_override=flag
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		marker.add_child(node)
		var a:=k*TAU/18.
		node.position=Vector3(cos(a)*.90,.052,sin(a)*.90)
		node.rotation.y=-a+PI*.5
		flags.append(node)
	mast=MeshInstance3D.new()
	var tip:=PrismMesh.new()
	tip.size=Vector3(.25,.28,.11)
	mast.mesh=tip
	mast.material_override=flag
	marker.add_child(mast)
	mast.rotation.z=PI
	build_range_lights()
	set_weather(0)
	update(0.,true,true)

func bridge_finish() -> void:
	# Clone only materials used by this bridge; do not tune shared house surfaces.
	var copies:Dictionary={}
	for part:MeshInstance3D in helm_station.find_children("*","MeshInstance3D",true,false):
		for index in part.mesh.get_surface_count():
			var original:=part.get_active_material(index) as StandardMaterial3D
			if original==null:continue
			if not copies.has(original):
				var copy:StandardMaterial3D=original.duplicate()
				var title:=original.resource_name.to_lower()
				if "brass" in title:
					copy.roughness=.38
					copy.metallic=.67
					copy.normal_texture=preload("res://home/brushed-normal.png")
					copy.normal_enabled=true
					copy.normal_scale=.42
				elif "teak" in title:
					copy.roughness=.59
					copy.albedo_color=copy.albedo_color.lerp(Color("#643f29"),.16)
				elif "enamel" in title:
					copy.roughness=.42
					copy.metallic=.24
					copy.clearcoat_enabled=true
					copy.clearcoat=.21
				elif "bakelite" in title:copy.roughness=.46
				copies[original]=copy
			part.set_surface_override_material(index,copies[original])
	bridge_repeater=Node3D.new()
	helm_station.add_child(bridge_repeater)
	bridge_repeater.position=Vector3(-.104,.787,-.345)
	bridge_repeater.rotation.x=.46
	var frame_:=finish(Color("#63523d"),.42,.60)
	var face:=finish(Color("#1e2d29"),.63,.08)
	part_box(helm_station,Vector3(-.104,.768,-.349),Vector3(.159,.036,.095),frame_)
	part_box(bridge_repeater,Vector3.ZERO,Vector3(.181,.027,.116),frame_)
	part_box(bridge_repeater,Vector3(0.,.015,0.),Vector3(.169,.006,.107),face)
	var upper:=bridge_label("泊位方位",Vector3(0.,.020,-.034),.015,Color("#d0b189"))
	bearing_label=bridge_label("000°",Vector3(0.,.020,.003),.035,Color("#f4ceb1"))
	var hint:=bridge_label("艏向  /  相对",Vector3(0.,.020,.039),.010,Color("#9cafa3"))
	upper.outline_size=0
	hint.outline_size=0
	bridge_lamp=OmniLight3D.new()
	helm_station.add_child(bridge_lamp)
	bridge_lamp.position=Vector3(-.036,.906,-.219)
	bridge_lamp.light_color=Color("#ffd08f")
	bridge_lamp.omni_range=.73
	bridge_lamp.omni_attenuation=1.37
	bridge_lamp.light_energy=.33
	bridge_lamp.shadow_enabled=false

func finish(color_:Color,roughness_:float,metallic_:=0.) -> StandardMaterial3D:
	var material:=StandardMaterial3D.new()
	material.albedo_color=color_
	material.roughness=roughness_
	material.metallic=metallic_
	return material

func part_box(parent:Node3D,p:Vector3,sz:Vector3,mat:Material) -> void:
	var shape:=BoxMesh.new()
	shape.size=sz
	piece(parent,p,shape,mat)

func piece(parent:Node3D,p:Vector3,shape:Mesh,mat:Material) -> void:
	var m:=MeshInstance3D.new()
	m.mesh=shape
	m.material_override=mat
	m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	m.position=p

func cyl(parent:Node3D,p:Vector3,top:float,bottom:float,h:float,mat:Material) -> void:
	var cylinder:=CylinderMesh.new()
	cylinder.top_radius=top
	cylinder.bottom_radius=bottom
	cylinder.height=h
	cylinder.radial_segments=16
	piece(parent,p,cylinder,mat)

func bridge_label(value:String,at:Vector3,h:float,color_:Color) -> Label3D:
	var label_:=Label3D.new()
	label_.text=value
	label_.font_size=43
	label_.pixel_size=h/43.
	label_.outline_size=2
	label_.outline_modulate=Color("#15201d")
	label_.modulate=color_
	label_.rotation.x=-PI*.50
	bridge_repeater.add_child(label_)
	label_.position=at
	return label_

func build_range_lights() -> void:
	range_guides=Node3D.new()
	add_child(range_guides)
	var iron:=finish(Color("#425551"),.68,.20)
	var brass:=finish(Color("#b69763"),.38,.46)
	var glass:=finish(Color("#ecd7a0"),.31)
	glass.emission_enabled=true
	glass.emission=Color("#ffd885")
	glass.emission_energy_multiplier=1.10
	for i in 2:
		var post:=Node3D.new()
		range_guides.add_child(post)
		range_posts.append(post)
		var height:=.56 if i==0 else .84
		cyl(post,Vector3.UP*.056,.164,.195,.142,iron)
		cyl(post,Vector3.UP*(height*.50),.026,.048,height,iron)
		cyl(post,Vector3.UP*(height-.063),.065,.058,.036,brass)
		cyl(post,Vector3.UP*height,.052,.052,.091,glass)
		cyl(post,Vector3.UP*(height+.064),.022,.082,.040,iron)

func reposition_guides(destination:int) -> void:
	if marked_berth==destination:return
	marked_berth=destination
	for i in 2:
		var p:Vector2=BERTH_LIGHTS[destination][i]
		range_posts[i].position=Vector3(p.x,.018,p.y)
	water.set_shader_parameter("range_a",BERTH_LIGHTS[destination][0])
	water.set_shader_parameter("range_b",BERTH_LIGHTS[destination][1])

func set_weather(id:int) -> void:
	if weather==id:return
	weather=id
	env.background_color=[Color("#a3b5a8"),Color("#92aaad"),Color("#263b46")][id]
	var sky:=env.sky.sky_material as ProceduralSkyMaterial
	sky.sky_top_color=[Color("#568eaf"),Color("#738e9b"),Color("#16283d")][id]
	sky.sky_horizon_color=[Color("#e6dcc1"),Color("#b7c4b9"),Color("#626b77")][id]
	sky.ground_horizon_color=sky.sky_horizon_color
	sky.sky_curve=.25
	env.ambient_light_color=[Color("#d6d6bd"),Color("#bacdd3"),Color("#809faf")][id]
	env.ambient_light_energy=[.73,.66,.44][id]
	light.light_energy=[1.27,1.41,.56][id]
	light.light_color=[Color("#ffdb9a"),Color("#eeedcf"),Color("#b3c4ee")][id]
	water.set_shader_parameter("deep",[Color("#24585e"),Color("#255b6d"),Color("#173644")][id])
	water.set_shader_parameter("shoal",[Color("#508e84"),Color("#4a8493"),Color("#35575d")][id])
	water.set_shader_parameter("route_tint",[.38,.51,.71][id])
	for m in lights:m.emission_energy_multiplier=[.28,.26,2.40][id]
	env.fog_enabled=true
	env.fog_density=[.003,.006,.010][id]
	env.fog_light_color=[Color("#b8bfa9"),Color("#a3b9bc"),Color("#546074")][id]

func update(dt:float,overview:bool,snap:=false) -> void:
	set_weather(nav.route)
	var time:float=nav.time
	boat.position=Vector3(nav.pos.x,.047+.026*sin(time*2.7+nav.pos.y),nav.pos.y)
	boat.rotation=Vector3(.019*sin(time*1.83),-nav.heading,.025*sin(time*2.17)+nav.rudder*nav.velocity.length()*.025)
	launch.visible=nav.route>0
	launch.position=Vector3(nav.traffic_pos.x,.047+.022*sin(time*2.+3.),nav.traffic_pos.y)
	launch.rotation=Vector3(.019*sin(time),-nav.traffic_angle,.024*cos(time*2.))
	water.set_shader_parameter("sea_time",time)
	water.set_shader_parameter("ship",nav.pos)
	water.set_shader_parameter("bow",nav.direction())
	water.set_shader_parameter("speed",nav.velocity.length())
	var dest:Vector2=nav.berth(nav.destination())
	reposition_guides(nav.destination())
	range_guides.visible=not overview and not nav.finish
	water.set_shader_parameter("ranges_visible",range_guides.visible)
	for i in 2:
		range_posts[i].position.y=.022+.019*sin(time*2.2+float(i)*1.43)
	marker.position=Vector3(dest.x,0,dest.y)
	marker.visible=not nav.finish
	var pulse:=1.+.055*sin(time*3.)
	marker.scale=Vector3(pulse,1,pulse)
	mast.position.y=1.52+.12*sin(time*2.7)
	mast.position.x=.12
	mast.rotation.y=-.16*time
	helm_station.visible=aboard and not overview
	env.background_mode=Environment.BG_SKY if helm_station.visible else Environment.BG_COLOR
	bridge_lamp.visible=helm_station.visible and lamp_on
	if helm_station.visible:
		helm_station.transform=boat.transform
		var into:Vector2=dest-nav.pos
		var bearing:=atan2(into.x,-into.y)
		var relative:=roundi(rad_to_deg(angle_difference(nav.heading,bearing)))
		bearing_label.text=("%s %03d°"%["右" if relative>0 else "左",absi(relative)]) if absi(relative)>=2 else "正前 000°"
		bearing_label.modulate=Color("#f4d5a9") if lamp_on else Color("#879c97")
		wheel.rotation.z=-nav.rudder*1.61
		compass.rotation.y=nav.heading
		lever.rotation.x=-.36*nav.throttle
		var look:=float(Input.is_physical_key_pressed(KEY_E))-float(Input.is_physical_key_pressed(KEY_Q))
		glance=lerpf(glance,look*.93,1.-exp(-dt*7.5))
		camera.projection=Camera3D.PROJECTION_PERSPECTIVE
		camera.near=.012
		camera.fov=67.
		camera.transform=boat.transform*Transform3D(Basis(Vector3.UP,-glance)*Basis(Vector3.RIGHT,-.176),Vector3(.069,.915,.106))
		return
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.near=.08
	glance=0.
	var goal:=Vector3.ZERO if overview else Vector3(clampf(nav.pos.x*.75,-8.9,8.9),0.,clampf(nav.pos.y*.61,-3.8,4.))
	var next:=22.1 if overview else 13.3
	var f:=1. if snap else 1.-exp(-dt*3.5)
	camera_target=camera_target.lerp(goal,f)
	zoom=lerpf(zoom,next,f)
	camera.size=zoom
	camera.position=camera_target+Vector3(3.9,23.5,16.5)
	camera.look_at(camera_target)
