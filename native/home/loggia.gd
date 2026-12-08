extends Node3D
## Glazing, the exterior sound aperture and the boards share the courtyard weather.
var home
var glass:Array[MeshInstance3D]=[]
var spray:=MultiMeshInstance3D.new()
var impacts:=MultiMeshInstance3D.new()
var lamp:=OmniLight3D.new()
var rain:=AudioStreamPlayer3D.new()
var lowpass:=AudioEffectLowPassFilter.new()
var wet:=-1.
var aperture:=-1.
var timer:=0.
func setup(h) -> void:
	home=h
	home.d.merge({"lantern":false},false)
	add_child(lamp);lamp.position=Vector3(7.98,.81,4.29)
	lamp.light_color=Color("#ffbc74");lamp.light_size=.030;lamp.omni_range=2.45;lamp.shadow_enabled=true
	set_lantern()
	for x in [4.879,7.75]:
		pane(self,Vector3(x,1.641,3.174),Vector2(1.366,1.766),x)
	pane(h.item("LoggiaDoor"),Vector3(0,1.13,-.008),Vector2(1.31,2.11),1.45)
	pane(self,Vector3(5.995,1.95,-5.565),Vector2(1.225,1.24),.61)
	pane(self,Vector3(.471,2.18,-4.54),Vector2(1.24,.85),2.43,PI/2)
	var rain_mesh:=QuadMesh.new()
	rain_mesh.size=Vector2(.0045,.103)
	rain_mesh.material=h.room.air.streak_mat
	var batch:=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_custom_data=true
	batch.mesh=rain_mesh
	batch.instance_count=440
	var rng:=RandomNumberGenerator.new();rng.seed=744
	for i in batch.instance_count:
		var at:=Vector3(rng.randf_range(3.48,9.03),rng.randf_range(-.44,1.26),rng.randf_range(3.45,6.90))
		batch.set_instance_transform(i,Transform3D(Basis(Vector3.UP,rng.randf_range(-.45,.45)),at))
		batch.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),rng.randf(),1.))
	batch.custom_aabb=AABB(Vector3(3.35,-1.,3.32),Vector3(6.5,7.,3.85))
	spray.multimesh=batch
	spray.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spray.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	add_child(spray)
	setup_impacts(rng)
	var bus:=AudioServer.get_bus_index("Loggia")
	if bus<0:
		AudioServer.add_bus();bus=AudioServer.bus_count-1
		AudioServer.set_bus_name(bus,"Loggia");AudioServer.set_bus_send(bus,"Room")
		AudioServer.add_bus_effect(bus,lowpass)
	else:lowpass=AudioServer.get_bus_effect(bus,0)
	add_child(rain)
	rain.bus="Loggia";rain.position=Vector3(6.31,1.64,4.21)
	rain.stream=preload("res://audio/rain.ogg");rain.stream.loop=true
	rain.unit_size=2.3;rain.max_distance=12.
	tick(.25)
func setup_impacts(rng:RandomNumberGenerator) -> void:
	var splash:=QuadMesh.new()
	splash.size=Vector2(.20,.20)
	splash.orientation=PlaneMesh.FACE_Y
	var film:=ShaderMaterial.new()
	film.shader=preload("res://home/loggia_impact.gdshader")
	film.render_priority=-2
	splash.material=film
	var batch:=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_custom_data=true
	batch.mesh=splash
	batch.instance_count=34
	for i in batch.instance_count:
		# Most water lands by the outer railing and under the open slats.
		var x:=rng.randf_range(3.61,8.84)
		var z:=rng.randf_range(4.08,4.72) if i<25 else rng.randf_range(3.55,4.13)
		var radius:=rng.randf_range(.40,1.06)
		var basis:=Basis(Vector3.UP,rng.randf_range(-.19,.23)).scaled(Vector3.ONE*radius)
		batch.set_instance_transform(i,Transform3D(basis,Vector3(x,.0003,z)))
		batch.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),rng.randf(),1.))
	batch.custom_aabb=AABB(Vector3(3.49,-.003,3.43),Vector3(5.43,.04,1.36))
	impacts.multimesh=batch
	impacts.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	impacts.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	impacts.hide()
	add_child(impacts)

func sync_impacts(wet_value:float) -> void:
	impacts.visible=wet_value>.035
	if impacts.visible:
		var mat:ShaderMaterial=impacts.multimesh.mesh.material
		mat.set_shader_parameter("wetness",wet_value)

func pane(parent:Node3D,p:Vector3,size_:Vector2,phase:float,turn:=0.) -> void:
	var quad:=QuadMesh.new();quad.size=size_
	var wet_mat:=ShaderMaterial.new();wet_mat.shader=preload("res://atmosphere/rain_glass.gdshader")
	wet_mat.set_shader_parameter("beads",preload("res://atmosphere/rain-beads.png"))
	wet_mat.set_shader_parameter("metres",size_)
	wet_mat.set_shader_parameter("phase",phase)
	var mesh:=MeshInstance3D.new()
	mesh.mesh=quad;mesh.material_override=wet_mat
	mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;mesh.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(mesh);mesh.position=p;mesh.rotation.y=turn
	glass.append(mesh)
func tick(dt:float) -> void:
	timer+=dt
	if timer<.10:return
	timer=0.
	var f:float=home.room.air.rainfall
	var outdoor:bool=home.room.camera.position.z>3.22 and home.room.camera.position.x>3.34
	var opened:=1. if outdoor else float(home.frac.balcony)
	if absf(f-wet)<.008 and absf(opened-aperture)<.012 and not ((f==0. or f==1.) and f!=wet):return
	wet=f;aperture=opened
	var live:=wet>.012
	spray.visible=live
	sync_impacts(wet)
	for m in glass:
		m.visible=live
		if live:m.material_override.set_shader_parameter("wetness",wet)
	var wood:StandardMaterial3D=home.finishes.materials.get("OutdoorOak")
	if wood:
		wood.roughness=lerpf(.92,.24,wet)
		wood.clearcoat_enabled=live
		wood.clearcoat=.68*wet
		wood.clearcoat_roughness=.10
		wood.albedo_color=Color("#aa9c86").lerp(Color("#777565"),wet)
	lowpass.cutoff_hz=lerpf(820.,13500.,aperture)
	rain.volume_db=linear_to_db(maxf(.0001,wet*lerpf(.12,.70,aperture)))
	home.play_loop(rain,live)

func set_lantern() -> void:
	lamp.visible=home.d.lantern
	lamp.light_energy=.91 if home.d.lantern else 0.
	var bulb:StandardMaterial3D=home.finishes.materials.get("LitLantern")
	if bulb:
		bulb.emission=Color("#ffc481")
		bulb.emission_energy_multiplier=3. if home.d.lantern else 0.
func toggle_lantern() -> void:
	home.d.lantern=not home.d.lantern
	set_lantern()
	home.room.finish_resolve.invalidate()
	home.room.sfx("switch",lamp.position,-17)
	home.room.save_game()
