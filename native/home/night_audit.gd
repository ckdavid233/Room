extends Node
## The computer's unsettling copy is a separate raster world, not a save.
const FloorPlan=preload("res://home/floorplan.gd")
const SPAWN:=Vector3(.99,.04,-.46)
const DESK:=Vector3(1.762,1.196,-2.47)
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
var outline_font:=SystemFont.new()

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
	history_text="发现三项异常，然后回到卧室电脑。"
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
	make_marker(DESK,"电脑",Color("#d9c0a1"))
	targets[-1].hide()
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
	for key in ROOMS_OPEN:
		var item:Dictionary=room.home.leaves[key]
		var leaf:Node3D=item.model
		opened[leaf.get_instance_id()]=leaf.get_parent_node_3d().global_transform*room.home.leaf_pose(key,1.)
		doors[item.body.get_instance_id()]=opened[leaf.get_instance_id()]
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

func advance_movement(local:Vector3,dt:float) -> void:
	var prior:=player.position
	var movement:=local.limit_length().rotated(Vector3.UP,yaw)
	player.velocity.x=move_toward(player.velocity.x,movement.x*1.68,dt*11.)
	player.velocity.z=move_toward(player.velocity.z,movement.z*1.68,dt*11.)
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
	advance_movement(local,dt)

func target_reachable(at:Vector3) -> bool:
	var eye:=camera.global_position
	var difference:=at-eye
	if difference.length()>2.25 or (-camera.global_basis.z).dot(difference.normalized())<.69:return false
	var query:=PhysicsRayQueryParameters3D.create(eye,at,1,[player.get_rid()])
	var hit:Dictionary=world.get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit.position.distance_to(at)<.13

func pick_target() -> int:
	if found.size()==CLUES.size():
		return CLUES.size() if target_reachable(DESK) else -1
	var best:=-1
	var nearest:=9.
	for i in CLUES.size():
		if found.has(i) or not target_reachable(CLUES[i].at):continue
		var gap:=camera.global_position.distance_to(CLUES[i].at)
		if gap<nearest:best=i;nearest=gap
	return best

func update_overlay() -> void:
	if not active:return
	var count:=found.size()
	var objective:="回卧室电脑结案" if count==CLUES.size() else "异常记录 %d / %d"%[count,CLUES.size()]
	if count<CLUES.size():
		for i in CLUES.size():
			if not found.has(i):
				objective+="   ·   建议去 "+str(CLUES[i].where)
				break
	briefing.text="夜间校验     /     "+objective
	report.text="点击游戏继续，Esc 返回电脑。" if focus_paused else history_text
	var selected:=pick_target()
	var task:="E  读取记录" if selected>=0 and selected<CLUES.size() else ("E  结束校验" if selected==CLUES.size() else "对准编号后按 E")
	controls.text="WASD 行走   ·   鼠标 环顾   ·   "+task+"   ·   F 手电   ·   Esc 退出"

func interact() -> void:
	var idx:=pick_target()
	if idx<0:
		history_text="走近编号并把准星对准它。"
	elif idx==CLUES.size():
		close()
		room.hud.tell("夜间校验已结束。屋里还是原来的样子。")
		return
	else:
		found[idx]=true
		targets[idx].hide()
		history_text=str(CLUES[idx].note)
		if found.size()==CLUES.size():
			history_text+="  回到卧室电脑，按 E 结案。"
			targets[-1].show()
	update_overlay()

func _input(event:InputEvent) -> void:
	if not active:return
	handle(event)
	get_viewport().set_input_as_handled()

func handle(event:InputEvent) -> void:
	if not active:return
	if event is InputEventKey and event.pressed and not event.echo:
		var key:int=event.physical_keycode if event.physical_keycode!=0 else event.keycode
		if key==KEY_ESCAPE:
			close()
			return
		if focus_paused:return
		match key:
			KEY_E:interact()
			KEY_F:lamp.visible=not lamp.visible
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
