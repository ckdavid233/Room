extends Node
## The computer's second copy of the apartment: sound-led, never a chase.
const FloorPlan=preload("res://home/floorplan.gd")
const SPAWN:=Vector3(.99,.04,-.46)
const DESK:=Vector3(1.762,1.196,-2.47)
const PANEL:=Vector3(3.55,1.20,-1.65)
const BREAKER_OFF:=PANEL+Vector3(.057,-.020,0.)
const BREAKER_ON:=PANEL+Vector3(.057,.026,0.)
const IMPRINT_AT:=Vector3(3.581,0.,-1.975)
const CLOCK:=0
const BOWL:=1
const POWER:=2
const LISTEN:=3
const RECORD:=4
const RETURN:=5
const HEAR_BASE:=10
const KEY_BASE:=20
const ROOMS_OPEN:=["door","bathdoor"]
const TONE_AT:=[Vector3(-1.08,1.12,-1.69),Vector3(5.24,1.12,-3.14),Vector3(6.75,.55,1.20)]
const WHERE:=["卧室 · 床头钟","厨房 · 岛台上的空碗","客厅 · 茶几旁的小喇叭"]
const TONE_NAME:=["低音","中音","高音"]
const TONE_PATH:=["low","middle","high"]
const TINTS:=[Color("#d8aa86"),Color("#c7dec2"),Color("#bbcdee")]
const CONSOLE_AT:=Vector3(6.765,.489,1.656)
const BUTTON_AT:=[Vector3(6.880,.557,1.784),Vector3(6.880,.557,1.656),Vector3(6.880,.557,1.528)]
const AUDIO_BASE:="res://audio/night_echo_"
var room
var active:=false
var stage:=CLOCK
var original_mode:Node.ProcessMode
var original_3d:=false
var surface:CanvasLayer
var view:SubViewport
var world:Node3D
var camera:Camera3D
var player:CharacterBody3D
var lamp:SpotLight3D
var environment:Environment
var briefing:Label
var report:Label
var controls:Label
var note_panel:Label
var sequence_hud:Label
var focus_paused:=false
var notes_open:=false
var yaw:=0.
var pitch:=0.
var targets:Array[Label3D]=[]
var geometry:Array[RID]=[]
var paused_audio:Array[Node]=[]
var history_text:=""
var status_due:=0.
var room_lights:Array[OmniLight3D]=[]
var base_power:Array[float]=[]
var emergency:OmniLight3D
var breaker_handle:MeshInstance3D
var breaker_led:StandardMaterial3D
var tone_dials:Array[MeshInstance3D]=[]
var dial_materials:Array[StandardMaterial3D]=[]
var wall_imprint:Node3D
var imprint_ink:StandardMaterial3D
var imprint_time:=0.
var clock_tick:AudioStreamPlayer3D
var clock_readout:Label3D
var cue:AudioStreamPlayer3D
var music:AudioStreamPlayer
var note_files:Array[AudioStream]=[]
var tone_notes:Dictionary={}
var answer:Array[int]=[]
var entered:Array[int]=[]
var ending_cooldown:=0.
var exit_ready:=false
var last_low:=-1
var restored:=false
var outline_font:=SystemFont.new()

func setup(game) -> void:
	room=game
	process_mode=Node.PROCESS_MODE_ALWAYS
	outline_font.font_names=PackedStringArray(["Microsoft YaHei UI","SimSun","Segoe UI"])
	set_physics_process(false)
	set_process(false)

func open() -> void:
	if active or not room or not room.ready_for_play or room.mode!="computer":return
	targets.clear()
	tone_dials.clear()
	dial_materials.clear()
	tone_notes.clear()
	entered.clear()
	note_files.clear()
	var first:=randi_range(0,2)
	if first==last_low:first=(first+1)%3
	last_low=first
	answer.assign([first,(first+2)%3,(first+1)%3])
	stage=CLOCK
	history_text="02:17。停了很久的床头钟又走了一格。先到床边看看。"
	restored=false
	room_lights.clear()
	base_power.clear()
	imprint_time=0.
	focus_paused=false
	notes_open=false
	status_due=0.
	ending_cooldown=0.
	exit_ready=false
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
	report.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	report.offset_left=28.
	report.offset_right=-28.
	report.offset_top=52.
	report.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	note_panel=make_label(Vector2(28,86),15,Color("#efdcab"))
	note_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	note_panel.offset_left=28.
	note_panel.offset_right=-28.
	note_panel.offset_top=89.
	note_panel.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	note_panel.add_theme_color_override("font_shadow_color",Color("#12121a"))
	note_panel.add_theme_constant_override("shadow_outline_size",4)
	note_panel.hide()
	sequence_hud=make_label(Vector2(0.,0.),15,Color("#efdcab"))
	sequence_hud.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	sequence_hud.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	sequence_hud.offset_left=-330.
	sequence_hud.offset_right=330.
	sequence_hud.offset_top=-85.
	sequence_hud.offset_bottom=-54.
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
	environment=env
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
	make_marker(TONE_AT[0]+Vector3(0.,.12,0.),"床头钟",TINTS[0])
	make_marker(TONE_AT[1]+Vector3(0.,.17,0.),"空碗",TINTS[1])
	make_marker(TONE_AT[2]+Vector3(0.,.16,0.),"小喇叭",TINTS[2])
	make_marker(PANEL+Vector3(.085,.222,0.),"应急开关",Color("#f3cc85"))
	make_marker(CONSOLE_AT+Vector3(0.,.25,0.),"回声记录仪",Color("#c6d6bb"))
	make_marker(DESK+Vector3(0.,.12,0.),"电脑",Color("#d9c0a1"))
	for i in range(1,targets.size()):targets[i].hide()
	build_breaker()
	build_recorder()
	build_stations()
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
	configure_audio()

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

func sample(name_:String) -> AudioStream:
	var file:=AUDIO_BASE+name_+".ogg"
	if ResourceLoader.exists(file):return ResourceLoader.load(file) as AudioStream
	return null

func configure_audio() -> void:
	for name_:String in TONE_PATH:note_files.append(sample(name_))
	cue=AudioStreamPlayer3D.new()
	world.add_child(cue)
	cue.max_distance=5.
	cue.unit_size=1.45
	cue.volume_db=-4.
	music=AudioStreamPlayer.new()
	world.add_child(music)
	music.stream=sample("room_tone")
	music.volume_db=-4.
	if music.stream is AudioStreamOggVorbis:
		music.stream=music.stream.duplicate()
		music.stream.loop=true
	if music.stream and room.s.sound:music.play()
	clock_tick=AudioStreamPlayer3D.new()
	clock_tick.stream=preload("res://clock/tick.ogg")
	clock_tick.volume_db=-31.
	clock_tick.max_distance=4.2
	clock_tick.unit_size=1.1
	world.add_child(clock_tick)
	clock_tick.position=TONE_AT[CLOCK]+Vector3.UP*.10
	clock_tick.finished.connect(clock_tick.play.bind(0.))
	if room.s.sound:clock_tick.play()

func use_note(index:int,at:Vector3) -> void:
	cue.stop()
	cue.stream=note_files[index]
	cue.position=at
	if cue.stream and room.s.sound:cue.play()

func play_ending() -> void:
	if music.playing:music.stop()
	music.stream=sample("resolved")
	music.volume_db=-3.
	if music.stream and room.s.sound:music.play()

func ink(tint:Color,rough:=.55,radiance:=0.) -> StandardMaterial3D:
	var material:=StandardMaterial3D.new()
	material.albedo_color=tint
	material.roughness=rough
	if radiance>0.:
		material.emission_enabled=true
		material.emission=tint
		material.emission_energy_multiplier=radiance
	return material

func nameplate(at:Vector3,value:String,tint:Color,height:float) -> Label3D:
	var printed:=Label3D.new()
	printed.text=value
	printed.font=outline_font
	printed.font_size=48
	printed.outline_size=3
	printed.outline_modulate=Color("#1c1512")
	printed.modulate=tint
	printed.pixel_size=height/48.
	printed.rotation.y=PI*.5
	world.add_child(printed)
	printed.position=at
	return printed

func build_breaker() -> void:
	var cabinet:=ink(Color("#414951"),.49)
	var rim:=ink(Color("#877e64"),.43)
	var color_:=ink(Color("#b88d5e"),.43,.42)
	block_visual(world,PANEL,Vector3(.069,.316,.277),cabinet)
	block_visual(world,PANEL+Vector3(.034,0.,0.),Vector3(.013,.282,.243),rim)
	block_visual(world,PANEL+Vector3(.044,-.004,0.),Vector3(.013,.170,.173),cabinet)
	var gap:=PANEL+Vector3(.051,.003,0.)
	block_visual(world,gap,Vector3(.009,.126,.037),ink(Color("#25292d"),.64))
	breaker_handle=block_visual(world,BREAKER_OFF,Vector3(.028,.073,.089),color_)
	breaker_handle.rotation.z=.25
	nameplate(PANEL+Vector3(.044,.104,0.),"应急电源",Color("#f3e4bc"),.032)
	breaker_led=ink(Color("#bd7844"),.32,.50)
	block_visual(world,PANEL+Vector3(.049,.035,.076),Vector3(.013,.021,.021),breaker_led)
	emergency=OmniLight3D.new()
	emergency.light_color=Color("#ffb579")
	emergency.light_energy=0.
	emergency.omni_range=2.85
	world.add_child(emergency)
	emergency.position=PANEL+Vector3(.37,.49,.10)

func build_stations() -> void:
	var polymer:=ink(Color("#464642"),.79)
	var dial:=ink(Color("#171e22"),.42)
	var clock:Vector3=TONE_AT[0]
	block_visual(world,clock+Vector3(-.025,-.033,0.),Vector3(.117,.129,.237),polymer)
	block_visual(world,clock+Vector3(.037,-.031,0.),Vector3(.011,.089,.208),dial)
	clock_readout=nameplate(clock+Vector3(.044,-.026,0.),"02:16",Color("#c09f76"),.055)
	block_visual(world,clock+Vector3(-.049,-.112,0.),Vector3(.181,.027,.242),polymer)
	var bowl:Vector3=TONE_AT[1]
	var enamel:=ink(Color("#a8b1a5"),.56)
	var inset:=ink(Color("#626f6c"),.59)
	var shell:=CylinderMesh.new()
	shell.radial_segments=24
	shell.top_radius=.109
	shell.bottom_radius=.066
	shell.height=.070
	var object:=MeshInstance3D.new()
	object.mesh=shell
	object.material_override=enamel
	world.add_child(object)
	object.position=bowl+Vector3(0.,-.125,0.)
	var bed:=CylinderMesh.new()
	bed.radial_segments=24
	bed.top_radius=.094
	bed.bottom_radius=.094
	bed.height=.002
	var inside:=MeshInstance3D.new()
	inside.mesh=bed
	inside.material_override=inset
	world.add_child(inside)
	inside.position=bowl+Vector3(0.,-.088,0.)
	var rim:=TorusMesh.new()
	rim.inner_radius=.095
	rim.outer_radius=.109
	rim.rings=24
	rim.ring_segments=8
	var lip:=MeshInstance3D.new()
	lip.mesh=rim
	lip.material_override=enamel
	world.add_child(lip)
	lip.position=bowl+Vector3(0.,-.085,0.)
	var speaker:Vector3=TONE_AT[2]
	block_visual(world,speaker+Vector3(-.045,-.072,0.),Vector3(.179,.182,.202),polymer)
	block_visual(world,speaker+Vector3(.047,-.070,0.),Vector3(.010,.152,.181),dial)
	for j in 5:
		block_visual(world,speaker+Vector3(.054,-.120+float(j)*.021,0.),Vector3(.004,.003,.145),polymer)
	block_visual(world,speaker+Vector3(.054,-.010,.057),Vector3(.007,.013,.014),ink(Color("#bb815a"),.46,.24))

func build_recorder() -> void:
	var wood:=ink(Color("#523a30"),.69)
	var metal:=ink(Color("#524b3d"),.44)
	var face:=ink(Color("#232824"),.73)
	block_visual(world,CONSOLE_AT,Vector3(.362,.141,.461),wood)
	block_visual(world,CONSOLE_AT+Vector3(.180,.007,0.),Vector3(.018,.118,.443),metal)
	block_visual(world,CONSOLE_AT+Vector3(.003,.073,0.),Vector3(.320,.012,.419),face)
	var title:=nameplate(CONSOLE_AT+Vector3(.190,.006,0.),"回声记录仪",Color("#f1ddba"),.032)
	title.pixel_size=.0010
	for i in 3:
		var at:Vector3=BUTTON_AT[i]
		var cap:=ink(TINTS[i],.53,.12)
		dial_materials.append(cap)
		var tile:=block_visual(world,at+Vector3(0.,.004,0.),Vector3(.074,.041,.091),cap)
		tone_dials.append(tile)
		var sign:=nameplate(at+Vector3(.025,.031,0.),TONE_NAME[i],TINTS[i],.025)
		sign.rotation.x=-.9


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
	if room.s.sound:tick.play()
	else:tick.queue_free()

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
	marker.font_size=46
	marker.outline_size=5
	marker.modulate=tint
	marker.outline_modulate=Color("#211a13")
	marker.pixel_size=.00165
	marker.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	marker.visibility_range_begin=1.05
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

func play_click(at:Vector3,volume:float,kind:="switch") -> void:
	if not room.s.sound:return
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

func _process(delta:float) -> void:
	status_due-=delta
	if status_due<=0.:
		status_due=.10
		resize_view()
		update_overlay()
	if not active or focus_paused:return
	advance_imprint(delta)
	var black:=stage==POWER
	var resolved:=stage==RETURN
	var target_ambient:=.095 if black else (.29 if resolved else (.16 if restored else .20))
	environment.ambient_light_energy=move_toward(environment.ambient_light_energy,target_ambient,delta*.085)
	var power:=.07 if black else (.94 if resolved else (.50 if restored else 1.))
	for i in room_lights.size():
		room_lights[i].light_energy=move_toward(room_lights[i].light_energy,base_power[i]*power,delta*.23)
	emergency.light_energy=move_toward(emergency.light_energy,.75 if restored else .0,delta*.63)
	if resolved and not exit_ready:
		ending_cooldown=maxf(0.,ending_cooldown-delta)
		if ending_cooldown<=0.:exit_ready=true

func advance_movement(local:Vector3,dt:float) -> void:
	var prior:=player.position
	var movement:=local.limit_length().rotated(Vector3.UP,yaw)
	player.velocity.x=move_toward(player.velocity.x,movement.x*1.60,dt*10.)
	player.velocity.z=move_toward(player.velocity.z,movement.z*1.60,dt*10.)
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

func target_reachable(at:Vector3,dot_threshold:=.89,limit:=2.15) -> bool:
	var eye:=camera.global_position
	var difference:=at-eye
	if difference.length()>limit or (-camera.global_basis.z).dot(difference.normalized())<dot_threshold:return false
	var query:=PhysicsRayQueryParameters3D.create(eye,at,1,[player.get_rid()])
	var hit:Dictionary=world.get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit.position.distance_to(at)<.105

func active_button() -> int:
	var eye:=camera.global_position
	var forward:Vector3=-camera.global_basis.z
	var nearest:=-1
	var miss:=.072
	for i in 3:
		var at:Vector3=tone_dials[i].position
		var delta:=at-eye
		var dot_:float=delta.dot(forward)
		var off:float=(delta-forward*dot_).length()
		if dot_>0. and off<miss and target_reachable(at,.982,2.0):
			miss=off
			nearest=i
	return nearest

func pick_target() -> int:
	match stage:
		CLOCK:return CLOCK if target_reachable(TONE_AT[0]) else -1
		BOWL:return BOWL if target_reachable(TONE_AT[1]) else -1
		POWER:return POWER if target_reachable(breaker_handle.position,.975,1.74) else -1
		LISTEN,RECORD:
			if stage==RECORD:
				var key:=active_button()
				if key>=0:return KEY_BASE+key
			var selected:=-1
			var best:=.91
			for i in 3:
				var at:Vector3=TONE_AT[i]
				var angle:float=(-camera.global_basis.z).dot((at-camera.global_position).normalized())
				if angle>best and target_reachable(at,.91):
					best=angle
					selected=HEAR_BASE+i
			return selected
		RETURN:
			if exit_ready and target_reachable(DESK):return RETURN
	return -1

func note_text(i:int) -> String:
	match i:
		0:return "钟背贴着：先听「%s」，再等「%s」。"%[TONE_NAME[answer[0]],TONE_NAME[answer[1]]]
		1:return "碗底写着：「%s」后面紧跟「%s」。"%[TONE_NAME[answer[1]],TONE_NAME[answer[2]]]
		_:return "喇叭背面：每个音只按一次。我来得晚，给我留最后一小节。"

func update_overlay() -> void:
	if not active:return
	var objective:=""
	match stage:
		CLOCK:objective="去卧室床头看看"
		BOWL:objective="查看厨房岛台上的空碗"
		POWER:objective="拉下的开关在卧室移门外侧 · 对准琥珀色扳片"
		LISTEN:objective="核对三处声音记录   %d/3"%tone_notes.size()
		RECORD:objective="把缺失的一小节还给客厅记录仪"
		RETURN:objective="回卧室电脑结案"
	briefing.text="夜间校验  /  "+objective
	report.text="点击画面继续，Esc 返回电脑。" if focus_paused else history_text
	note_panel.visible=notes_open and stage>=LISTEN and not focus_paused
	if note_panel.visible:
		var lines:=PackedStringArray()
		for i in 3:lines.append(str(tone_notes.get(i,WHERE[i]+"：尚未校验")))
		note_panel.text="抄录在手记上
"+"
".join(lines)
	sequence_hud.visible=stage==RECORD and not focus_paused
	if sequence_hud.visible:
		var slots:=PackedStringArray(["＿","＿","＿"])
		for i in entered.size():slots[i]=TONE_NAME[entered[i]]
		sequence_hud.text="已录入  "+("　/　".join(slots))+"    ·    Q 清空"
	for i in 3:
		targets[i].visible=(i==0 and stage==CLOCK) or (i==1 and stage==BOWL) or (stage==LISTEN and not tone_notes.has(i))
	targets[3].visible=stage==POWER
	targets[4].visible=stage==RECORD
	targets[5].visible=stage==RETURN and exit_ready
	var selected:=pick_target()
	if selected==POWER:targets[3].hide()
	if selected>=KEY_BASE:targets[4].hide()
	var key_hint:="对准目标"
	if selected in [CLOCK,BOWL]:key_hint="E 查看"
	if selected==POWER:key_hint="E 合上应急开关"
	if selected>=HEAR_BASE and selected<HEAR_BASE+3:key_hint=("E 重听" if tone_notes.has(selected-HEAR_BASE) else "E 核对声音")+" · "+TONE_NAME[selected-HEAR_BASE]
	if selected>=KEY_BASE:key_hint="E 输入"+TONE_NAME[selected-KEY_BASE]
	if selected==RETURN:key_hint="E 结束校验"
	controls.text="WASD 行走  ·  "+key_hint+"  ·  F 手电  ·  Esc 退出"+("  ·  R 手记" if stage>=LISTEN else "")

func press_tape(i:int) -> void:
	var tile:=tone_dials[i]
	tile.position.y=BUTTON_AT[i].y-.005
	create_tween().tween_property(tile,"position:y",BUTTON_AT[i].y+.004,.20)
	use_note(i,tile.position)
	entered.append(i)
	dial_materials[i].emission_energy_multiplier=.36
	if entered.size()<3:return
	var success:=entered==answer
	entered.clear()
	for m in dial_materials:m.emission_energy_multiplier=.12
	if success:
		stage=RETURN
		exit_ready=false
		ending_cooldown=3.2
		notes_open=false
		cue.stop()
		play_ending()
		history_text="［三声在走廊尽头连成一句］录音最后说：没事，我到家了。"
	else:
		history_text="［走带停了］这一遍没有接上。顺序已清空，按 R 看手记后可重试。"

func interact() -> void:
	var idx:=pick_target()
	if idx<0:return
	if idx==CLOCK:
		stage=BOWL
		clock_readout.text="02:17"
		history_text="02:17 又走了一格。钟背写着：去厨房听空碗，那里收过一卷带。"
	elif idx==BOWL:
		stage=POWER
		clock_tick.stop()
		clock_readout.modulate=Color("#62544b")
		play_click(TONE_AT[1],-27.,"drawer")
		history_text="［屋里的电流声一点点停了］先用门边的应急开关。"
	elif idx==POWER:
		stage=LISTEN
		restored=true
		breaker_handle.position=BREAKER_ON
		breaker_handle.rotation.z=-.29
		breaker_led.albedo_color=Color("#d7c297")
		breaker_led.emission=breaker_led.albedo_color
		play_click(breaker_handle.position,-17.)
		reveal_imprint()
		history_text="灯亮前，配电箱右边没有这道影子。［墙里传出一声表针响］"
	elif idx==RETURN:
		close()
		room.hud.tell("夜间校验已结束。「我到家了。」住宅存档未改动。")
		return
	elif idx>=KEY_BASE:
		press_tape(idx-KEY_BASE)
	elif idx>=HEAR_BASE:
		var i:=idx-HEAR_BASE
		var note:=note_text(i)
		tone_notes[i]=note
		use_note(i,TONE_AT[i])
		history_text="［"+TONE_NAME[i]+"］"+note
		if tone_notes.size()==3 and stage==LISTEN:
			stage=RECORD
			notes_open=true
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
			KEY_R:
				if stage>=LISTEN:
					notes_open=not notes_open
					update_overlay()
			KEY_Q:
				if stage==RECORD:
					entered.clear()
					for m in dial_materials:m.emission_energy_multiplier=.12
					update_overlay()
	elif event is InputEventMouseMotion and not focus_paused:
		yaw-=event.relative.x*.0027
		pitch=clampf(pitch-event.relative.y*.0027,-1.26,1.26)
		camera.rotation=Vector3(pitch,yaw,0.)
	elif event is InputEventMouseButton and focus_paused and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		focus_paused=false
		if music:music.stream_paused=false
		if cue:cue.stream_paused=false
		if clock_tick:clock_tick.stream_paused=false
		Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
		update_overlay()

func _notification(what:int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and active:
		focus_paused=true
		if player:player.velocity=Vector3.ZERO
		if music:music.stream_paused=true
		if cue:cue.stream_paused=true
		if clock_tick:clock_tick.stream_paused=true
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
	if music:music.stop()
	if cue:cue.stop()
	if clock_tick:clock_tick.stop()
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
