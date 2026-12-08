extends Node3D

const Memory = preload("res://world_state.gd")
const Interface = preload("res://interface.gd")
const Props = preload("res://room_props.gd")
const Terminal = preload("res://terminal.gd")
const START := Vector3(8.52,0.02,-1.28)
const OVERLOOK := Vector3(4.76,1.01,1.53)
const CUES := {"blinds":"百叶窗", "lamp":"床头灯", "bed":"床铺", "computer":"房内电脑", "chair":"书椅", "record":"黑胶唱机"}
const SUBJECTS := [Vector3(-1.12,.82,-2.10),Vector3(-3.02,1.71,-.08),Vector3(1.762,1.196,-2.47),Vector3(-2.58,.85,-2.4)]
var state=Memory.new()
var s:Dictionary
var room_model:Node3D
var meta:Dictionary
var world_env:=WorldEnvironment.new()
var env:=Environment.new()
var sun:=DirectionalLight3D.new()
var lamp:=OmniLight3D.new()
var sky_fill:=SpotLight3D.new()
var wall_fill:=OmniLight3D.new()
var day_sky:Texture2D
var night_sky:Texture2D
var finish=preload("res://interior_finish.gd").new()
var decor_colliders:Array=[]
var player:=CharacterBody3D.new()
var camera:=Camera3D.new()
var props=Props.new()
var hud=Interface.new()
var screen_view:=SubViewport.new()
var terminal=Terminal.new()
var pulse_range:Node
var screen:MeshInstance3D
var lamp_materials:Array=[]
var mixers:Dictionary={}
var poses:Dictionary={"bed":0.0,"blinds":0.0,"chair":0.0}
var goals:Dictionary={"bed":0.0,"blinds":0.0,"chair":0.0}
var chair_body:StaticBody3D
var record_pivot:Node3D
var ambient:=AudioStreamPlayer.new()
var music:=AudioStreamPlayer3D.new()
var sounds:Dictionary={}
var mode:="menu"
var return_mode:="menu"
var ready_for_play:=false
var entered:=false
var forest_visit=preload("res://forest/forest_visit.gd").new()
var traversal=preload("res://camera/traversal.gd").new()
var in_transition:=false
var action_body:CollisionObject3D
var action_id:=""
var prompt:=""
var yaw:=0.0
var pitch:=0.0
var head_height:=1.58
var lean:=Vector3.ZERO
var foot_distance:=0.0
var foot_phase:=0.0
var view_motion=preload("res://camera/locomotion.gd").new()
var foot_index:=0
var tick_hud:=0.0
var autosave:=0.0
var photo_count:=0
var camera_zoom:=58.0
var camera_lift:=0.0
var lens:=CameraAttributesPractical.new()
var shallow_focus:=false
var saving_photo:=false
var shutter_progress:=0.0
var film=preload("res://film.gd").new()
var field_camera=preload("res://camera/field35.gd").new()
var monitor_focus=preload("res://monitor_focus.gd").new()
var light_table=preload("res://camera/light_table.gd").new()
var pause_pose:=Transform3D.IDENTITY
var gpu_name:=""
var layer:CanvasLayer
var quality_in_use:=0
var room_probe:=ReflectionProbe.new()
var reflection_due:=-1.
var resolution_ceiling:=1.0
var finish_resolve=preload("res://home/temporal_resolve.gd").new()
var camera_stack:=Compositor.new()
var budget=preload("res://render_budget.gd").new()
var perf_report=preload("res://perf_report.gd").new()
var exhibited:Dictionary={}
var atelier=preload("res://archive/atelier.gd").new()
var linen=preload("res://linen_physics.gd").new()
var air=preload("res://atmosphere/air.gd").new()
var drapes=preload("res://atmosphere/drapes.gd").new()
var canopy=preload("res://atmosphere/canopy.gd").new()
var reading=preload("res://reading_chair.gd").new()
var bed_rest=preload("res://bed_rest.gd").new()
var hands=preload("res://hands/first_person.gd").new()
var tape=preload("res://soundroom/recorder.gd").new()
var deck=preload("res://turntable/deck.gd").new()
var tea=preload("res://tea/station.gd").new()
var post=preload("res://post/postbox.gd").new()
var mirror=preload("res://mirror/glass.gd").new()
var visitor=preload("res://atmosphere/window_bird.gd").new()
var latitude=preload("res://camera/latitude.gd").new()
var task_light=preload("res://lighting/desk_lamp.gd").new()
var clockwork=preload("res://clock/clockwork.gd").new()
var guide=preload("res://guide/handbook.gd").new()
var boatyard=preload("res://boatyard/slipway.gd").new()
var cushion=preload("res://bedding/cushion.gd").new()
var shade=preload("res://atmosphere/venetian.gd").new()
var rolls=preload("res://silver/rolls.gd").new()
var spotmeter=preload("res://home/spotmeter.gd").new()
var home=preload("res://home/house.gd").new()
var hand_grinder=preload("res://home/hand_grinder.gd").new()
var night_audit=preload("res://home/night_audit.gd").new()
var diy_corner=preload("res://home/diy_corner.gd").new()
var quiet_walk:=false
var capsule:CollisionShape3D
var head_check:=SphereShape3D.new()
const BEDROOM_SCENE := "res://assets/room.glb"
const HOUSE_SCENE := "res://home/house.glb"
var load_status:="正在准备房间…"
var load_failed:=false
var booting:=false
var splash_launch_override:="--sph-water" in OS.get_cmdline_user_args()


func _ready() -> void:
	state.restore()
	s=state.data
	gpu_name=RenderingServer.get_video_adapter_name()
	layer=CanvasLayer.new()
	add_child(layer)
	layer.add_child(hud)
	hud.room=self
	hud.chosen.connect(command)

	await boot_room()

func set_load_status(value:String) -> void:
	if load_status==value:return
	load_status=value
	hud.queue_redraw()

func boot_error(message:String) -> void:
	booting=false
	load_failed=true
	set_load_status(message+"   R 重试")
	push_error("AFTERLIGHT BOOT: "+message)
	if OS.get_cmdline_user_args().has("--startup-check"):get_tree().quit(1)

func load_room_scenes() -> Array:
	var paths:=[BEDROOM_SCENE,HOUSE_SCENE]
	for path:String in paths:
		var result:=ResourceLoader.load_threaded_request(path,"PackedScene",false)
		var prior:=ResourceLoader.load_threaded_get_status(path)
		if result!=OK and prior not in [ResourceLoader.THREAD_LOAD_IN_PROGRESS,ResourceLoader.THREAD_LOAD_LOADED]:return []
	var deadline:=Time.get_ticks_msec()+30000
	while Time.get_ticks_msec()<deadline:
		var done:=0
		var total:=0.0
		for path:String in paths:
			var progress:Array=[]
			var status:=ResourceLoader.load_threaded_get_status(path,progress)
			if status in [ResourceLoader.THREAD_LOAD_INVALID_RESOURCE,ResourceLoader.THREAD_LOAD_FAILED]:return []
			if status==ResourceLoader.THREAD_LOAD_LOADED:
				done+=1
				total+=1.0
			elif not progress.is_empty():
				total+=clampf(float(progress[0]),0.0,1.0)
		if done==paths.size():
			var rooms:Array=[]
			for path:String in paths:
				var resource:=ResourceLoader.load_threaded_get(path)
				if not resource is PackedScene:return []
				rooms.append(resource)
			return rooms
		set_load_status("正在读取场景… %d%%"%mini(94,roundi(total/paths.size()*94.)))
		await get_tree().process_frame
	return []

func boot_room() -> void:
	if booting or ready_for_play:return
	booting=true
	load_failed=false
	var boot_begin:=Time.get_ticks_msec()
	set_load_status("正在读取场景…")
	await get_tree().process_frame
	var rooms:Array=await load_room_scenes()
	if rooms.size()!=2:
		boot_error("房间资源未能载入。")
		return
	var resource_ms:=Time.get_ticks_msec()-boot_begin
	var manifest:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://assets/room_meta.json"))
	if not manifest is Dictionary:
		boot_error("房间数据不可读。")
		return
	meta=manifest
	set_load_status("正在布置卧室…")
	await get_tree().process_frame
	room_model=rooms[0].instantiate()
	add_child(room_model)
	add_child(finish)
	finish.setup(room_model,meta)
	decor_colliders=preload("res://dressing.gd").new().setup(room_model)
	preload("res://desk_dressing.gd").new().setup(room_model,meta)
	setup_camera()
	field_camera.setup(self)
	setup_animations()
	setup_lighting()
	setup_collisions()
	add_child(props)
	props.setup(s.props,player)
	props.impact.connect(func(kind:String,at:Vector3,speed:float):sfx(kind,at,clampf(-19.+speed*3.2,-16.,-4.)))
	for slot in s.prints:
		hang_print(int(slot),s.prints[slot])
	setup_computer()
	layer.add_child(monitor_focus)
	layer.move_child(monitor_focus,0)
	monitor_focus.setup(self)
	add_child(tape)
	tape.setup_bus()
	setup_sound()
	add_child(deck)
	deck.setup(self)
	add_child(atelier)
	atelier.setup(self)
	add_child(air)
	air.setup(self)
	add_child(drapes)
	drapes.setup(self)
	add_child(shade)
	shade.setup(self)
	add_child(canopy)
	canopy.setup(self)
	tape.setup(self)
	add_child(clockwork)
	clockwork.setup(self)
	apply_hour()
	set_lamp()
	for tag in ["bed","blinds","chair"]:
		var key:String="made" if tag=="bed" else tag
		poses[tag]=float(s[key])
		if tag=="blinds":poses[tag]=shade.amount
		goals[tag]=poses[tag]
		sample_animation(tag,poses[tag])
	add_child(linen)
	linen.setup(self)
	add_child(reading)
	reading.setup(self)
	add_child(bed_rest)
	bed_rest.setup(self)
	add_child(hands)
	hands.setup(self)
	add_child(tea)
	tea.setup(self)
	add_child(post)
	post.setup(self)
	set_load_status("正在布置客厅与厨房…")
	await get_tree().process_frame
	add_child(home)
	home.setup(self,rooms[1])
	add_child(forest_visit)
	forest_visit.setup(self)
	add_child(hand_grinder)
	hand_grinder.setup(self)
	add_child(diy_corner)
	diy_corner.setup(self)
	add_child(night_audit)
	night_audit.setup(self)
	set_load_status("正在检查门窗与照明…")
	await get_tree().process_frame
	add_child(spotmeter)
	spotmeter.setup(self)
	add_child(task_light)
	task_light.setup(self)
	add_child(boatyard)
	boatyard.setup(self)
	add_child(cushion)
	cushion.setup(self)
	add_child(rolls)
	rolls.setup(self)
	add_child(visitor)
	visitor.setup(self)
	add_child(mirror)
	mirror.setup(self)
	layer.add_child(guide)
	guide.setup(self)
	add_child(budget)
	budget.setup(self)
	add_child(perf_report)
	perf_report.setup(self)
	terminal.harbour.setup(terminal,self)
	terminal.optics.setup(self,terminal)
	light_table.room=self
	layer.add_child(light_table)
	layer.add_child(latitude)
	latitude.setup(self)
	setup_reflection()
	photo_count=state.photo_files().size()
	ready_for_play=true
	booting=false
	print("AFTERLIGHT BOOT | asset_ms=",resource_ms," total_ms=",Time.get_ticks_msec()-boot_begin)
	get_viewport().size_changed.connect(configure_quality)
	hud.queue_redraw()
	print("AFTERLIGHT READY | ",gpu_name," | ",render_label())
	print("AFTERLIGHT BUILD | ",hud.build_label)
	if OS.get_cmdline_user_args().has("--startup-check"):
		get_tree().quit()
	elif OS.get_cmdline_user_args().has("--qa") and not OS.get_cmdline_user_args().has("--study"):
		run_diagnostics.call_deferred()

func vec(value:Array) -> Vector3:
	return Vector3(value[0],value[1],value[2])

func setup_camera() -> void:
	add_child(player)
	player.position=START
	player.floor_snap_length=.12
	var shape:=CapsuleShape3D.new()
	shape.radius=.215
	shape.height=1.66
	var col:=CollisionShape3D.new()
	capsule=col
	head_check.radius=.209
	col.name="Capsule"
	col.position.y=.83
	col.shape=shape
	player.add_child(col)
	traversal.setup(self)
	add_child(camera)
	camera.near=.035
	camera.far=80
	camera.fov=64
	camera.current=true
	camera_stack.compositor_effects=[finish_resolve]
	camera.compositor=camera_stack
	camera.attributes=lens
	lens.dof_blur_amount=.10
	reset_overview()

func reset_overview() -> void:
	camera.position=START+Vector3(-.08,1.44,-.12)
	camera.fov=53
	camera.look_at(OVERLOOK+Vector3(-.10,.12,-.05))
	yaw=camera.rotation.y
	pitch=camera.rotation.x

func setup_animations() -> void:
	var original:=room_model.find_children("*","AnimationPlayer",true,false)
	if original.is_empty():
		push_error("Room animation library missing")
		return
	var source:AnimationPlayer=original[0]
	source.stop()
	for tag in goals:
		if not source.has_animation(tag):
			continue
		var ap:=AnimationPlayer.new()
		var lib:=AnimationLibrary.new()
		lib.add_animation(tag,source.get_animation(tag))
		source.get_parent().add_child(ap)
		ap.root_node=ap.get_path_to(source.get_node(source.root_node))
		ap.add_animation_library("",lib)
		ap.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		ap.play(tag)
		mixers[tag]=ap
	record_pivot=room_model.find_child(meta.recordPivot,true,false)

func sample_animation(tag:String, amount:float) -> void:
	if tag=="blinds" and shade.blades:
		shade.apply(amount)
		if clockwork.solar.room:clockwork.solar.fills()
		return
	if mixers.has(tag):
		var ap:AnimationPlayer=mixers[tag]
		ap.seek(amount,true,true)
	if tag=="chair" and chair_body:
		var a:Dictionary=meta.colliders[int(meta.chairColliderIndex)]
		var b:Dictionary=meta.chairColliderOpen
		chair_body.position.x=lerpf(a.x,b.x,amount)
		chair_body.position.z=lerpf(a.z,b.z,amount)
		chair_body.get_child(0).shape.size.x=lerpf(a.w,b.w,amount)
		chair_body.get_child(0).shape.size.z=lerpf(a.d,b.d,amount)

func setup_lighting() -> void:
	add_child(world_env)
	world_env.environment=env
	env.background_mode=Environment.BG_SKY
	env.sky=Sky.new()
	day_sky=load("res://surfaces/urban_courtyard_02.hdr") if ResourceLoader.exists("res://surfaces/urban_courtyard_02.hdr") else load("res://assets/autumn-park.hdr")
	night_sky=load("res://surfaces/courtyard-night.jpg") if ResourceLoader.exists("res://surfaces/courtyard-night.jpg") else day_sky
	env.sky.radiance_size=Sky.RADIANCE_SIZE_256
	env.tonemap_mode=Environment.TONE_MAPPER_AGX
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	env.ssao_enabled=true
	env.ssao_radius=.36
	env.ssao_intensity=1.35
	env.ssao_detail=.65
	env.ssao_light_affect=.38
	env.ssao_ao_channel_affect=.55
	env.volumetric_fog_density=.009
	env.volumetric_fog_length=10.0
	env.volumetric_fog_ambient_inject=.16
	env.volumetric_fog_gi_inject=.20
	env.volumetric_fog_albedo=Color("#c2b9a5")
	env.glow_enabled=true
	env.glow_intensity=.24
	env.glow_bloom=.045
	add_child(sun)
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=20
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.shadow_bias=.035
	sun.shadow_normal_bias=.38
	sun.light_angular_distance=.38
	add_child(lamp)
	lamp.position=vec(meta.lampPosition)
	lamp.light_color=Color("#ffbd83")
	lamp.omni_range=4.6
	lamp.omni_attenuation=1.8
	lamp.shadow_enabled=false
	# Broad diffuse sources approximate the window portal and first plaster bounce.
	# They keep shading legible between the two real-time ray samples.
	add_child(sky_fill)
	add_child(wall_fill)
	sky_fill.spot_range=10
	sky_fill.spot_attenuation=1.05
	sky_fill.spot_angle=81
	sky_fill.spot_angle_attenuation=.29
	sky_fill.light_specular=0
	sky_fill.shadow_enabled=true
	sky_fill.shadow_bias=.045
	sky_fill.position=Vector3(-3.12,1.83,-.1)
	sky_fill.look_at(Vector3(1.1,1.13,-.72))
	wall_fill.omni_range=8.5
	wall_fill.omni_attenuation=1.15
	wall_fill.light_specular=0
	wall_fill.shadow_enabled=true
	wall_fill.position=Vector3(1.27,2.30,.99)
	for entry in meta.lampEmissive:
		var node:MeshInstance3D=room_model.find_child(entry.mesh,true,false)
		if node:
			var m:StandardMaterial3D=node.get_active_material(0).duplicate()
			m.emission_enabled=true
			m.emission=Color(entry.color[0],entry.color[1],entry.color[2])
			node.set_surface_override_material(0,m)
			lamp_materials.append([m, entry.energy])
	configure_quality()

func configure_quality() -> void:
	quality_in_use=s.quality
	var rd:=RenderingServer.get_rendering_device()
	var rt_supported:bool=rd!=null and "rtgi_enabled" in env
	if rt_supported and rd.has_method("has_feature") and ClassDB.class_has_integer_constant("RenderingDevice","SUPPORTS_RAYTRACING_PIPELINE"):
		rt_supported=rd.call("has_feature",ClassDB.class_get_integer_constant("RenderingDevice","SUPPORTS_RAYTRACING_PIPELINE"))
	if not rt_supported:
		quality_in_use=0
	if "rtgi_enabled" in env:
		env.set("rtgi_quality_preset",0)
		env.set("rtgi_mode",1 if quality_in_use in [2,3] else 2)
		env.set("rtgi_samples_per_pixel",2 if quality_in_use==3 else 1)
		env.set("rtgi_ray_firefly_suppression",.94)
		env.set("rtgi_ray_max_radiance",18.)
		env.set("rtgi_energy",.84 if quality_in_use==3 else 1.)
		env.set("rtgi_analytic_light_sampling_enabled",true)
		env.set("rtgi_explicit_emissive_sampling_enabled",true)
		env.set("rtgi_max_bounces",4 if quality_in_use in [2,3] else 2)
		env.set("rtgi_resolution_scale",1.0 if quality_in_use in [2,3] else .81)
		env.set("rtgi_denoiser",8)
		env.set("rtgi_fpt_reference",quality_in_use==2)
		env.set("rtgi_enabled",quality_in_use>0)
	finish_resolve.enabled=quality_in_use==3
	finish_resolve.invalidate()
	env.ssil_enabled=quality_in_use==0
	env.volumetric_fog_enabled=quality_in_use>0
	var pixels:=get_window().size.x*get_window().size.y
	var budget_pixels:float={1:1960000.,2:1152000.,3:2250000.}.get(quality_in_use,1960000.)
	resolution_ceiling=minf(1.0,sqrt(budget_pixels/maxi(1,pixels))) if quality_in_use>0 else 1.0
	budget.configure()

func render_label() -> String:
	return ["Forward+ · 光栅","Vulkan RT · 混合光追","Vulkan RT · 路径追踪","Vulkan RT · 精致实时光追"][quality_in_use]

func setup_reflection() -> void:
	room_probe.name="InteriorReflection"
	room_probe.size=Vector3(6.48,3.09,5.68)
	room_probe.position=Vector3(0,1.49,0)
	room_probe.origin_offset=Vector3(.16,-.04,.31)
	room_probe.box_projection=true
	room_probe.enable_shadows=true
	room_probe.ambient_mode=ReflectionProbe.AMBIENT_DISABLED
	room_probe.intensity=.87
	room_probe.cull_mask&=~(1<<7)
	room_probe.update_mode=ReflectionProbe.UPDATE_ONCE
	add_child(room_probe)

func set_lamp() -> void:
	finish_resolve.invalidate()
	reflection_due=.42
	lamp.light_energy=2.1 if s.lamp else 0.0
	for entry in lamp_materials:
		entry[0].emission_energy_multiplier=entry[1] if s.lamp else .0

func apply_hour() -> void:
	finish_resolve.invalidate()
	reflection_due=.46
	var h:int=s.hour
	if clockwork.band(clockwork.minute)!=h:clockwork.set_minute(clockwork.HOURS[h])
	env.sky_rotation=Vector3(0,deg_to_rad(-125),0)
	clockwork.solar.sample(clockwork.minute)
	terminal.set_clock(clockwork.stamp)
	if ambient.is_inside_tree():
		var loop_id:String="night" if h==3 else "day"
		if ambient.stream!=sounds.get(loop_id):
			ambient.stream=sounds.get(loop_id)
			if ambient.stream and DisplayServer.get_name()!="headless":ambient.play()
	refresh_audio()

func update_fills() -> void:
	if clockwork.solar.room:clockwork.solar.fills()

func make_block(pos:Vector3,dimensions:Vector3,tag:String="") -> StaticBody3D:
	var body:=StaticBody3D.new()
	body.position=pos
	if tag!="":
		body.set_meta("action",tag)
	var c:=CollisionShape3D.new()
	var shape:=BoxShape3D.new()
	shape.size=dimensions
	c.shape=shape
	body.add_child(c)
	add_child(body)
	return body

func setup_collisions() -> void:
	var floor_body:=StaticBody3D.new()
	var surface:=WorldBoundaryShape3D.new()
	surface.plane=Plane(Vector3.UP,0.)
	var floor_shape:=CollisionShape3D.new()
	floor_shape.shape=surface
	floor_body.add_child(floor_shape)
	add_child(floor_body)
	make_block(Vector3(-3.27,1.51,0),Vector3(.14,3.12,5.8))
	for span in [Vector2(-2.8,-1.74),Vector2(-.55,2.8)]:
		make_block(Vector3(3.26,1.51,(span.x+span.y)*.5),Vector3(.12,3.12,span.y-span.x))
	make_block(Vector3(3.26,2.66,-1.145),Vector3(.12,.80,1.19))
	for z in [-2.87,2.87]:
		make_block(Vector3(0,1.51,z),Vector3(6.5,3.12,.14))
	var tags:=["record","bed","bed","lamp","computer","chair"] if meta.colliders.size()==6 else ["record","","bed","bed","lamp","computer","chair"]
	for i in meta.colliders.size():
		var b:Dictionary=meta.colliders[i]
		var tag:String=b.get("action",tags[i] if i<tags.size() else "")
		if tag=="computer":
			make_block(Vector3(b.x,.741,b.z),Vector3(b.w,.071,b.d),"computer")
			for dx in [-.809,.809]:
				for dz in [-.288,.288]:
					make_block(Vector3(b.x+dx,.36,b.z+dz),Vector3(.070,.72,.070),"computer")
			continue
		if tag=="bed" and b.bottom==0:
			make_block(Vector3(b.x,.458,b.z),Vector3(b.w,.52,b.d),"bed")
			for dx in [-.84,.84]:
				for dz in [-.94,.94]:
					make_block(Vector3(b.x+dx,.10,b.z+dz),Vector3(.10,.20,.10),"bed")
			continue
		if tag=="record":
			make_block(Vector3(b.x,.445,b.z),Vector3(.45,.55,1.31),"record")
			make_block(Vector3(b.x,.79,b.z-.246),Vector3(.39,.14,.51),"record")
			make_block(Vector3(b.x,.887,b.z+.295),Vector3(.191,.307,.22),"record")
			# The deck can be selected above its controls while loose items
			# still come to rest on the real shelf and speaker shapes.
			var zone:=Area3D.new()
			zone.position=Vector3(b.x,.88,b.z)
			zone.set_meta("action","record")
			var pick:=BoxShape3D.new()
			pick.size=Vector3(.398,.29,1.20)
			props.collision(zone,pick,Vector3.ZERO)
			add_child(zone)
			continue
		var rb:=make_block(Vector3(b.x,(b.top+b.bottom)*.5,b.z),Vector3(b.w,b.top-b.bottom,b.d),tag)
		if i==int(meta.chairColliderIndex):
			chair_body=rb
	for b in decor_colliders:
		make_block(Vector3(b.x,(b.top+b.bottom)*.5,b.z),Vector3(b.w,b.top-b.bottom,b.d),b.get("action",""))
	make_block(Vector3(-3.05,.405,-.75),Vector3(.16,.48,1.35))
	var win:Dictionary=meta.blindPickBox
	make_block(Vector3(win.x,(win.bottom+win.top)/2,win.z),Vector3(win.w,win.top-win.bottom,win.d),"blinds")
	make_block(vec(meta.screenView.lookAt),Vector3(.90,.51,.045),"computer")
	make_block(vec(meta.lampPosition),Vector3(.32,.43,.31),"lamp")

func setup_computer() -> void:
	add_child(screen_view)
	screen_view.size=monitor_focus.IDLE_PIXELS
	screen_view.size_2d_override=monitor_focus.LOGICAL_CANVAS
	screen_view.size_2d_override_stretch=true
	screen_view.disable_3d=true
	screen_view.render_target_update_mode=SubViewport.UPDATE_ONCE
	terminal.size=Vector2(monitor_focus.LOGICAL_CANVAS)
	screen_view.add_child(terminal)
	screen=room_model.find_child(meta.screen,true,false)
	var m:=StandardMaterial3D.new()
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture=screen_view.get_texture()
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR
	m.uv1_scale=Vector3(1,-1,1)
	m.uv1_offset=Vector3(0,1,0)
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	screen.material_override=m
	terminal.night_audit_requested.connect(night_audit.open)
	terminal.pulse_range_requested.connect(launch_pulse_range)
	terminal.solved.connect(func():
		s.terminal_solved=true
		sfx("confirm")
		hud.tell("《余光》三关已接通 · 已存入房间进度")
		save_game())

func setup_sound() -> void:
	sounds["harbour_horn"]=preload("res://audio/harbour_horn.wav")
	sounds["curtain"]=preload("res://audio/curtain.wav")
	sounds["stylus"]=preload("res://audio/stylus.wav")
	sounds["breath"]=preload("res://audio/breath.wav")
	for floor_type in ["stone","deck"]:
		for i in range(1,5):
			var name_:String="step_%s_%d"%[floor_type,i]
			sounds[name_]=load("res://home/"+name_+".ogg")
	sounds["flush"]=preload("res://home/flush.ogg")
	sounds["cushion"]=preload("res://bedding/pillow-fluff.ogg")
	for id in ["day","night","vinyl","ferry_side_b","step_1","step_2","step_3","step_4","wool_1","wool_2","wool_3","ceramic","brass_hit","book_hit","switch","blinds","wood","linen","shutter","confirm","drawer","dial","clock","water","tongs","peg","ferry","paper","tea_sip","tea_leaves"]:
		var looping:bool=id in ["day","night","vinyl","ferry_side_b"]
		var path:String="res://audio/"+id+(".ogg" if looping else ".wav")
		if ResourceLoader.exists(path):
			var stream:AudioStream=load(path)
			if looping:stream.loop=true
			sounds[id]=stream
	add_child(ambient)
	add_child(music)
	ambient.bus="Room"
	music.bus="Room"
	music.position=Vector3(2.89,.96,.44)
	music.unit_size=1.7
	music.max_distance=12
	music.volume_db=-5
	music.stream=sounds.get("vinyl" if int(s.record_side)==0 else "ferry_side_b")
	var room_sound:=preload("res://audio/record_transmission.gd").new()
	room_sound.attach(self,music)
	add_child(room_sound)
	if s.vinyl and music.stream and DisplayServer.get_name()!="headless":music.play()

func refresh_audio() -> void:
	AudioServer.set_bus_mute(0,not s.sound)
	ambient.volume_db=(-19.0 if s.blinds else -13.0)+air.vent*4.-air.rainfall*7.-drapes.absorption()*2.7

func sfx(id:String, at:Variant=null,volume:=0.) -> void:
	if not sounds.has(id):return
	tape.event(id,at)
	var output
	if at is Vector3:
		output=AudioStreamPlayer3D.new()
		output.position=at
		output.unit_size=1.7
	else:
		output=AudioStreamPlayer.new()
	output.stream=sounds[id]
	output.bus="Room"
	output.volume_db=volume if volume!=0 else (-6 if id.begins_with("step") or id.begins_with("wool") else -3)
	add_child(output)
	output.finished.connect(output.queue_free)
	output.play()

func save_game() -> void:
	if not ready_for_play or mode=="night_audit":return
	var save_begin:=Time.get_ticks_usec() if perf_report.active else 0
	clockwork.remember()
	if boatyard.active:boatyard.remember()
	deck.remember()
	hud.remember_ritual()
	s.props=props.snapshot()
	home.cold_storage.persist_carry(s.props)
	if entered:
		s.pose=forest_visit.pose()
	if not state.store():
		hud.tell("存档写入失败，请检查磁盘空间")
	if save_begin>0:perf_report.note_save(float(Time.get_ticks_usec()-save_begin)*.001)

func _notification(what:int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and ready_for_play and not in_transition:
		var station= {"film_tank":rolls,"clockwork":clockwork,"mirror":mirror,"boatyard":boatyard,"turntable":deck,"task_light":task_light,"bird_notes":visitor}.get(mode)
		if station and not (station==rolls and rolls.publishing):
			station.close()
			set_mode("menu")
			save_game()
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and ready_for_play and bed_rest.active:
		bed_rest.leave(true)
		set_mode("menu")
		save_game()
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and ready_for_play and mode=="tea":
		tea.close()
		set_mode("menu")
		save_game()
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and ready_for_play and home.seated:
		home.stand()
		set_mode("menu")
	if what==NOTIFICATION_WM_CLOSE_REQUEST:
		if ready_for_play:tape.shutdown()
		if ready_for_play and terminal.harbour.active:terminal.harbour.leave()
		if ready_for_play and mode=="lab":atelier.lab.persist()
		save_game()
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and ready_for_play and mode in ["lab","inspect","ferry_notes"]:
		if mode=="lab":atelier.lab.close()
		elif mode=="inspect":atelier.inspection.close()
		else:atelier.sheets.close()
		set_mode("menu")
		save_game()
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and ready_for_play and mode=="seat" and not in_transition:
		reading.stand()
		set_mode("menu")
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and ready_for_play and not in_transition and mode in ["play","photo","computer"]:
		if mode=="computer":leave_computer()
		set_mode("menu")
		save_game()

func set_mode(value:String) -> void:
	if spotmeter.active and value not in ["play","photo"]:spotmeter.stop()
	if home.room:home.household.coffee.release()
	if cushion.body:cushion.release_hold()
	if task_light.grab:task_light.release()
	if shade.grabbed:shade.release()
	if drapes.grabbed>=0:drapes.release()
	if tape.is_recording and value in ["sleep","menu"]:tape.finish()
	if linen.grabbed>=0:linen.release(false)
	var was_photo:=mode=="photo"
	mode=value
	if mode!="play":traversal.cancel()
	monitor_focus.sync_mode(mode)
	view_motion.reset()
	finish_resolve.invalidate()
	if was_photo or mode=="photo":
		configure_quality()
		if mode=="photo":field_camera.enter()
		else:
			field_camera.leave()
			camera_lift=0
			camera.fov=64
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED if mode in ["play","photo","seat","bedrest","home_sofa"] else Input.MOUSE_MODE_VISIBLE
	if mode not in ["play","photo"]:
		if mode!="guide":props.release()
		elif props.held:props.held.sleeping=true
		player.velocity=Vector3.ZERO
	action_id=""
	prompt=""
	hud.queue_redraw()

func start_play() -> void:
	if not entered:
		entered=true
		if s.pose.size()==3 and s.pose[0] is Vector3 and s.pose[0].is_finite():
			var saved_pos:Vector3=s.pose[0]
			if home.walkable(saved_pos,.16) and saved_pos.y>=-.04 and saved_pos.y<1.44:
				player.position=saved_pos
				yaw=s.pose[1]
				pitch=s.pose[2]
			elif home.courtyard and saved_pos.x>9.30 and saved_pos.x<24.0:
				player.position=home.courtyard.INSIDE_SAFE
		if post.complete():hud.tell("第 %d 天　%s　/　门边留着远灯岛寄来的折页。"%[s.day,clockwork.stamp])
		elif post.pending():hud.tell("回信已经寄出。睡醒后再听信篮里的动静。")
		elif home.PLAN.BED.has_point(Vector2(player.position.x,player.position.z)):
			hud.tell("从卧室的木移门可去客厅。门外木架有浇水壶；按 F1 看全屋平面。")
		else:hud.tell("客厅玻璃门通阳台，厨房西侧移门通浴室；按 F1 看全屋平面。")
	set_mode("play")
	camera.fov=64
	follow_player(0.15)

func open_panel(which:String) -> void:
	return_mode="play" if mode in ["photo","play"] else "menu"
	if which=="settings":hud.settings_group=""
	set_mode(which)
	if which=="journal":
		hud.album_page=0
		load_album()

func simulated_plate_spray() -> bool:
	return splash_launch_override or bool(s.water_splash)

func command(which:String) -> void:
	if in_transition or not ready_for_play:return
	if which.begins_with("settings_group_"):
		var group:=which.trim_prefix("settings_group_")
		if mode=="settings" and group in ["display","controls","world"]:
			hud.settings_group="" if hud.settings_group==group else group
	elif which.begins_with("quality_"):
		s.quality=int(which.get_slice("_",1))
		configure_quality()
		save_game()
	elif which.begins_with("sleep_") and which!="sleep_alarm":
		sleep_to(int(which.get_slice("_",1)))
	elif which.begins_with("forecast_"):
		s.forecast=clampi(int(which.get_slice("_",1)),0,2)
		save_game()
	elif which.begins_with("image_"):
		var i:=int(which.get_slice("_",1))
		if i>=0 and i<hud.album.size():light_table.open(hud.album[i].file)
	else:
		match which:
			"lie":
				if bed_rest.active:set_mode("bedrest")
				else:bed_rest.get_in()
			"play":start_play()
			"guide":guide.open()
			"ferry_notes":atelier.sheets.open(true)
			"letters":post.visit(true)
			"settings","journal":open_panel(which)
			"back":
				if return_mode=="bedrest" and bed_rest.active:set_mode("bedrest")
				elif return_mode=="play":start_play()
				else:set_mode("menu")
			"sound":
				s.sound=not s.sound
				refresh_audio()
				save_game()
			"time_speed":clockwork.cycle_speed()
			"upscaler":
				s.temporal=not s.temporal
				configure_quality()
				save_game()
			"sleep_alarm":
				if clockwork.data.armed:sleep_to(clockwork.band(clockwork.alarm_at),clockwork.alarm_at)
			"hand":
				s.hand=not s.hand
				save_game()
			"head_motion":
				s.head_motion=(int(s.head_motion)+1)%3
				save_game()
			"water_splash":
				s.water_splash=not simulated_plate_spray()
				splash_launch_override=false
				home.kitchen.refresh()
				save_game()
			"rocketbox_avatar":
				s.rocketbox_avatar=not s.rocketbox_avatar
				save_game()
			"mirror_detail":
				s.mirror_detail=(int(s.mirror_detail)+1)%3
				mirror.last_resize=.5
				save_game()
			"sensitivity":
				s.sensitivity=(int(s.sensitivity)+1)%3
				save_game()
			"fullscreen":
				var w:=get_window()
				w.mode=Window.MODE_WINDOWED if w.mode==Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
			"quit":
				tape.shutdown()
				save_game()
				get_tree().quit()
			"folder":OS.shell_open(ProjectSettings.globalize_path(state.photo_dir))
			"prev","next":
				hud.album_page+=1 if which=="next" else -1
				load_album()
			"leave_pc":leave_computer()
			"focus_pc":monitor_focus.enable(not monitor_focus.focused)
	hud.queue_redraw()

func _unhandled_input(event:InputEvent) -> void:
	if not ready_for_play:
		if load_failed and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_R:
			boot_room.call_deferred()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_F3 and event.shift_pressed:
		perf_report.request()
		return
	if mode=="night_audit":
		night_audit.handle(event)
		return
	if mode=="pulse_range" and is_instance_valid(pulse_range):
		pulse_range.input_event(event)
		get_viewport().set_input_as_handled()
		return
	if forest_visit.notebook_open():
		forest_visit.control(event)
		return
	if in_transition:return
	if traversal.mantling() and not event is InputEventMouseMotion:
		if event is InputEventKey and event.pressed and event.physical_keycode==KEY_ESCAPE:traversal.cancel()
		return
	if mode=="play" and event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode==KEY_SPACE or event.keycode==KEY_SPACE):
		traversal.queue_jump()
		return
	if forest_visit.control(event):return
	if diy_corner.handle_input(event):return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_F3:
		budget.toggle()
		return
	if mode in ["play","photo"] and event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode==KEY_F4:
			spotmeter.toggle(event.shift_pressed)
			return
		if spotmeter.active and event.physical_keycode in [KEY_1,KEY_2]:
			var slot:="A" if event.physical_keycode==KEY_1 else "B"
			home.household.ledger.recall(slot)
			hud.tell(home.household.ledger.reply)
			finish_resolve.invalidate()
			return
	if mode=="guide":
		guide.input(event)
		return
	if mode in ["menu","play","journal"] and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_F1:
		guide.open()
		return
	if mode=="post_read":
		post.reader.input(event)
		return
	if mode=="post_folio":
		post.sheet.input(event)
		return
	if mode=="post_insert":
		post.input(event)
		return
	if mode=="computer" and terminal.optics.active and not terminal.optics.drag.is_empty():
		if event is InputEventMouseMotion:
			terminal.optics.motion(monitor_uv(event.position)*terminal.CANVAS)
			return
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
			terminal.optics.release()
			return
	if mode=="turntable":
		deck.input(event)
		return
	if mode=="mirror":
		mirror.input(event)
		return
	if mode=="task_light":
		task_light.input(event)
		return
	if mode=="clockwork":
		clockwork.input(event)
		return
	if mode=="boatyard":
		boatyard.input(event)
		return
	if mode=="film_tank":
		rolls.input(event)
		return
	if mode=="bird_notes":
		visitor.input(event)
		return
	if mode=="latitude":
		latitude.input(event)
		return
	if mode=="home_sofa":
		home.seat_input(event)
		return
	if mode=="bedrest":
		bed_rest.input(event)
		return
	if mode=="seat":
		reading.input(event)
		return
	if mode=="play":
		if event is InputEventMouseMotion and hand_grinder.drag(event.relative):return
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
			if hand_grinder.pointer(event.pressed):return
			if not event.pressed and home.household.coffee.pouring:home.household.coffee.release();return
			if event.pressed and action_id=="home_filter" and home.household.coffee.start_pour():return
		if cushion.input(event):return
		if task_light.input(event):return
		if shade.input(event):return
		if drapes.input(event):return
		if props.held and event is InputEventMouseButton:
			if event.button_index==MOUSE_BUTTON_RIGHT:
				props.orienting=event.pressed
				return
			if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
				props.distance=clampf(props.distance+(.065 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -.065),.40,1.17)
				return
		if props.held and props.orienting and event is InputEventMouseMotion:
			props.rotate_hand(event.relative,camera)
			return
		if event is InputEventMouseMotion and linen.grabbed>=0:
			linen.drag(event.relative)
			return
		if event is InputEventMouseButton:
			if event.button_index==MOUSE_BUTTON_LEFT:
				if not event.pressed and linen.grabbed>=0:linen.release();return
				if event.pressed and linen.pinch():return
			elif event.pressed and linen.grabbed>=0 and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
				linen.depth(1. if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1.)
				return
		if event is InputEventKey and event.physical_keycode==KEY_G and not event.echo:
			if event.pressed:linen.pinch()
			else:linen.release()
			return
	if event is InputEventMouseMotion and mode in ["play","photo"]:
		var sensitivity:float=[.00125,.0020,.0031][int(s.sensitivity)]
		yaw-=event.relative.x*sensitivity
		pitch=clampf(pitch-event.relative.y*sensitivity,-1.39,1.39)
		camera.rotation=Vector3(pitch,yaw,0)
	if event is InputEventMouseButton and event.pressed:
		if mode=="photo" and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			field_camera.zoom(1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1,event.shift_pressed)
		if mode=="photo" and event.button_index==MOUSE_BUTTON_MIDDLE:field_camera.focus_lock()
		if mode=="computer" and event.button_index==MOUSE_BUTTON_LEFT:
			click_screen(event.position)
	if not event is InputEventKey or not event.pressed or event.echo:return
	var key:int=event.physical_keycode if event.physical_keycode!=0 else event.keycode
	if key==KEY_F11:
		command("fullscreen")
		return
	if mode=="computer":
		if key==KEY_ESCAPE:leave_computer()
		elif key==KEY_F2:monitor_focus.enable(not monitor_focus.focused)
		else:terminal.key(key)
		return
	if key==KEY_ESCAPE:
		if mode=="harbour_ticket":
			terminal.harbour.ticket.close()
			return
		if mode=="menu":start_play()
		elif mode=="photo":toggle_camera()
		elif mode=="play":
			set_mode("menu")
			save_game()
		else:command("back")
		return
	if mode=="menu" and key in [KEY_ENTER,KEY_KP_ENTER]:
		start_play()
	if mode=="journal" and key==KEY_J:
		command("back")
		return
	if mode not in ["play","photo"]:return
	if mode=="photo" and rolls.film_keys(key):return
	if mode=="photo" and field_camera.action(key):return
	match key:
		KEY_H:
			if mode=="play":
				quiet_walk=not quiet_walk
				hud.queue_redraw()
		KEY_V:tape.toggle()
		KEY_T:
			if mode=="play" and home.household.dine():return
			if mode=="play" and props.held==tea.cup:tea.seat_with_cup()
			elif mode=="play" and action_id=="record":deck.open()
			elif mode=="play" and action_id=="bird_feeder":visitor.open_notes()
			elif mode=="play" and action_id in ["task_lamp","light_meter"]:task_light.open()
		KEY_E:
			if mode=="play":interact()
		KEY_R:
			if mode=="play" and props.held and home.household.held_use():return
			elif mode=="play" and action_id.begins_with("home_"):home.use(action_id,true)
			elif mode=="play" and props.held==tea.cup:tea.drink()
			elif mode=="play" and action_id=="bed":
				open_panel("rest")
			elif mode=="play" and action_id in ["blinds","transom","bird_feeder"]:air.toggle_vent()
			elif mode=="play" and action_id=="record":flip_record()
			elif mode=="play" and action_id=="clockwork" and clockwork.ringing>0.:clockwork.snooze()
			elif mode=="play" and props.held==props.loose.get("靛蓝速写本") and props.held!=null:
				atelier.enter_inspection(2)
		KEY_J:open_panel("journal")
		KEY_P:toggle_camera()
		KEY_F:
			if mode=="photo":take_photo()
			elif props.held:
				if home.radio_repair.attach_knob():return
				if home.herbs.use_held():return
				if home.household.put_in_sink() or home.household.oven.deposit():return
				if home.cold_storage.return_held():return
				if props.held==tea.cup and tea.return_cup():return
				var placed:RigidBody3D=props.held
				if props.place_on_surface(camera):
					home.cold_storage.remember_placed(placed)
					save_game()
				else:hud.tell("把准星落在近处有空间的平面上。")

func toggle_camera() -> void:
	props.release()
	if mode=="photo":
		set_mode("play")
		camera.fov=64
	else:
		set_mode("photo")

func ray(from:Vector3,to:Vector3,select_areas:=false) -> Dictionary:
	var query:=PhysicsRayQueryParameters3D.create(from,to)
	query.exclude=[player.get_rid()]
	query.collide_with_areas=select_areas
	return get_world_3d().direct_space_state.intersect_ray(query)

func update_target() -> void:
	if shade.grabbed:
		action_id="blind_chain"
		prompt="上下牵动珠链   /   松手锁定高度   /   滚轮旋转叶片"
		return
	if task_light.grab:
		action_id="task_lamp"
		prompt="拖动灯臂    /    Shift 横拖转向    /    滚轮调整灯罩"
		return
	if drapes.grabbed>=0:
		action_id="curtain"
		prompt="沿轨道拖动布帘    /    松手停在这里"
		return
	if linen.grabbed>=0:
		action_id="linen"
		prompt="往床头拉    /    滚轮前后    /    到位后松手" if linen.align_side>=0 else "移动鼠标牵引布面    /    滚轮前后    /    松手落下"
		return
	if props.held:
		action_id="held"
		prompt="E   放下"+str(props.held.name)+"    /    F   放稳    /    右键转动"
		if props.held==props.loose.get("靛蓝速写本"):prompt+="    /    R   翻看速写本"
		if props.held==tea.cup:prompt+="    /    R   啜饮    /    T   皮椅就座"
		var household_prompt:String=home.household.held_hint()
		if household_prompt!="":prompt=household_prompt
		if home.herbs.holding():prompt=home.herbs.held_hint()
		if home.radio_repair.holding():prompt=home.radio_repair.held_hint()
		if props.held==cushion.body:prompt="E  放手    /    F  摆好    /    按住 G 揉松    /    按住左键后松开抛出"
		if forest_visit.entry_with_held():prompt="林溪小径  ·  E 放下手里的东西，再按 E 出发"
		return
	var r:=ray(camera.position,camera.position-camera.global_basis.z*2.5,true)
	action_body=r.get("collider")
	action_id=action_body.get_meta("action","") if action_body else ""
	match action_id:
		"home_forest_trail":prompt="E   沿小径前往林溪"
		"forest_exit","forest_cabin_door","forest_cabin_book","forest_cabin_lamp":prompt=forest_visit.prompt(action_id)
		"curtain":prompt="E   开合这幅布帘    /    按住左键沿轨道拖动"
		"task_lamp":prompt="E   灯开关    /    按住左键拉动灯臂    /    T   布光与测光"
		"blind_chain":prompt="按住左键牵珠链    /    滚轮调叶片角度"
		"light_meter":prompt="E   使用灰卡与反射式测光表"
		"film_tank":prompt="E   使用银盐冲洗罐与接触印样"
		"bird_feeder":prompt="E   添粟米    /    T   看窗边观察簿    /    R   开合上悬窗"
		"clockwork":prompt="E   停铃    /    R   五分钟后再响" if clockwork.ringing>0. else "E   查看时间与拨动闹针"
		"boatyard":prompt="E   取下青鳞号模型，在滑台上装配"
		"postbox":prompt=post.prompt()
		"mirror":prompt="E   走近穿衣镜"
		"home_hand_grinder":prompt=hand_grinder.prompt()
		"bed":prompt=("E  掀开被子  /  按住左键牵被角  /  R  休息" if s.made else "E  快速铺床  /  按住左键拉齐床头两角  /  R  休息")
		"lamp":prompt="E   "+("关灯" if s.lamp else "打开床头灯")
		"blinds":prompt="E   "+("升起百叶" if s.blinds else "放下百叶")+"     /     R   "+("关上悬窗" if s.vent else "打开悬窗")
		"transom":prompt="E   "+("关上通风窗" if s.vent else "打开通风窗")
		"chair":prompt="E   "+("推回椅子" if s.chair else "拉开椅子")
		"record":prompt="E   "+("暂停唱片" if s.vinyl else "播放黑胶")+"    /    T   操作唱机    /    R   翻面"
		"lounge":prompt="E   坐进皮椅"
		"tea":prompt="E   到窗边泡茶"
		"harbour_ticket":prompt="E   取下航次船票"
		"recorder":prompt="E   放回随身录音机" if s.recorder else "E   拿起随身录音机"
		"computer":prompt="E   使用电脑"
		"prop":prompt="E   拿起"+str(action_body.name)
		_:prompt=home.prompt(action_id) if action_id.begins_with("home_") else atelier.prompt(action_id)
	if action_id.is_empty() and prompt.is_empty():prompt=traversal.hint()

func interact() -> void:
	update_target()
	if action_id.is_empty() and traversal.queue_mantle():return
	if action_id=="home_forest_trail":
		forest_visit.enter()
		return
	if home.herbs.push_glass():return
	if action_id==hand_grinder.ACTION:
		hand_grinder.use()
		return
	if action_id.begins_with("home_"):
		var key:=action_id.trim_prefix("home_")
		if key not in home.HINGES and not key.begins_with("light_"):
			var reach:=ray(camera.position,camera.position-camera.global_basis.z*2.5,true)
			if not reach.is_empty():hands.touch(reach.position,"dial")
		home.use(action_id)
		return
	if action_id in ["lamp","blinds","transom","archive_drawer","record"]:
		var tap:=ray(camera.position,camera.position-camera.global_basis.z*2.5,true)
		if not tap.is_empty():hands.touch(tap.position,"dial")
	match action_id:
		"curtain":drapes.toggle(int(action_body.get_meta("panel")))
		"task_lamp":task_light.adjust("on")
		"light_meter":task_light.open()
		"film_tank":rolls.open()
		"bird_feeder":visitor.stock()
		"clockwork":clockwork.open()
		"boatyard":boatyard.open()
		"postbox":post.visit()
		"mirror":mirror.open()
		"held":
			props.release()
			sfx("wood")
		"prop":props.take(action_body)
		"bed","blinds","chair":
			var key: String="made" if action_id=="bed" else action_id
			if action_id=="chair" and not s.chair:
				var final:Dictionary=meta.chairColliderOpen
				if absf(player.position.x-float(final.x))<float(final.w)/2+.22 and absf(player.position.z-float(final.z))<float(final.d)/2+.22:
					hud.tell("往旁边让一点，给椅子留出位置")
					return
			s[key]=not s[key]
			if action_id=="blinds":shade.preset()
			if action_id=="bed":
				linen.reset()
				if s.made:cushion.rest_on_bed()
			goals[action_id]=float(s[key])
			sfx({"bed":"linen","blinds":"blinds","chair":"wood"}[action_id],action_body.position)
			refresh_audio()
			update_fills()
		"lamp":
			s.lamp=not s.lamp
			set_lamp()
			sfx("switch",lamp.position)
		"record":
			deck.toggle_play()
		"computer":enter_computer()
		"transom":air.toggle_vent()
		"recorder":tape.dock()
		"lounge":reading.sit()
		"tea":tea.open()
		"harbour_ticket":terminal.harbour.ticket.open()
		_:
			if not atelier.use(action_id):return
	save_game()

func flip_record() -> void:
	deck.flip()

func enter_computer() -> void:
	pause_pose=camera.transform
	hud.notice=""
	set_mode("computer")
	camera.position=vec(meta.screenView.position)
	camera.look_at(vec(meta.screenView.lookAt))
	camera.fov=49
	monitor_focus.assign_pixels(monitor_focus.DESK_PIXELS)
	terminal.enter()

func leave_computer() -> void:
	if monitor_focus.focused:monitor_focus.enable(false)
	terminal.exit_terminal()
	monitor_focus.assign_pixels(monitor_focus.IDLE_PIXELS)
	camera.transform=pause_pose
	camera.fov=64
	set_mode("play")

func launch_pulse_range() -> void:
	if mode!="computer" or in_transition:return
	if not is_instance_valid(pulse_range):
		var module:=ResourceLoader.load("res://range/pulse_range.gd") as Script
		if not module or not module.can_instantiate():
			hud.tell("试验场未能加载，电脑与住宅均未改动。")
			return
		pulse_range=module.new()
		add_child(pulse_range)
		pulse_range.setup(self)
	pulse_range.enter()

func click_screen(point:Vector2) -> void:
	var uv:=monitor_uv(point)
	if Rect2(Vector2.ZERO,Vector2.ONE).has_point(uv):terminal.pointer(uv)

func monitor_uv(point:Vector2) -> Vector2:
	if monitor_focus.focused:return monitor_focus.map_point(point)
	var center:Vector3=vec(meta.screenView.lookAt)
	var dir:=camera.project_ray_normal(point)
	if absf(dir.z)<.0001:return Vector2(-1,-1)
	var t:float=(center.z-camera.position.z)/dir.z
	var local:=camera.position+dir*t-center
	return Vector2(local.x/monitor_focus.GLASS_SIZE.x+.5,.5-local.y/monitor_focus.GLASS_SIZE.y)

func sleep_to(next:int,minute_override:=-1) -> void:
	if bed_rest.active:bed_rest.leave(true)
	tea.d.heating=false
	in_transition=true
	set_mode("sleep")
	var original:=camera.transform
	var t:=create_tween().set_parallel()
	t.tween_property(hud,"transition_alpha",1.0,.70)
	t.tween_property(camera,"position",Vector3(-1.08,1.02,-2.14),.7).set_trans(Tween.TRANS_SINE)
	t.tween_property(camera,"rotation",Vector3(.10,PI-.20,-.06),.7)
	sfx("linen")
	await t.finished
	var wake_minute:float=clockwork.HOURS[next] if minute_override<0 else float(minute_override)
	if wake_minute<=clockwork.minute:s.day+=1
	clockwork.set_minute(wake_minute)
	s.weather=air.weather_for(next,s.day)
	tea.d.temp=22.
	tea.d.brew_temp=22.
	tea.d.cup_temp=22.
	s.made=false
	linen.reset()
	poses.bed=0.0
	goals.bed=0.0
	sample_animation("bed",0)
	apply_hour()
	screen_view.render_target_update_mode=SubViewport.UPDATE_ONCE
	await get_tree().create_timer(.55).timeout
	camera.transform=original
	set_mode("play")
	in_transition=false
	save_game()
	var delivery:=post.wake()
	if minute_override>=0 and clockwork.data.armed:clockwork.ring()
	hud.tell("信槽响了一下。门口有一封新的来信。" if delivery else "第 %d 天   ·   %s   %s"%[s.day,clockwork.stamp,state.HOURS[next]])
	create_tween().tween_property(hud,"transition_alpha",0.0,.8)

func load_album() -> void:
	var files:=state.photo_files()
	photo_count=files.size()
	hud.album.clear()
	for i in range(hud.album_page*4,mini(files.size(),(hud.album_page+1)*4)):
		var file:String=files[i]
		var img:=Image.load_from_file(ProjectSettings.globalize_path(state.photo_dir.path_join(file)))
		if img and not img.is_empty():
			img.resize(360,roundi(360.0*img.get_height()/img.get_width()),Image.INTERPOLATE_BILINEAR)
			var nice:=file.get_basename().get_slice("_",1)
			hud.album.append({"texture":ImageTexture.create_from_image(img),"file":file,"label":nice.replace("-", " · ")})

func framed_subject() -> bool:
	var h:int=s.hour
	if h==0 and not s.made or h==1 and not s.blinds or h==3 and not s.lamp:return false
	var p:Vector3=vec(meta.lampPosition) if h==3 else SUBJECTS[h]
	if camera.is_position_behind(p):return false
	var uv:Vector2=camera.unproject_position(p)/get_viewport().get_visible_rect().size
	if not Rect2(.12,.12,.76,.76).has_point(uv):return false
	var hit:=ray(camera.position,p)
	if hit.is_empty():return true
	return hit.collider.get_meta("action","")==["bed","blinds","computer","lamp"][h] or hit.position.distance_to(p)<.23

func take_photo() -> void:
	if saving_photo:return
	var cartridge:bool=mode=="photo" and rolls.armed()
	if cartridge and not rolls.can_expose():return
	saving_photo=true
	in_transition=true
	shutter_progress=0.0
	var stamped:=framed_subject()
	sfx("shutter")
	var previous_title:=get_window().title
	get_window().title="栖间 · 正在曝光"
	# An independently sized film gate keeps the high-bounce render off the
	# navigation viewport. The HUD can report progress without appearing on film.
	var gate:=SubViewport.new()
	var size_px:=Vector2(get_window().size)
	var max_edge:=1920.0 if s.quality==2 else 1600.0
	var scale_px:=minf(1.0,max_edge/maxf(size_px.x,size_px.y))
	gate.size=Vector2i((size_px*scale_px).round()).max(Vector2i(2,2))
	gate.world_3d=get_world_3d()
	gate.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(gate)
	var photo_camera:=Camera3D.new()
	gate.add_child(photo_camera)
	photo_camera.global_transform=camera.global_transform
	photo_camera.fov=camera.fov
	photo_camera.near=camera.near
	photo_camera.far=camera.far
	photo_camera.cull_mask=camera.cull_mask & ~((1<<7)|mirror.resident.FIRST_PERSON_LAYER)
	photo_camera.attributes=camera.attributes.duplicate()
	photo_camera.current=true
	var film_env:Environment=env.duplicate()
	var room_at_exposure:Dictionary=post.shot_context(camera)
	var bird_at_exposure:Dictionary=visitor.field(camera)
	if "rtgi_enabled" in film_env and quality_in_use>0:
		film_env.set("rtgi_mode",1)
		film_env.set("rtgi_resolution_scale",1.0)
		film_env.set("rtgi_max_bounces",4)
		film_env.set("rtgi_fpt_reference",true)
		film_env.set("rtgi_enabled",true)
	photo_camera.environment=film_env
	var exposures:=1 if quality_in_use==0 else (48 if s.quality==2 else 32)
	var raw_gate
	if mode=="photo" and field_camera.digital_raw and not cartridge:
		if quality_in_use>0:exposures*=2
		raw_gate=preload("res://camera/raw_gate.gd").new()
		raw_gate.limit=exposures
		var compositor:=Compositor.new()
		compositor.compositor_effects=[raw_gate]
		photo_camera.compositor=compositor
	var proof:TextureRect
	var viewport_was_disabled:=get_viewport().disable_3d
	if exposures>1:
		# The viewfinder shows the live film gate while the shutter is open.
		# Only the film gate needs to trace the shared 3D scene during this time.
		proof=TextureRect.new()
		proof.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		proof.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		proof.mouse_filter=Control.MOUSE_FILTER_IGNORE
		proof.texture=gate.get_texture()
		if cartridge:proof.self_modulate=Color(.032,.038,.034)
		layer.add_child(proof)
		layer.move_child(proof,0)
		proof.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		get_viewport().disable_3d=true
	for warmup in 3:await RenderingServer.frame_post_draw
	var img:Image=await film.expose(gate,exposures,func(done:int,total:int):
		shutter_progress=float(done)/total
		hud.queue_redraw())
	gate.render_target_update_mode=SubViewport.UPDATE_DISABLED
	var radiance:Array=[]
	if raw_gate:
		RenderingServer.call_on_render_thread(raw_gate.read_plate)
		radiance=await raw_gate.delivered
		photo_camera.compositor=null
	if proof:
		get_viewport().disable_3d=viewport_was_disabled
		proof.texture=null
		proof.hide()
		proof.queue_free()
	gate.queue_free()
	get_window().title=previous_title
	var name_:String="%d_%s-%s_%s.jpg"%[int(Time.get_unix_time_from_system()*1000),state.HOURS[s.hour],clockwork.stamp.replace(":","."),str(s.day)]
	var record:Dictionary=field_camera.metrics(camera,img)
	record["room"]=room_at_exposure
	if not bird_at_exposure.is_empty():record["visitor"]=bird_at_exposure
	record.samples=exposures
	var raw_failed:=false
	if raw_gate:
		var folder:String=state.photo_dir.path_join("linear")
		var target:=name_.get_basename()+".exr"
		var dimensions:Vector2i=radiance[2]
		if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))==OK and preload("res://camera/openexr.gd").write(folder.path_join(target),dimensions,radiance[0],radiance[1],record)==OK:
			record.raw={"file":target,"width":dimensions.x,"height":dimensions.y,"samples":radiance[1]}
		else:raw_failed=true
	if cartridge:
		if not rolls.capture(img,record,stamped):hud.tell("潜影写入失败，胶片计数未推进。")
		saving_photo=false
		in_transition=false
		return
	var result:=preload("res://camera/photo_exif.gd").write_jpeg(img,state.photo_dir.path_join(name_),record)
	hud.flash=.73
	create_tween().tween_property(hud,"flash",0.0,.24)
	if result==OK:
		photo_count+=1
		s.shots[name_]=record
		save_game()
		if stamped and not int(s.hour) in s.stamps:
			s.stamps.append(int(s.hour))
			s.prints[str(s.hour)]=name_
			hang_print(s.hour,name_)
			save_game()
			sfx("confirm")
			hud.tell("四时影展已集齐 · 去唱机旁看看你的照片" if s.stamps.size()==4 else "已挂上唱机旁的照片墙   /   "+state.TITLES[s.hour])
		else:hud.tell("照片已保存   ·   J 查看光影手记")
		visitor.photographed(name_,bird_at_exposure)
		if raw_failed:hud.tell("照片已保存，线性底片写入失败。请检查磁盘空间。")
	else:hud.tell("照片保存失败，请检查磁盘空间")
	saving_photo=false
	in_transition=false

func _exit_tree() -> void:
	finish_resolve.dispose()
	film.dispose()

func hang_print(slot:int,file:String) -> void:
	if slot<0 or slot>3 or exhibited.has(slot) or file!=file.get_file():return
	var image:=Image.load_from_file(ProjectSettings.globalize_path(state.photo_dir.path_join(file)))
	if not image or image.is_empty():return
	image.resize(640,maxi(1,roundi(640.0*image.get_height()/image.get_width())),Image.INTERPOLATE_LANCZOS)
	var frame:=Node3D.new()
	frame.name="Photograph%d"%slot
	add_child(frame)
	frame.position=Vector3(3.16,1.97-(slot/2)*.41,.10+(slot%2)*.56)
	frame.rotation.y=-PI/2
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=Color("#5a3f2f")
	var paper:=StandardMaterial3D.new()
	paper.albedo_color=Color("#eee7d9")
	props.visual(frame,props.box_model(Vector3(.52,.365,.028)),mat,Vector3.ZERO)
	props.visual(frame,props.box_model(Vector3(.50,.345,.006)),paper,Vector3(0,0,.016))
	var print_mat:=StandardMaterial3D.new()
	print_mat.albedo_texture=ImageTexture.create_from_image(image)
	print_mat.roughness=.85
	var photo:=QuadMesh.new()
	var w:=minf(.45,.275*float(image.get_width())/image.get_height())
	photo.size=Vector2(w,w*image.get_height()/image.get_width())
	props.visual(frame,photo,print_mat,Vector3(0,.009,.02))
	exhibited[slot]=frame

func follow_player(delta:float,from_physics:=false) -> void:
	var eye_height:float = capsule.shape.height - .07
	head_height=lerpf(head_height,eye_height,1.-exp(-16.*delta))
	if mode=="photo":
		var axis:=float(Input.is_physical_key_pressed(KEY_E))-float(Input.is_physical_key_pressed(KEY_Q))
		camera_lift=clampf(camera_lift+delta*axis*.85,-.72,1.0)
	var reach:=Vector3.ZERO
	if linen.grabbed>=0:
		var at:Vector3=linen.rig.to_global(linen.points[linen.grabbed])
		var neutral:=player.position+Vector3.UP*head_height
		var toward:=at-neutral
		var horizontal:=Vector3(toward.x,0,toward.z)
		reach=horizontal.normalized()*clampf(horizontal.length()-.44,0.,.40)
		reach.y=-clampf(neutral.y-at.y-.39,0.,.48)
	lean=lean.lerp(reach,1.-exp(-9.0*delta))
	view_motion.step(self,delta,from_physics)
	if mode=="photo":field_camera.autofocus(delta)

func _physics_process(delta:float) -> void:
	if not ready_for_play:return
	if mode in ["play","photo"] and not in_transition:
		if traversal.advance(delta):
			follow_player(delta,true)
			update_target()
			return
		update_capsule(delta)
		var ax:=float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A))
		var az:=float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W))
		if linen.grabbed>=0 or drapes.grabbed>=0:ax=0;az=0
		var direction:=Vector3(ax,0,az).normalized().rotated(Vector3.UP,yaw)
		var speed:=2.65 if Input.is_physical_key_pressed(KEY_SHIFT) else 1.65
		if Input.is_physical_key_pressed(KEY_C) or mode=="photo":speed=.85
		var current:=Vector2(player.velocity.x,player.velocity.z)
		var desired:=Vector2(direction.x,direction.z)*speed
		var acceleration:=(15.0 if current.dot(desired)<=0. else 10.5) if player.is_on_floor() else 5.2
		current=current.move_toward(desired,acceleration*delta)
		player.velocity.x=current.x
		player.velocity.z=current.y
		player.velocity.y=traversal.jump_y(delta)
		var before:=player.position
		player.move_and_slide()
		if forest_visit.active:forest_visit.after_move()
		elif player.position.y<-.16:
			player.position.y=.015
			if not home.walkable(player.position,.10):player.position=home.courtyard.INSIDE_SAFE if home.courtyard and player.position.x>9.30 else START
			player.velocity=Vector3.ZERO
			player.reset_physics_interpolation()
			view_motion.reset()
			before=player.position
		var travel:=Vector2(player.position.x-before.x,player.position.z-before.z).length()
		if player.is_on_floor():foot_distance+=travel
		foot_phase=fmod(foot_phase+travel*PI/view_motion.STEP_LENGTH,TAU)
		if foot_distance>=view_motion.STEP_LENGTH:
			foot_distance-=view_motion.STEP_LENGTH
			foot_index=(foot_index+1)%4
			var on_wool:bool=home.PLAN.rug(player.position)
			var step:="wool_%d"%(foot_index%3+1) if on_wool else "step_%d"%(foot_index+1)
			if (home.courtyard and home.courtyard.contains(player.position)) or (player.position.x>.45 and player.position.z<(-1.72 if player.position.x>3.2 else -2.92)):step="step_stone_%d"%(foot_index+1)
			elif player.position.z>3.22:step="step_deck_%d"%(foot_index+1)
			var foot_side:=Vector3.RIGHT.rotated(Vector3.UP,yaw) * (.12 if foot_index%2==0 else -.12)
			var db:=lerpf(-7.,2.,clampf(current.length()/2.65,0.,1.))
			var foot_at:=player.global_position+foot_side
			var foot_heading:=Vector3.FORWARD.rotated(Vector3.UP,yaw)
			if not forest_visit.active or not forest_visit.wade.step(foot_at,foot_heading,current.length(),foot_index%2==0):
				sfx(step,foot_at+Vector3.UP*.06,db)
		follow_player(delta,true)
		props.follow(camera,delta)
		if mode=="play":
			traversal.refresh_hint(delta)
			update_target()
	for k in goals:
		if poses[k]!=goals[k]:
			var duration:float=1.05 if k=="bed" else .82
			poses[k]=move_toward(poses[k],goals[k],delta/duration)
			sample_animation(k,smoothstep(0,1,poses[k]))

func update_capsule(delta:float) -> void:
	var body:=capsule.shape as CapsuleShape3D
	var want:=1.10 if Input.is_physical_key_pressed(KEY_C) else 1.66
	if is_equal_approx(body.height,want):return
	var height:=move_toward(body.height,want,delta*3.5)
	if height>body.height:
		var q:=PhysicsShapeQueryParameters3D.new()
		q.shape=head_check
		q.transform=Transform3D(Basis.IDENTITY,player.position+Vector3.UP*(height-.214))
		q.exclude=[player.get_rid()]
		if not get_world_3d().direct_space_state.intersect_shape(q,1).is_empty():return
	body.height=height
	capsule.position.y=height*.5

func _process(delta:float) -> void:
	if not ready_for_play:return
	if mode in ["play","photo"] and not in_transition:
		view_motion.draw_view(self)
	if reflection_due>=0.:
		reflection_due-=delta
		if reflection_due<0. and room_probe.is_inside_tree():
			room_probe.position.x=.002 if room_probe.position.x<=0. else -.002
	if entered and mode not in ["menu","guide","settings","journal"]:autosave+=delta
	if autosave>=18:
		autosave=0
		save_game()
	tick_hud+=delta
	if tick_hud>=.045 or hud.flash>0 or hud.transition_alpha>0:
		tick_hud=0
		hud.queue_redraw()

func run_diagnostics() -> void:
	var tester=load("res://diagnostics.gd").new()
	add_child(tester)
	await tester.run(self)

