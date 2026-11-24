extends Node3D

const GLASS=preload("res://atmosphere/rain_glass.gdshader")
const RAIN=preload("res://atmosphere/rain_streak.gdshader")
var room
var transom:=Node3D.new()
var lever:=Node3D.new()
var glass:Array[MeshInstance3D]=[]
var wet_mats:Array[ShaderMaterial]=[]
var showers:=MultiMeshInstance3D.new()
var streak_mat:=ShaderMaterial.new()
var rain_sound:=AudioStreamPlayer3D.new()
var outside_bus:AudioEffectLowPassFilter
var rainfall:=0.
var vent:=0.
var cloth_clock:=0.
var motion_accum:=0.
var active:=false
var dry_mat:=StandardMaterial3D.new()

func setup(game) -> void:
	room=game
	add_child(transom)
	transom.position=Vector3(-3.21,2.558,-.075)
	var iron:StandardMaterial3D=room.props.material("485752",.41,.54)
	var brass:StandardMaterial3D=room.props.material("a68f63",.35,.77)
	dry_mat.albedo_color=Color(.58,.72,.75,.019)
	dry_mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	dry_mat.roughness=.13
	dry_mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	for i in 2:
		var z:float=-.77 if i==0 else .77
		make_pane(self,Vector3(-3.218,1.506,-.075+z),Vector2(1.50,1.30),float(i)*.474)
		make_pane(transom,Vector3(0,-.195,z),Vector2(1.48,.365),.23+float(i))
		for edge in [-1,1]:
			room.props.visual(transom,room.props.box_model(Vector3(.027,.373,.018)),iron,Vector3(0,-.195,z+edge*.745))
		room.props.visual(transom,room.props.box_model(Vector3(.031,.018,1.51)),iron,Vector3(0,-.378,z))
		for k in [-.42,.42]:
			var hinge:MeshInstance3D=room.props.visual(transom,room.props.cylinder(.014,.014,.053),brass,Vector3(.012,-.012,z+k))
			hinge.rotation.x=PI/2
	var latch:=StaticBody3D.new()
	add_child(latch)
	latch.position=Vector3(-3.008,1.49,1.21)
	latch.set_meta("action","transom")
	room.props.visual(latch,room.props.box_model(Vector3(.035,.090,.041)),brass,Vector3.ZERO)
	latch.add_child(lever)
	lever.position.x=.029
	room.props.visual(lever,room.props.box_model(Vector3(.026,.098,.014)),iron,Vector3(.010,.037,0))
	var pick:=BoxShape3D.new()
	pick.size=Vector3(.110,.19,.17)
	room.props.collision(latch,pick,Vector3(.015,.018,0))
	make_shower()
	make_audio()
	rainfall=float(room.s.weather)
	vent=float(room.s.vent)
	active=true
	update_appearance()

func make_pane(parent:Node3D,at:Vector3,dimensions:Vector2,seed_:float) -> void:
	var geo:=QuadMesh.new()
	geo.size=dimensions
	var pane:MeshInstance3D=room.props.visual(parent,geo,dry_mat,at)
	pane.rotation.y=PI/2
	pane.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pane.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	var wet:=ShaderMaterial.new()
	wet.shader=GLASS
	wet.set_shader_parameter("beads",preload("res://atmosphere/rain-beads.png"))
	wet.set_shader_parameter("metres",dimensions)
	wet.set_shader_parameter("phase",seed_)
	glass.append(pane)
	wet_mats.append(wet)

func make_shower() -> void:
	add_child(showers)
	showers.name="ExteriorRain"
	showers.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	showers.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	var mesh:=QuadMesh.new()
	mesh.size=Vector2(.0055,.130)
	streak_mat.shader=RAIN
	mesh.material=streak_mat
	var instances:=MultiMesh.new()
	instances.transform_format=MultiMesh.TRANSFORM_3D
	instances.use_custom_data=true
	instances.mesh=mesh
	instances.instance_count=650
	var rng:=RandomNumberGenerator.new()
	rng.seed=731
	for i in instances.instance_count:
		var at:=Vector3(rng.randf_range(-8.8,-3.51),rng.randf_range(-.6,1.45),rng.randf_range(-4.5,4.6))
		var basis_:=Basis(Vector3.UP,PI/2)*Basis(Vector3.BACK,.075)
		instances.set_instance_transform(i,Transform3D(basis_,at))
		instances.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),rng.randf(),1))
	instances.custom_aabb=AABB(Vector3(-9,-3,-6),Vector3(7,11,12))
	showers.multimesh=instances

func make_audio() -> void:
	var bus:=AudioServer.get_bus_index("Courtyard")
	if bus<0:
		AudioServer.add_bus()
		bus=AudioServer.bus_count-1
		AudioServer.set_bus_name(bus,"Courtyard")
		AudioServer.set_bus_send(bus,"Room")
		outside_bus=AudioEffectLowPassFilter.new()
		AudioServer.add_bus_effect(bus,outside_bus)
	else:
		outside_bus=AudioServer.get_bus_effect(bus,0) as AudioEffectLowPassFilter
	add_child(rain_sound)
	rain_sound.bus="Courtyard"
	rain_sound.position=Vector3(-3.22,1.92,-.12)
	rain_sound.unit_size=2.3
	rain_sound.max_distance=13.
	rain_sound.stream=preload("res://audio/rain.ogg")
	rain_sound.stream.loop=true

func toggle_vent() -> void:
	room.s.vent=not room.s.vent
	room.visitor.disturb()
	room.sfx("switch",lever.global_position)
	room.hud.tell("上悬窗已打开，能听清院子里的声音。" if room.s.vent else "上悬窗已关好。")
	room.save_game()

func weather_for(hour:int,day:int) -> int:
	match int(room.s.forecast):
		1:return 0
		2:return 1
	return 1 if posmod(day*5+hour*3,9) in [0,3,4] else 0

func panorama(hour:int) -> Texture2D:
	return load("res://surfaces/courtyard-rain-night.jpg" if hour==3 else "res://surfaces/courtyard-rain.hdr")

func apply_weather_light() -> void:
	if not active or room.s.weather!=1:return
	room.sun.light_energy*=.19
	room.sun.light_color=Color("#dce6ef") if room.s.hour<3 else Color("#acbfe2")
	room.env.ambient_light_color=Color("#c5d4df") if room.s.hour<3 else Color("#8897b4")
	room.env.background_energy_multiplier*=.69
	room.env.ambient_light_energy*=1.14

func apply_fills() -> void:
	if not active or room.s.weather!=1:return
	room.sky_fill.light_color=Color("#bbd3e5")
	room.sky_fill.light_energy*=.88
	room.wall_fill.light_energy*=.85

func update_appearance() -> void:
	var wet:=rainfall>.008
	for i in glass.size():
		# The clear opening has no transparent surface to sort or include in RT
		# acceleration structures. Only rain calls for the refractive pass.
		glass[i].visible=wet
		if wet:
			if glass[i].material_override!=wet_mats[i]:glass[i].material_override=wet_mats[i]
			wet_mats[i].set_shader_parameter("wetness",rainfall)
	showers.visible=wet
	streak_mat.set_shader_parameter("strength",rainfall)
	streak_mat.set_shader_parameter("tint",Color("#9fb8c9") if room.s.hour!=3 else Color("#7189a7"))
	transom.rotation.z=-.415*smoothstep(0.,1.,vent)
	lever.rotation.x=-1.20*smoothstep(0.,1.,vent)
	if outside_bus:outside_bus.cutoff_hz=lerpf(1350.,7300.,vent)
	rain_sound.volume_db=linear_to_db(maxf(.0001,rainfall*lerpf(.24,.83,vent)))
	if wet and not rain_sound.playing and DisplayServer.get_name()!="headless":rain_sound.play()
	if not wet and rain_sound.playing:rain_sound.stop()

func _process(delta:float) -> void:
	if not active:return
	var target_wet:float=room.s.weather
	var target_vent:=float(room.s.vent)
	if rainfall!=target_wet or vent!=target_vent:
		rainfall=move_toward(rainfall,target_wet,delta*.57)
		vent=move_toward(vent,target_vent,delta*1.10)
		update_appearance()
		room.refresh_audio()
	if vent>.001:
		cloth_clock+=delta*(1.12+.31*rainfall)
		motion_accum+=delta
		if motion_accum>.041:
			motion_accum=0
			room.finish.breeze(cloth_clock,vent)
	elif cloth_clock!=0:
		cloth_clock=0
		room.finish.breeze(0,0)
