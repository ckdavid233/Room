extends Node
## The computer's unsettling copy is a separate raster world, not a save.
const FloorPlan=preload("res://home/floorplan.gd")
const SPAWN:=Vector3(.99,.04,-.46)
const DESK:=Vector3(1.762,1.196,-2.47)
const PANEL:=Vector3(3.55,1.20,-1.65)
const LATCH:=Vector3(3.55,1.18,-.855)
const RELAY:=Vector3(6.98,1.20,-5.07)
const MANUAL_SECONDS:=1.85
const MANUAL:=5
const REMOTE:=6
const ESCAPE_CHOICE:=7
const RETREAT:=Vector3(2.46,.04,-1.18)
const SHADOW_START:=Vector3(8.33,.04,2.46)
const WAYPOINTS:=[Vector3(8.30,.04,1.77),Vector3(8.29,.04,.13),
	Vector3(7.40,.04,-2.36),Vector3(7.28,.04,-4.02),Vector3(6.46,.04,-4.18),
	Vector3(4.19,.04,-4.09),Vector3(4.08,.04,-2.34),Vector3(4.41,.04,-1.19),
	Vector3(3.49,.04,-1.17)]
const ENTRY_POINTS:=[SHADOW_START,Vector3(8.30,.04,1.77),Vector3(8.29,.04,.13)]
const ECHO_WARN:=.56
const CLUES:=[
	{"where":"卧室 · 枕边","at":Vector3(-1.08,1.12,-1.69),"note":"床头钟的秒针回了一格。它没有响。"},
	{"where":"厨房 · 岛台","at":Vector3(5.24,1.12,-3.14),"note":"玻璃杯已干。值班簿却写着：水一直在流。"},
	{"where":"客厅 · 茶几","at":Vector3(6.75,.55,1.2),"note":"电视没有信号。录像却比现在晚了一分钟。"}
]
const ROOMS_OPEN:=["door","bathdoor"]
var room
var active:=false
var found:Dictionary={}
var original_mode:Node.ProcessMode
var original_3d:=false
var surface:CanvasLayer
var view:SubViewport
var world:Node3D
var camera:Camera3D
var player:CharacterBody3D
var lamp:SpotLight3D
var briefing:Label
var report:Label
var controls:Label
var focus_paused:=false
var yaw:=0.
var pitch:=0.
var targets:Array[Label3D]=[]
var geometry:Array[RID]=[]
var paused_audio:Array[Node]=[]
var history_text:=""
var status_due:=0.
var wearing:ColorRect
var room_lights:Array[OmniLight3D]=[]
var base_power:Array[float]=[]
var emergency:OmniLight3D
var breaker_handle:MeshInstance3D
var restored:=false
var threat:Node3D
var stalk_audio:AudioStreamPlayer3D
var threat_destination:=Vector3.ZERO
var plan_due:=0.
var step_due:=0.
var pressure:=0.
var charge:=1.
var fallbacks:=0
var stalled_by_light:=false
var threat_delay:=0.
var escape_route:=""
var exit_open_fraction:=1.
var exit_door_actor:StaticBody3D
var exit_door_mesh:=RID()
var exit_open_pose:=Transform3D.IDENTITY
var exit_closed_pose:=Transform3D.IDENTITY
var manual_pressed:=false
var manual_time:=0.
var latch_handle:MeshInstance3D
var relay_handle:MeshInstance3D
var outline_font:=SystemFont.new()
var echo_status:Label
var echo:=0.
var echo_hunt:=0.
var echo_origin:=Vector3.ZERO
var echo_armed:=true
var quiet_stride:=false
var entry_index:=-1
var last_entry:=-1
var wall_imprint:Node3D
var imprint_ink:StandardMaterial3D
var imprint_time:=0.
const IMPRINT_AT:=Vector3(3.581,0.,-1.975)

func setup(game) -> void:
	room=game
	process_mode=Node.PROCESS_MODE_ALWAYS
	outline_font.font_names=PackedStringArray(["Microsoft YaHei UI","SimSun","Segoe UI"])
	set_physics_process(false)
	set_process(false)

func open() -> void:
	if active or not room or not room.ready_for_play or room.mode!="computer":return
	found.clear()
	targets.clear()
	history_text="先核对床头钟。查完后，从卧室电脑退出。"
	restored=false
	escape_route=""
	exit_open_fraction=1.
	exit_door_actor=null
	exit_door_mesh=RID()
	manual_pressed=false
	manual_time=0.
	room_lights.clear()
	base_power.clear()
	pressure=0.
	charge=1.
	fallbacks=0
	echo=0.
	echo_hunt=0.
	echo_armed=true
	quiet_stride=false
	imprint_time=0.
	entry_index=randi_range(0,ENTRY_POINTS.size()-1)
	if entry_index==last_entry:entry_index=(entry_index+1)%ENTRY_POINTS.size()
	last_entry=entry_index
	stalled_by_light=false
	threat_delay=0.
	plan_due=0.
	step_due=0.
	focus_paused=false
	status_due=0.
	active=true
	original_mode=room.process_mode
	original_3d=room.get_viewport().disable_3d
	build_surface()
	build_scene()
	pause_source_audio()
	room.set_mode("night_audit")
	room.process_mode=Node.PROCESS_MODE_DISABLED
	room.get_viewport().disable_3d=true
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	set_physics_process(true)
	set_process(true)
	update_overlay()

func build_surface() -> void:
	view=SubViewport.new()
	view.world_3d=World3D.new()
	view.audio_listener_enable_3d=true
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	view.msaa_3d=Viewport.MSAA_2X
	view.use_taa=false
	add_child(view)
	world=Node3D.new()
	view.add_child(world)
	resize_view()
	surface=CanvasLayer.new()
	surface.layer=35
	add_child(surface)
	var image:=TextureRect.new()
	image.texture=view.get_texture()
	image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	image.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	image.stretch_mode=TextureRect.STRETCH_SCALE
	image.mouse_filter=Control.MOUSE_FILTER_IGNORE
	surface.add_child(image)
	image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wearing=ColorRect.new()
	wearing.mouse_filter=Control.MOUSE_FILTER_IGNORE
	wearing.color=Color(.035,.015,.026,0.)
	surface.add_child(wearing)
	wearing.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade:=TextureRect.new()
	var veil:=GradientTexture2D.new()
	veil.gradient=Gradient.new()
	veil.gradient.offsets=PackedFloat32Array([0.,.42,1.])
	veil.gradient.colors=PackedColorArray([Color("#0c111cce"),Color("#0c111c8d"),Color("#0c111c00")])
	veil.fill_to=Vector2(0,1)
	veil.width=2
	veil.height=112
	shade.texture=veil
	shade.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter=Control.MOUSE_FILTER_IGNORE
	surface.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	shade.offset_bottom=111.
	briefing=make_label(Vector2(28,20),19,Color("#eee2ca"))
	report=make_label(Vector2(28,55),16,Color("#f1e7d4"))
	controls=make_label(Vector2.ZERO,14,Color("#eee2ca"))
	controls.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	controls.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	controls.offset_left=-350.
	controls.offset_right=350.
	controls.offset_top=-54.
	controls.offset_bottom=-15.
	echo_status=make_label(Vector2.ZERO,16,Color("#eee2ca"))
	echo_status.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	echo_status.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	echo_status.offset_left=-330.
	echo_status.offset_right=330.
	echo_status.offset_top=-86.
	echo_status.offset_bottom=-55.
	var cross:=make_label(Vector2.ZERO,17,Color("#eae1ca"))
	cross.text="·"
	cross.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	cross.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	cross.offset_left=-10.
	cross.offset_right=10.
	cross.offset_top=-13.
	cross.offset_bottom=13.

func make_label(at:Vector2,font_size:int,ink:Color) -> Label:
	var node:=Label.new()
	node.add_theme_font_override("font",outline_font)
	node.add_theme_font_size_override("font_size",font_size)
	node.add_theme_color_override("font_color",ink)
	node.add_theme_color_override("font_shadow_color",Color("#070a10"))
	node.add_theme_constant_override("shadow_offset_x",1)
	node.add_theme_constant_override("shadow_offset_y",1)
	node.mouse_filter=Control.MOUSE_FILTER_IGNORE
	node.position=at
	surface.add_child(node)
	return node

func resize_view() -> void:
	var screen:Vector2=room.get_viewport().get_visible_rect().size
	var window_width:=float(room.get_window().size.x)
	var scale_:=clampf(window_width,360.,1600.)/maxf(1.,screen.x)
	var scaled:=Vector2i(maxi(360,roundi(screen.x*scale_)),maxi(240,roundi(screen.y*scale_)))
	if view.size!=scaled:view.size=scaled

func build_scene() -> void:
	var atmosphere:=WorldEnvironment.new()
	atmosphere.environment=Environment.new()
	var env:=atmosphere.environment
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("#091018")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("#98acc5")
	env.ambient_light_energy=.20
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure=.92
	env.fog_enabled=true
	env.fog_light_color=Color("#121924")
	env.fog_light_energy=.24
	env.fog_density=.025
	world.add_child(atmosphere)
	clone_shell()
	add_light(Vector3(-1.84,2.38,1.32),Color("#95aed0"),.34,4.25,true)
	add_light(Vector3(4.64,2.51,-4.53),Color("#a9c1d8"),.28,3.45,true)
	add_light(Vector3(6.94,2.36,2.08),Color("#7897bd"),.37,4.5,true)
	add_light(Vector3(2.04,1.50,-2.21),Color("#cfaa75"),.35,2.3,false)
	for i in CLUES.size():
		make_marker(CLUES[i].at,"0%d"%[i+1],Color("#eed197"))
	make_marker(PANEL+Vector3(0,.18,0),"应急配电",Color("#f0b975"))
	make_marker(LATCH+Vector3(0,.17,0),"门闩",Color("#f3a77d"))
	make_marker(RELAY+Vector3(0,.15,0),"厨房继电器",Color("#bce3cc"))
	make_marker(DESK,"电脑",Color("#d9c0a1"))
	for i in range(1,targets.size()):targets[i].hide()
	build_breaker()
	build_watcher()
	build_imprint()
	player=CharacterBody3D.new()
	player.floor_snap_length=.12
	player.collision_layer=2
	player.collision_mask=1
	world.add_child(player)
	player.position=SPAWN
	var capsule:=CollisionShape3D.new()
	var shape:=CapsuleShape3D.new()
	shape.radius=.18
	shape.height=1.61
	capsule.shape=shape
	capsule.position.y=.805
	player.add_child(capsule)
	camera=Camera3D.new()
	camera.near=.037
	camera.far=30.
	camera.fov=64.
	player.add_child(camera)
	camera.position.y=1.53
	camera.current=true
	camera.look_at(DESK)
	yaw=camera.rotation.y
	pitch=camera.rotation.x
	lamp=SpotLight3D.new()
	lamp.light_color=Color("#efdace")
	lamp.light_energy=.72
	lamp.spot_range=5.5
	lamp.spot_angle=22.
	lamp.spot_angle_attenuation=2.1
	lamp.spot_attenuation=1.38
	lamp.shadow_enabled=true
	camera.add_child(lamp)
	lamp.position=Vector3(.09,-.07,-.02)
	var tick:=AudioStreamPlayer3D.new()
	tick.stream=preload("res://clock/tick.ogg")
	tick.volume_db=-32.
	tick.max_distance=4.2
	tick.unit_size=1.1
	world.add_child(tick)
	tick.position=CLUES[0].at+Vector3(0,.10,0)
	tick.finished.connect(tick.play.bind(0.))
	tick.play()

func add_light(at:Vector3,tint:Color,power:float,radius:float,shadows:bool) -> void:
	var light:=OmniLight3D.new()
	light.light_color=tint
	light.light_energy=power
	light.omni_range=radius
	light.shadow_enabled=shadows
	world.add_child(light)
	light.position=at
	room_lights.append(light)
	base_power.append(power)

func block_visual(root_:Node3D,at:Vector3,size_:Vector3,mat:Material) -> MeshInstance3D:
	var part:=MeshInstance3D.new()
	var shape:=BoxMesh.new()
	shape.size=size_
	part.mesh=shape
	part.material_override=mat
	root_.add_child(part)
	part.position=at
	return part

func build_breaker() -> void:
	var cabinet:=StandardMaterial3D.new()
	cabinet.albedo_color=Color("#424843")
	cabinet.metallic=.44
	cabinet.roughness=.54
	var grip:=StandardMaterial3D.new()
	grip.albedo_color=Color("#d5ae72")
	grip.emission_enabled=true
	grip.emission=Color("#a86c41")
	grip.emission_energy_multiplier=.26
	block_visual(world,PANEL,Vector3(.061,.267,.246),cabinet)
	block_visual(world,PANEL+Vector3(.033,0.,0.),Vector3(.008,.117,.076),cabinet)
	breaker_handle=block_visual(world,PANEL+Vector3(.052,-.020,0.),Vector3(.037,.066,.044),grip)
	breaker_handle.rotation.z=.30
	emergency=OmniLight3D.new()
	emergency.light_color=Color("#ffb579")
	emergency.light_energy=0.
	emergency.omni_range=2.6
	world.add_child(emergency)
	emergency.position=PANEL+Vector3(.30,.52,.14)
	block_visual(world,LATCH,Vector3(.058,.180,.125),cabinet)
	latch_handle=block_visual(world,LATCH+Vector3(.045,.019,0.),Vector3(.05,.075,.036),grip)
	block_visual(world,RELAY,Vector3(.156,.126,.051),cabinet)
	relay_handle=block_visual(world,RELAY+Vector3(0,0,.040),Vector3(.031,.075,.034),grip)

func build_watcher() -> void:
	threat=Node3D.new()
	world.add_child(threat)
	threat.position=SHADOW_START
	var ink:=StandardMaterial3D.new()
	ink.albedo_color=Color("#141b25")
	ink.roughness=.94
	ink.emission_enabled=true
	ink.emission=Color("#141a24")
	ink.emission_energy_multiplier=.19
	for piece in [
		[Vector3(0.,1.57,0.),.13,.31],
		[Vector3(0.,1.12,0.),.24,.77],
		[Vector3(-.23,1.03,0.),.077,.58],
		[Vector3(.23,1.03,0.),.077,.58],
		[Vector3(-.10,.39,0.),.097,.78],
		[Vector3(.10,.39,0.),.097,.78]]:
		var form:=MeshInstance3D.new()
		var body:=CapsuleMesh.new()
		body.radius=piece[1]
		body.height=piece[2]
		body.radial_segments=12
		body.rings=5
		form.mesh=body
		form.material_override=ink
		threat.add_child(form)
		form.position=piece[0]
	var mantle:=block_visual(threat,Vector3(0.,1.13,.02),Vector3(.39,.53,.20),ink)
	mantle.rotation.z=.07
	stalk_audio=AudioStreamPlayer3D.new()
	stalk_audio.stream=room.sounds.get("step_3")
	stalk_audio.max_distance=7.
	stalk_audio.unit_size=.92
	threat.add_child(stalk_audio)
	stalk_audio.position.y=.15
	threat.hide()

func build_imprint() -> void:
	wall_imprint=Node3D.new()
	world.add_child(wall_imprint)
	wall_imprint.position=IMPRINT_AT
	imprint_ink=StandardMaterial3D.new()
	imprint_ink.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	imprint_ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	imprint_ink.albedo_color=Color(.024,.016,.025,0.)
	for piece in [[Vector3(0.,1.51,-.03),Vector3(.019,.24,.17),-.16],
		[Vector3(0.,1.16,.01),Vector3(.019,.50,.25),.09],
		[Vector3(0.,.84,.05),Vector3(.019,.74,.12),.12],
		[Vector3(0.,.84,-.09),Vector3(.019,.74,.11),-.05]]:
		var stain:=MeshInstance3D.new()
		var shape:=SphereMesh.new()
		shape.radial_segments=18
		shape.rings=10
		stain.mesh=shape
		stain.material_override=imprint_ink
		stain.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wall_imprint.add_child(stain)
		stain.position=piece[0]
		stain.scale=piece[1]
		stain.rotation.x=piece[2]
	wall_imprint.hide()

func reveal_imprint() -> void:
	imprint_time=5.4
	wall_imprint.show()
	var tick:=AudioStreamPlayer3D.new()
	tick.stream=preload("res://clock/tick.ogg")
	tick.pitch_scale=.72
	tick.volume_db=-21.
	tick.max_distance=4.5
	world.add_child(tick)
	tick.position=IMPRINT_AT+Vector3.UP*1.4
	tick.finished.connect(tick.queue_free)
	tick.play()

func advance_imprint(dt:float) -> void:
	if imprint_time<=0.:return
	imprint_time=maxf(0.,imprint_time-dt)
	var ink:=imprint_ink.albedo_color
	ink.a=.88*smoothstep(0.,.85,5.4-imprint_time)*smoothstep(0.,1.35,imprint_time)
	imprint_ink.albedo_color=ink
	if imprint_time<=0.:wall_imprint.hide()

func make_marker(at:Vector3,value:String,tint:Color) -> void:
	var marker:=Label3D.new()
	marker.text="〔 "+value+" 〕"
	marker.font=outline_font
	marker.font_size=33
	marker.outline_size=9
	marker.modulate=tint
	marker.outline_modulate=Color("#211a13")
	marker.pixel_size=.0045
	marker.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	marker.visibility_range_end=6.6
	world.add_child(marker)
	marker.position=at
	targets.append(marker)

func clone_shell() -> void:
	var old_world:World3D=room.get_world_3d()
	var opened:Dictionary={}
	var doors:Dictionary={}
	var exit_body_id:=0
	var exit_leaf_id:=0
	for key in ROOMS_OPEN:
		var item:Dictionary=room.home.leaves[key]
		var leaf:Node3D=item.model
		opened[leaf.get_instance_id()]=leaf.get_parent_node_3d().global_transform*room.home.leaf_pose(key,1.)
		doors[item.body.get_instance_id()]=opened[leaf.get_instance_id()]
		if key=="door":
			exit_leaf_id=leaf.get_instance_id()
			exit_body_id=item.body.get_instance_id()
			exit_open_pose=opened[exit_leaf_id]
			exit_closed_pose=leaf.get_parent_node_3d().global_transform*room.home.leaf_pose(key,0.)
	for mesh in room.find_children("*","VisualInstance3D",true,false):
		if not (mesh is MeshInstance3D or mesh is MultiMeshInstance3D):continue
		if mesh.get_world_3d()!=old_world or not mesh.is_visible_in_tree() or not mesh.get_base().is_valid():continue
		if not (mesh.layers & room.camera.cull_mask):continue
		if mesh==room.mirror.surface or mesh==room.screen:continue
		var key:String=str(mesh.name).to_lower()
		if key.contains("cameraheld") or key.contains("flame") or key.contains("runningwater"):continue
		var rid:=RenderingServer.instance_create2(mesh.get_base(),view.world_3d.scenario)
		var pose:Transform3D=opened.get(mesh.get_instance_id(),mesh.global_transform)
		RenderingServer.instance_set_transform(rid,pose)
		RenderingServer.instance_geometry_set_cast_shadows_setting(rid,mesh.cast_shadow)
		if mesh.material_override:RenderingServer.instance_geometry_set_material_override(rid,mesh.material_override.get_rid())
		if mesh is MeshInstance3D:
			for i in mesh.get_surface_override_material_count():
				var mat:Material=mesh.get_surface_override_material(i)
				if mat:RenderingServer.instance_set_surface_override_material(rid,i,mat.get_rid())
		geometry.append(rid)
		if mesh.get_instance_id()==exit_leaf_id:exit_door_mesh=rid
	for body in room.find_children("*","StaticBody3D",true,false):
		if body.get_world_3d()!=old_world or not (body.collision_layer&1):continue
		var copy:=StaticBody3D.new()
		copy.collision_layer=1
		copy.collision_mask=0
		for node in body.get_children():
			if not node is CollisionShape3D or node.disabled or not node.shape:continue
			var col:=CollisionShape3D.new()
			col.shape=node.shape
			col.transform=node.transform
			copy.add_child(col)
		if copy.get_child_count()==0:
			copy.free()
			continue
		world.add_child(copy)
		copy.global_transform=doors.get(body.get_instance_id(),body.global_transform)
		if body.get_instance_id()==exit_body_id:exit_door_actor=copy

func pause_source_audio() -> void:
	paused_audio.clear()
	for cls in ["AudioStreamPlayer","AudioStreamPlayer2D","AudioStreamPlayer3D"]:
		for sound in room.find_children("*",cls,true,false):
			if is_ancestor_of(sound) or not sound.playing or sound.stream_paused:continue
			sound.stream_paused=true
			paused_audio.append(sound)

func _process(delta:float) -> void:
	status_due-=delta
	if status_due<=0.:
		status_due=.12
		resize_view()
		update_overlay()
	if active and not focus_paused and is_instance_valid(emergency):
		advance_imprint(delta)
		var escaping:=escape_waiting()
		var power:=1. if not found.has(1) else (.28 if escaping else (.63 if restored else .12))
		for i in room_lights.size():
			room_lights[i].light_energy=move_toward(room_lights[i].light_energy,base_power[i]*power,delta*.22)
		emergency.light_energy=move_toward(emergency.light_energy,.83 if escaping else (.77 if restored else .0),delta*.65)
		emergency.light_color=emergency.light_color.lerp(Color("#e37a5b") if escaping else Color("#ffb579"),minf(1.,delta*2.2))
		lamp.light_energy=.72*lerpf(.33,1.,smoothstep(0.,.38,charge))
		var tint:=wearing.color
		tint.a=move_toward(tint.a,maxf(pressure*.40,smoothstep(ECHO_WARN,1.,echo)*.23),delta*.55)
		wearing.color=tint

func advance_movement(local:Vector3,dt:float) -> void:
	var prior:=player.position
	var movement:=local.limit_length().rotated(Vector3.UP,yaw)
	var pace:=.84 if quiet_stride else 1.68
	player.velocity.x=move_toward(player.velocity.x,movement.x*pace,dt*11.)
	player.velocity.z=move_toward(player.velocity.z,movement.z*pace,dt*11.)
	player.velocity.y=-.15 if player.is_on_floor() else maxf(-9.,player.velocity.y-dt*9.8)
	player.move_and_slide()
	if not FloorPlan.contains(player.position,.075):
		player.position=prior
		player.velocity=Vector3.ZERO
	if player.position.y<-.5:
		player.position=SPAWN
		player.velocity=Vector3.ZERO

func _physics_process(dt:float) -> void:
	if not active or focus_paused:return
	var local:=Vector3(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),0.,float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W)))
	quiet_stride=Input.is_physical_key_pressed(KEY_SHIFT)
	advance_movement(local,dt)
	if found.has(1):advance_echo(dt,local.length_squared()>.001,quiet_stride)
	advance_escape(dt)
	advance_watcher(dt)

func can_see(from_:Vector3,to_:Vector3) -> bool:
	var query:=PhysicsRayQueryParameters3D.create(from_,to_,1,[player.get_rid()])
	return world.get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func route_to(target:Vector3) -> Vector3:
	var here:=threat.position+Vector3.UP*.78
	if can_see(here,target+Vector3.UP*.78):return target
	# Choose an open path around cloned furniture instead of walking through it.
	var points:Array[Vector3]=[threat.position,target]
	for node:Vector3 in WAYPOINTS:points.append(node)
	var costs:Dictionary={0:0.}
	var first:Dictionary={}
	var done:Dictionary={}
	for i in points.size():
		var best:=-1
		var dist:=INF
		for key:int in costs:
			if not done.has(key) and float(costs[key])<dist:
				best=key
				dist=float(costs[key])
		if best<0:break
		if best==1:return points[int(first[best])]
		done[best]=true
		for next in range(1,points.size()):
			if next==best or done.has(next):continue
			var weight:=points[best].distance_to(points[next])
			if weight<.10 or dist+weight>=float(costs.get(next,INF)):continue
			if not can_see(points[best]+Vector3.UP*.78,points[next]+Vector3.UP*.78):continue
			costs[next]=dist+weight
			first[next]=next if best==0 else first[best]
	return threat.position

func occupied_wing() -> bool:return player.position.x>3.34

func advance_echo(dt:float,moving:bool,quiet:bool) -> void:
	echo_hunt=maxf(0.,echo_hunt-dt)
	if not occupied_wing():
		echo=move_toward(echo,0.,dt*.90)
		echo_hunt=0.
	elif moving and not quiet:
		var gain:=.34 if escape_waiting() else (.26 if restored else .22)
		echo=minf(1.,echo+gain*dt)
	else:
		echo=maxf(0.,echo-dt*(.43 if quiet and moving else .69))
	if echo<.31:echo_armed=true
	if echo>=1. and echo_armed:
		echo_armed=false
		echo_hunt=5.5 if escape_waiting() else 4.5
		echo_origin=player.position
		plan_due=0.
		# The returned knock comes from the apparition, not the player.
		play_click(threat.position+Vector3.UP*.55,-12.,"drawer")

func advance_watcher(dt:float) -> void:
	if not found.has(1) or not threat.visible:return
	threat_delay=maxf(0.,threat_delay-dt)
	var look:=threat.position+Vector3.UP*1.37-camera.global_position
	var distance:=look.length()
	stalled_by_light=lamp.visible and charge>.04 and distance<4.6 and (-camera.global_basis.z).dot(look.normalized())>.925 and can_see(camera.global_position,threat.position+Vector3.UP*1.37)
	if stalled_by_light:
		charge=maxf(0.,charge-dt*.19)
	elif not lamp.visible:
		charge=minf(1.,charge+dt*.29)
	if charge<=.038:lamp.hide()
	# A telegraphed pause must protect the player from contact as well
	# as stopping the silhouette. Otherwise it can catch while frozen.
	if threat_delay>0.:
		pressure=maxf(0.,pressure-dt*.52)
		return
	var close_enough:=occupied_wing() and distance<1.16 and can_see(camera.global_position,threat.position+Vector3.UP*1.26)
	var pinned:=occupied_wing() and distance<2.55 and not stalled_by_light
	pressure=clampf(pressure+dt*(1.50 if close_enough and not stalled_by_light else (.21 if pinned else -.66)),0.,1.)
	if pressure>=1. and close_enough:
		checkpoint()
		return
	if stalled_by_light:return
	var target:=Vector3(3.70,.04,-1.17)
	if occupied_wing():
		var eyes:=threat.position+Vector3.UP*1.35
		if echo_hunt>0. and not can_see(eyes,camera.global_position) and threat.position.distance_to(echo_origin)>1.35:
			target=echo_origin
		else:
			target=player.position
	plan_due-=dt
	if plan_due<=0.:
		threat_destination=route_to(target)
		plan_due=.27
	var travel:=threat_destination-threat.position
	travel.y=0.
	if travel.length()<.12:return
	var pace:=1.45 if escape_waiting() else (1.24 if not restored else 1.10)
	if echo_hunt>0.:pace+=.57 if escape_waiting() else .41
	if not occupied_wing():pace=.82
	var next:=threat.position+travel.limit_length(dt*pace)
	var side:=travel.normalized().cross(Vector3.UP)*.17
	for offset:Vector3 in [Vector3.ZERO,side,-side]:
		if not can_see(threat.position+offset+Vector3.UP*.83,next+offset+Vector3.UP*.83):
			plan_due=0.
			return
	if next.x<3.38:return
	threat.position=next
	threat.rotation.y=atan2(travel.x,travel.z)
	step_due-=dt
	if step_due<=0. and stalk_audio.stream and distance<7.:
		step_due=.38 if echo_hunt>0. else (.53 if escape_waiting() else .70)
		stalk_audio.volume_db=lerpf(-26.,-18.,clampf(1.-distance/7.,0.,1.))
		stalk_audio.pitch_scale=.79 if restored else .88
		stalk_audio.play()

func play_click(at:Vector3,volume:float,kind:="switch") -> void:
	var source:=AudioStreamPlayer3D.new()
	source.stream=room.sounds.get(kind)
	if not source.stream:
		source.free()
		return
	source.volume_db=volume
	source.max_distance=7.
	world.add_child(source)
	source.position=at
	source.finished.connect(source.queue_free)
	source.play()

func stage_break() -> void:
	restored=false
	threat.position=ENTRY_POINTS[maxi(0,entry_index)]
	threat_destination=threat.position
	threat.show()
	threat_delay=1.4
	plan_due=0.
	breaker_handle.position.y=PANEL.y-.020
	breaker_handle.rotation.z=.30
	play_click(PANEL,-18.)

func escape_waiting() -> bool:
	return found.has(2) and escape_route.is_empty()

func advance_escape(dt:float) -> void:
	var amount:=move_toward(exit_open_fraction,0. if escape_waiting() else 1.,dt*1.53)
	if not is_equal_approx(amount,exit_open_fraction):
		exit_open_fraction=amount
		var pose:=exit_closed_pose.interpolate_with(exit_open_pose,smoothstep(0.,1.,amount))
		if exit_door_mesh.is_valid():RenderingServer.instance_set_transform(exit_door_mesh,pose)
		if is_instance_valid(exit_door_actor):exit_door_actor.global_transform=pose
	if not escape_waiting():return
	if manual_pressed and can_hold_latch():
		manual_time+=dt
		if manual_time>=MANUAL_SECONDS:release_escape("手动门闩")
	else:
		manual_pressed=false
		manual_time=move_toward(manual_time,0.,dt*2.)
	latch_handle.rotation.x=-.9*minf(1.,manual_time/MANUAL_SECONDS)

func can_hold_latch() -> bool:
	return camera.global_position.distance_to(LATCH)<1.18 and target_reachable(LATCH)

func release_escape(path:String) -> void:
	if not escape_waiting():return
	escape_route=path
	manual_pressed=false
	threat_delay=maxf(threat_delay,1.40)
	if path=="厨房继电器":
		relay_handle.rotation.z=-.65
		play_click(RELAY,-12.)
		history_text="继电器接通，卧室门松开了。走原路回电脑。"
	else:
		play_click(LATCH,-14.,"drawer")
		history_text="门闩撤开。等门让出通道，进去结案。"
	play_click(LATCH,-19.,"wood")
	update_overlay()

func second_watch() -> void:
	history_text="门闩落下。走动的回声更强了。原地停一停，或压低脚步。"
	threat_delay=maxf(threat_delay,1.35)
	plan_due=0.
	play_click(LATCH,-11.,"drawer")
	play_click(RELAY,-23.)

func checkpoint() -> void:
	fallbacks+=1
	found.erase(2)
	escape_route=""
	manual_pressed=false
	manual_time=0.
	latch_handle.rotation.x=0.
	relay_handle.rotation.z=0.
	player.position=RETREAT
	player.reset_physics_interpolation()
	player.velocity=Vector3.ZERO
	camera.look_at(Vector3(3.57,1.20,-1.17))
	yaw=camera.rotation.y
	pitch=camera.rotation.x
	pressure=.15
	echo=0.
	echo_hunt=0.
	echo_armed=true
	quiet_stride=false
	charge=1.
	lamp.show()
	stalk_audio.stop()
	stage_break()
	history_text="它停在门外。前两条记录还在；等手电回稳，再去合闸。"
	update_overlay()

func target_reachable(at:Vector3) -> bool:
	var eye:=camera.global_position
	var difference:=at-eye
	if difference.length()>2.25 or (-camera.global_basis.z).dot(difference.normalized())<.69:return false
	var query:=PhysicsRayQueryParameters3D.create(eye,at,1,[player.get_rid()])
	var hit:Dictionary=world.get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit.position.distance_to(at)<.13

func pick_target() -> int:
	var goal:=goal_index()
	if goal==ESCAPE_CHOICE:
		if can_hold_latch():return MANUAL
		return REMOTE if target_reachable(RELAY) else -1
	var at:Vector3=DESK if goal==CLUES.size() else (PANEL if goal==CLUES.size()+1 else CLUES[goal].at)
	return goal if target_reachable(at) else -1

func goal_index() -> int:
	if not found.has(0):return 0
	if not found.has(1):return 1
	if not restored:return CLUES.size()+1
	if not found.has(2):return 2
	if escape_waiting():return ESCAPE_CHOICE
	return CLUES.size()

func update_overlay() -> void:
	if not active:return
	var goal:=goal_index()
	var objective:=""
	match goal:
		ESCAPE_CHOICE:objective="卧室封锁 · 门边手动扳闩 / 厨房继电器"
		3:objective="回卧室电脑结案"
		4:objective="断电 · 找卧室移门旁的应急配电箱"
		_:objective="异常记录 %d / %d · %s"%[found.size(),CLUES.size(),CLUES[goal].where]
	for i in CLUES.size():targets[i].visible=i==goal
	targets[3].visible=goal==4
	targets[4].visible=goal==ESCAPE_CHOICE
	targets[5].visible=goal==ESCAPE_CHOICE
	targets[-1].visible=goal==3
	briefing.text="夜间校验     /     "+objective
	var warning:=""
	if found.has(1):
		warning="  手电 %d%%"%roundi(charge*100.)
		if stalled_by_light:warning+=" · 照住它，但别久留"
		elif pressure>.22:warning+=(" · 别被堵住" if escape_waiting() else " · 退回卧室")
		elif charge<.28:warning+=" · 关灯回充"
	report.text="点击游戏继续，Esc 返回电脑。" if focus_paused else history_text+warning
	echo_status.visible=found.has(1) and not focus_paused
	if echo_status.visible:
		var level:=clampi(ceili(echo*5.),0,5)
		var signal_text:="●".repeat(level)+"○".repeat(5-level)
		if not occupied_wing() and not escape_waiting():echo_status.text="卧室安全   ·   回声 "+signal_text
		elif echo_hunt>0.:echo_status.text="有人回应了  ·  离开刚才的位置"
		elif echo>=ECHO_WARN:echo_status.text="脚步有回音  ·  停步或按住 Shift  "+signal_text
		else:echo_status.text="回声 "+signal_text+"   ·   Shift 轻步"
		echo_status.modulate=Color("#ffb69f") if echo_hunt>0. or echo>=ECHO_WARN else Color.WHITE
	var selected:=pick_target()
	var task:="对准目标后按 E"
	match selected:
		MANUAL:task="按住 E  扳开门闩 · %d%%"%roundi(100.*clampf(manual_time/MANUAL_SECONDS,0.,1.))
		REMOTE:task="E  拨动厨房继电器"
		4:task="E  合上应急开关"
		3:task="E  结束校验"
		0,1,2:task="E  读取记录"
	controls.text="WASD 行走   ·   鼠标 环顾   ·   "+task+"   ·   F 手电   ·   Esc 退出"

func interact() -> void:
	var idx:=pick_target()
	if idx<0:
		history_text="看清目标后再操作。"
	elif idx==MANUAL:
		manual_pressed=true
	elif idx==REMOTE:
		release_escape("厨房继电器")
		return
	elif idx==CLUES.size():
		var exit_text:="已从%s退出校验。住宅存档未改动。"%escape_route
		close()
		room.hud.tell(exit_text)
		return
	elif idx==CLUES.size()+1:
		restored=true
		breaker_handle.position.y=PANEL.y+.023
		breaker_handle.rotation.z=-.30
		threat_delay=2.35
		pressure=maxf(0.,pressure-.24)
		play_click(PANEL,-12.)
		reveal_imprint()
		history_text="配电箱右边，灯亮之前没有这个影子。［墙里传出一声表针声］"
	else:
		found[idx]=true
		history_text=str(CLUES[idx].note)
		if idx==0:history_text+="  去厨房岛台核对水声。"
		if idx==1:
			stage_break()
			history_text="电断了。门边有应急开关。手电能挡住它；脚步太响时停下或按住 Shift。"
		if idx==2:second_watch()
	update_overlay()

func _input(event:InputEvent) -> void:
	if not active:return
	handle(event)
	get_viewport().set_input_as_handled()

func handle(event:InputEvent) -> void:
	if not active:return
	if event is InputEventKey and not event.echo:
		var key:int=event.physical_keycode if event.physical_keycode!=0 else event.keycode
		if not event.pressed:
			if key==KEY_E:manual_pressed=false
			return
		if key==KEY_ESCAPE:
			close()
			return
		if focus_paused:return
		match key:
			KEY_E:interact()
			KEY_F:
				if lamp.visible:lamp.hide()
				elif charge>.10:lamp.show()
				else:history_text="手电过热，关着等它恢复。"
	elif event is InputEventMouseMotion and not focus_paused:
		yaw-=event.relative.x*.0027
		pitch=clampf(pitch-event.relative.y*.0027,-1.26,1.26)
		camera.rotation=Vector3(pitch,yaw,0.)
	elif event is InputEventMouseButton and focus_paused and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		focus_paused=false
		Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
		update_overlay()

func _notification(what:int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and active:
		focus_paused=true
		manual_pressed=false
		if player:player.velocity=Vector3.ZERO
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
		update_overlay()

func close() -> void:
	if not active:return
	active=false
	set_process(false)
	set_physics_process(false)
	for rid in geometry:RenderingServer.free_rid(rid)
	geometry.clear()
	for sound in paused_audio:
		if is_instance_valid(sound):sound.stream_paused=false
	paused_audio.clear()
	if is_instance_valid(surface):
		surface.hide()
		surface.queue_free()
	if is_instance_valid(view):
		view.render_target_update_mode=SubViewport.UPDATE_DISABLED
		view.queue_free()
	targets.clear()
	room.get_viewport().disable_3d=original_3d
	room.process_mode=original_mode
	room.set_mode("computer")
	room.screen_view.render_target_update_mode=SubViewport.UPDATE_ONCE

func _exit_tree() -> void:
	for rid in geometry:RenderingServer.free_rid(rid)
	geometry.clear()
