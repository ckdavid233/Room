extends Node3D
## A physically connected east entrance, sheltered landing and rain courtyard.
## Mail survives restart; the door always starts safely closed.

const INSIDE_SAFE := Vector3(8.84,0.,-1.42)
const THRESHOLD := Vector3(9.58,0.,-1.42)
const MAILBOX := Vector3(18.63,1.16,-2.30)
const DOOR_HINGE := Vector3(9.58,0.,-1.985)
const YARD_IN := Vector3(10.86,0.,-1.42)
const EXTENTS := Rect2(9.68,-5.25,9.65,8.10)
const GUEST_NOTE := "收到了院里送来的明信片：雨停以后，别忘了去听屋檐。"

var home
var game
var state: Dictionary
var door := StaticBody3D.new()
var mailbox_lid := Node3D.new()
var postcard: MeshInstance3D
var box_open := false
var opened := false
var turn := 0.
var fixtures := Node3D.new()
var ground: ShaderMaterial
var soil: ShaderMaterial
var painted: ShaderMaterial
var timber: ShaderMaterial
var enamel: ShaderMaterial
var paper: ShaderMaterial
var warm: ShaderMaterial
var foliage: ShaderMaterial
var close_green: Node3D
var legacy_green: Node3D
var rain := MultiMeshInstance3D.new()
var impact := MultiMeshInstance3D.new()
var rain_film: ShaderMaterial
var ripple_film: ShaderMaterial
var shower_sound := AudioStreamPlayer3D.new()
var lamp := OmniLight3D.new()
var wait := 2.
var last_wet := -1.
var last_light := -1.
var last_aperture := -1.

var wildlife=preload("res://home/outside_wildlife.gd").new()

func setup(h) -> void:
	home=h
	game=h.room
	state={"received":false}
	var existing: Variant=home.d.get("entry",{})
	if existing is Dictionary:state.received=bool(existing.get("received",false))
	home.d.entry=state
	name="EastCourtyard"
	add_child(fixtures)
	fixtures.name="CourtyardStructures"
	ground=mat(Color("#716d63"),0)
	soil=ShaderMaterial.new()
	soil.shader=preload("res://home/courtyard_soil.gdshader")
	soil.set_shader_parameter("leaf_litter",load("res://home/courtyard-soil-forest.jpg"))
	painted=mat(Color("#a49c88"),1)
	timber=mat(Color("#76503a"),2)
	enamel=mat(Color("#46524c"),3)
	paper=mat(Color("#e4ce9d"),4)
	warm=mat(Color("#f2c384"),5)
	foliage=mat(Color.WHITE,6)
	foliage.render_priority=-7
	build_entry()
	build_yard()
	build_mail()
	make_rain()
	setup_lamp()
	batch_fixtures()
	add_child(wildlife)
	wildlife.setup(game)
	tick(.2)

func mat(base: Color, style: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader=preload("res://home/outside_surface.gdshader")
	m.render_priority=-10
	m.set_shader_parameter("tint",base)
	m.set_shader_parameter("style",style)
	return m

func contains(at: Vector3, margin := 0.) -> bool:
	# The roof and shrub beds are not spawn surfaces. Safe restoration is y=0 only.
	if absf(at.y)>.27 or not EXTENTS.grow(-margin).has_point(Vector2(at.x,at.z)):return false
	if at.x<10.76 and absf(at.z-THRESHOLD.z)>.51:return false
	if at.x>11.82 and at.x<17.64 and (at.z< -3.14 or at.z> .32):return false
	if at.x>18.03 and absf(at.z-MAILBOX.z)<.50:return false
	return true

func block(at: Vector3, size_:Vector3) -> void:
	game.make_block(at,size_)

func box(parent: Node3D, at: Vector3, size_: Vector3, material: ShaderMaterial) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size=size_
	var model: MeshInstance3D=game.props.visual(parent,mesh,material,at)
	model.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	return model

func strip(parent: Node3D, a: Vector3, b: Vector3, w: float, m: ShaderMaterial) -> void:
	var v := b-a
	var piece := box(parent,(a+b)*.5,Vector3(w,v.length(),w),m)
	piece.quaternion=Quaternion(Vector3.UP,v.normalized())

func label(caption: String, at: Vector3, height: float, face := -PI/2.) -> Label3D:
	var tag := Label3D.new()
	tag.text=caption
	tag.font_size=48
	tag.pixel_size=height/48.
	tag.outline_size=0
	tag.modulate=Color("#ded4b7")
	tag.shaded=false
	tag.no_depth_test=false
	add_child(tag)
	tag.position=at
	tag.rotation.y=face
	return tag

func build_entry() -> void:
	# The leaf hinge sits outboard: the door opens away from the apartment.
	add_child(door)
	door.position=DOOR_HINGE
	door.set_meta("action","home_entry_door")
	var collision := BoxShape3D.new()
	collision.size=Vector3(.062,2.171,1.135)
	game.props.collision(door,collision,Vector3(0,1.09,.571))
	box(door,Vector3(0,1.085,.57),Vector3(.061,2.16,1.14),timber)
	for h in [.26,1.83]:
		for side in [-1.,1.]:
			box(door,Vector3(side*.035,h,.57),Vector3(.011,.04,.97),enamel)
	for side in [-1.,1.]:
		box(door,Vector3(side*.054,1.07,1.018),Vector3(.055,.038,.133),enamel)
		box(door,Vector3(side*.042,1.07,1.073),Vector3(.019,.18,.071),enamel)
	for z in [-2.023,-.817]:
		box(fixtures,Vector3(9.58,1.15,z),Vector3(.236,2.30,.071),enamel)
	box(fixtures,Vector3(9.58,2.27,-1.42),Vector3(.236,.084,1.26),enamel)
	box(fixtures,Vector3(9.57,.012,-1.42),Vector3(.49,.024,1.19),enamel)
	# The jamb remains a reachable close/open target from either side of the leaf.
	home.hit(Vector3(9.58,1.10,-.817),Vector3(.205,.24,.108),"entry_door")
	label("前院   COURTYARD",Vector3(9.453,2.44,-1.42),.068)
	label("栖间   01",Vector3(9.708,2.42,-1.42),.079,PI/2.)

func build_yard() -> void:
	# Trim rails and cut joints keep the path legible even on its rain-dark surface.
	box(fixtures,Vector3(14.54,-.112,-1.20),Vector3(9.98,.220,8.09),ground)
	box(fixtures,Vector3(10.75,-.037,-1.41),Vector3(2.25,.071,2.56),ground)
	box(fixtures,Vector3(10.59,2.43,-1.42),Vector3(2.12,.155,2.66),enamel)
	box(fixtures,Vector3(10.40,2.31,-1.42),Vector3(1.55,.105,2.42),timber)
	for z in [-2.68,-.16]:
		box(fixtures,Vector3(11.47,1.18,z),Vector3(.083,2.37,.09),enamel)
		block(Vector3(11.47,1.18,z),Vector3(.14,2.37,.14))
	for i in 6:
		box(fixtures,Vector3(9.94+i*.27,2.249,-1.42),Vector3(.032,.029,2.36),timber)
	# Low brick perimeter with rain-capped tops, supports and horizontal wrought rails.
	for x in [10.52,12.31,14.1,15.89,17.68,19.35]:
		for z in [-5.25,2.85]:
			box(fixtures,Vector3(x,.59,z),Vector3(.215,1.22,.25),painted)
			box(fixtures,Vector3(x,1.225,z),Vector3(.267,.070,.304),ground)
	for z in [-5.25,2.85]:
		box(fixtures,Vector3(14.53,.24,z),Vector3(9.82,.49,.19),painted)
		for h in [.57,1.13]:
			box(fixtures,Vector3(14.53,h,z),Vector3(9.63,.033,.038),enamel)
		for i in 42:
			box(fixtures,Vector3(9.82+i*.227,.86,z),Vector3(.024,.657,.029),enamel)
		block(Vector3(14.53,.68,z),Vector3(9.82,1.39,.22))
	box(fixtures,Vector3(19.41,.52,-1.20),Vector3(.21,1.05,8.10),painted)
	box(fixtures,Vector3(19.41,1.06,-1.20),Vector3(.29,.083,8.12),ground)
	block(Vector3(19.44,.80,-1.20),Vector3(.22,1.59,8.2))
	# Monolithic sill & fence terminate both sides of the facade at the same collision.
	block(Vector3(9.68,.56,-3.61),Vector3(.26,1.12,3.20))
	block(Vector3(9.68,.56,1.02),Vector3(.26,1.12,3.66))
	for z in [-4.03,1.19]:
		box(fixtures,Vector3(14.80,.18,z),Vector3(5.04,.36,1.39),painted)
		# Individual stone coping strips surround recessed, leaf-strewn soil.
		for side in [-1.,1.]:
			box(fixtures,Vector3(14.80,.365,z+side*.603),Vector3(4.94,.040,.104),ground)
			box(fixtures,Vector3(14.80+side*2.414,.365,z),Vector3(.112,.040,1.11),ground)
		box(fixtures,Vector3(14.80,.351,z),Vector3(4.71,.026,1.106),soil)
		block(Vector3(14.80,.30,z),Vector3(5.04,.60,1.39))
	build_green()
	# A garden bench distinct from the mailbox and a bronze pavement drain.
	for x in [15.98,16.98]:
		box(fixtures,Vector3(x,.21,-3.03),Vector3(.066,.42,.41),enamel)
	for z in [-3.16,-3.06,-2.96,-2.86]:
		box(fixtures,Vector3(16.48,.432,z),Vector3(1.27,.035,.079),timber)
	for y in [.66,.77,.88]:
		box(fixtures,Vector3(16.48,y,-3.25),Vector3(1.27,.083,.033),timber)
	for x in [15.98,16.98]:
		strip(fixtures,Vector3(x,.23,-3.17),Vector3(x,.93,-3.25),.037,enamel)
	block(Vector3(16.48,.33,-3.04),Vector3(1.34,.68,.48))
	box(fixtures,Vector3(12.03,.003,-.36),Vector3(.66,.011,.23),enamel)
	for i in 8:
		box(fixtures,Vector3(11.746+.078*i,.010,-.36),Vector3(.016,.006,.18),ground)

func build_green() -> void:
	close_green=preload("res://home/outside_foliage.gd").new()
	add_child(close_green)
	close_green.setup(foliage)
	if OS.get_cmdline_user_args().has("--courtyard-check"):
		build_comparison_green()

func set_detail(enabled:bool) -> void:
	if not is_instance_valid(legacy_green):return
	close_green.visible=enabled
	legacy_green.visible=not enabled
	for m:ShaderMaterial in [ground,painted,timber,enamel,paper,warm]:
		m.set_shader_parameter("detailed",enabled)

func build_comparison_green() -> void:
	var layer: Node3D=preload("res://atmosphere/exterior.gd").new()
	add_child(layer)
	var common:=ShaderMaterial.new()
	common.shader=preload("res://atmosphere/exterior.gdshader")
	layer.surface=common
	layer.surface.render_priority=-8
	layer.leaf=common.duplicate()
	layer.leaf.render_priority=-7
	layer.leaf.set_shader_parameter("foliage",true)
	layer.leaf.set_shader_parameter("atlas",load("res://atmosphere/courtyard-leaves.webp"))
	layer.rng.seed=7821
	layer.begin()
	for at in [Vector3(13.11,.382,-4.03),Vector3(16.61,.382,-3.99),Vector3(15.61,.382,1.19)]:
		layer.tree(at,2.75,.68)
	layer.hedge(Vector3(12.58,.53,-4.21),4.32)
	layer.hedge(Vector3(12.58,.53,1.22),4.32)
	layer.finish("PlanterFoliage")
	legacy_green=layer
	legacy_green.hide()

func build_mail() -> void:
	box(fixtures,Vector3(18.93,.58,MAILBOX.z),Vector3(.094,1.15,.105),enamel)
	box(fixtures,Vector3(18.80,1.16,MAILBOX.z),Vector3(.44,.41,.54),enamel)
	box(fixtures,Vector3(18.79,1.372,MAILBOX.z),Vector3(.50,.045,.59),painted)
	box(fixtures,Vector3(18.564,1.273,MAILBOX.z),Vector3(.013,.031,.36),timber)
	mailbox_lid.position=Vector3(18.550,.994,MAILBOX.z)
	add_child(mailbox_lid)
	box(mailbox_lid,Vector3(-.012,.155,0),Vector3(.024,.304,.48),enamel)
	box(mailbox_lid,Vector3(-.034,.232,0),Vector3(.026,.028,.135),painted)
	postcard=box(self,Vector3(18.504,1.025,MAILBOX.z),Vector3(.015,.115,.19),paper)
	postcard.rotation.z=deg_to_rad(-21.)
	postcard.hide()
	label("01",Vector3(18.542,1.439,MAILBOX.z),.106)
	home.hit(MAILBOX,Vector3(.42,.49,.64),"entry_mail")
	block(Vector3(18.81,.67,MAILBOX.z),Vector3(.35,1.34,.52))

func make_rain() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed=1506
	var streak := QuadMesh.new()
	streak.size=Vector2(.008,.215)
	rain_film=ShaderMaterial.new()
	rain_film.shader=preload("res://home/outside_rain.gdshader")
	rain_film.render_priority=-2
	streak.material=rain_film
	var splash:=QuadMesh.new()
	splash.size=Vector2(.29,.29)
	splash.orientation=PlaneMesh.FACE_Y
	ripple_film=ShaderMaterial.new()
	ripple_film.shader=preload("res://home/outside_ripple.gdshader")
	ripple_film.render_priority=-3
	splash.material=ripple_film
	# Same anchors and per-drop phase for the events we can see wetting the path.
	# Far strokes remain lighter and shorter; no impact in the garden soil or under cover.
	var anchors: Array[Vector3]=[]
	var seeds: Array[Color]=[]
	for i in 400:
		var x:=rng.randf_range(11.77,19.18)
		var z:=rng.randf_range(-2.75,.04) if i<54 else rng.randf_range(-4.92,2.63)
		anchors.append(Vector3(x,.015,z))
		seeds.append(Color(rng.randf(),rng.randf(),rng.randf(),rng.randf_range(.025,.84) if i<54 else rng.randf()))
	for spec in [[rain,streak,400],[impact,splash,54]]:
		var mm := MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_custom_data=true
		mm.mesh=spec[1]
		mm.instance_count=spec[2]
		for i in mm.instance_count:
			var yaw := seeds[i].r*PI if spec[0]==impact else PI*.50+((seeds[i].r-.5)*1.12)
			mm.set_instance_transform(i,Transform3D(Basis(Vector3.UP,yaw),anchors[i]))
			mm.set_instance_custom_data(i,seeds[i])
		mm.custom_aabb=AABB(Vector3(11.49,-.11,-5.30),Vector3(8.45,5.8,8.55))
		var node:MultiMeshInstance3D=spec[0]
		node.multimesh=mm
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		add_child(node)
		node.hide()
	add_child(shower_sound)
	shower_sound.bus="Room"
	shower_sound.stream=preload("res://audio/rain.ogg")
	shower_sound.position=Vector3(13.64,1.48,-1.48)
	shower_sound.unit_size=2.8
	shower_sound.max_distance=12.

func batch_fixtures() -> void:
	var surfaces: Dictionary={}
	for piece: MeshInstance3D in fixtures.get_children():
		var m: ShaderMaterial=piece.material_override
		if not surfaces.has(m):
			var stream:=SurfaceTool.new()
			stream.begin(Mesh.PRIMITIVE_TRIANGLES)
			surfaces[m]=stream
		surfaces[m].append_from(piece.mesh,0,piece.transform)
		piece.free()
	for m: ShaderMaterial in surfaces.keys():
		var batch:=MeshInstance3D.new()
		batch.mesh=surfaces[m].commit()
		batch.material_override=m
		batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		batch.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		fixtures.add_child(batch)

func setup_lamp() -> void:
	box(fixtures,Vector3(10.7,2.239,-1.48),Vector3(.29,.024,.19),enamel)
	box(fixtures,Vector3(10.7,2.218,-1.48),Vector3(.23,.030,.138),warm)
	add_child(lamp)
	lamp.position=Vector3(10.70,2.15,-1.48)
	lamp.omni_range=5.45
	lamp.light_color=Color("#ffd397")
	lamp.shadow_enabled=false

func prompt(key: String) -> String:
	if key=="entry_door":
		return "E   掩上前院门" if opened else "E   推开前院门 · 去院子"
	if not box_open:return "E   打开一号邮筒"
	if not state.received:return "E   取出明信片"
	return "E   合上邮筒"

func use(key: String) -> void:
	if key=="entry_door":
		var p: Vector3=game.player.position
		if opened and absf(p.x-THRESHOLD.x)<.49 and absf(p.z-THRESHOLD.z)<.72:
			game.hud.tell("先离开门槛，再掩上门。")
			return
		opened=not opened
		game.sfx("switch",THRESHOLD+Vector3.UP,-15.)
		return
	if key!="entry_mail":return
	if not box_open:
		box_open=true
		postcard.visible=not state.received
		game.sfx("switch",MAILBOX,-13.)
	elif not state.received:
		state.received=true
		postcard.hide()
		home.household.ledger.add("从前院邮筒取回明信片")
		game.hud.tell(GUEST_NOTE)
		game.sfx("switch",MAILBOX,-17.)
		game.save_game()
	else:
		box_open=false
		game.sfx("switch",MAILBOX,-15.)

func tick(dt: float) -> void:
	wildlife.tick(dt,opened)
	var target := 1.38 if opened else 0.
	if absf(turn-target)>.002:
		turn=move_toward(turn,target,dt*2.36)
		door.rotation.y=turn
	var lid := 1.39 if box_open else 0.
	if absf(mailbox_lid.rotation.z-lid)>.002:
		mailbox_lid.rotation.z=move_toward(mailbox_lid.rotation.z,lid,dt*3.28)
	wait+=dt
	if wait<.12:return
	wait=0.
	var watered: float=game.air.rainfall
	var light: float = [.76,1.,.76,.08][clampi(int(game.s.hour),0,3)]
	light *= lerpf(1.,.69,watered)
	var near: bool=game.player.position.x>8.97
	var outdoors: bool=game.player.position.x>9.66
	var aperture := 1. if outdoors else (clampf(turn/1.38,0.,1.)*.45)
	rain.visible=near and watered>.025
	impact.visible=rain.visible
	if absf(watered-last_wet)>.012 or absf(light-last_light)>.016:
		last_wet=watered
		last_light=light
		for mat_:ShaderMaterial in [ground,painted,timber,enamel,paper,warm,foliage,soil]:
			mat_.set_shader_parameter("daylight",light)
			mat_.set_shader_parameter("wetness",watered)
		if is_instance_valid(legacy_green):legacy_green.sync_light(light)
		for mat_:ShaderMaterial in [rain_film,ripple_film]:
			mat_.set_shader_parameter("wetness",watered)
			mat_.set_shader_parameter("daylight",light)
	lamp.visible=near and light<.70
	lamp.light_energy=lerpf(1.19,.11,clampf(light/.73,0.,1.))
	if absf(aperture-last_aperture)>.035 or shower_sound.playing!=(near and watered>.03 and aperture>.045):
		last_aperture=aperture
		home.play_loop(shower_sound,near and watered>.03 and aperture>.045)
	shower_sound.volume_db=linear_to_db(maxf(.0001, watered*aperture*.49))
