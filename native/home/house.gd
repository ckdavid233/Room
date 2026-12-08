extends Node3D
const PLAN=preload("res://home/floorplan.gd")
const HINGES:={"door":["PocketLeaf",1.122],"bathdoor":["BathLeaf",.959],"fridge":["FridgeLeaf",1.70],"balcony":["LoggiaDoor",1.36],"oven":["OvenLeaf",1.43]}
const HANDLES:={
	"door": Vector3(.030,1.030,-.451),
	"bathdoor": Vector3(.029,1.030,-.379),
	"fridge": Vector3(-.710,1.270,.073),
	"balcony": Vector3(-.642,1.124,-.069),
	"oven": Vector3(.006,.458,.063),
}
const STAGES:=["empty","raw","prepped","frying","served","dish","sink"]
const BREAKFAST_KEYS:=["eggs","board","hob","plate","tap"]
var room
var model:Node3D
var d:Dictionary
var nodes:Dictionary={}
var finishes=preload("res://home/finishes.gd").new()
var lighting=preload("res://home/lighting.gd").new()
var kitchen=preload("res://home/breakfast.gd").new()
var loggia=preload("res://home/loggia.gd").new()
var household=preload("res://home/household.gd").new()
var sofa_base:StaticBody3D
var breakfast_board_hit:Area3D
var tv=preload("res://home/television.gd").new()
var frac:Dictionary={}
var leaves:Dictionary={}
var stalled:Dictionary={}
var leaf_contact:=PhysicsShapeQueryParameters3D.new()
var shower_sound:=AudioStreamPlayer3D.new()
var washroom_life=preload("res://home/washroom_life.gd").new()
var water=preload("res://home/shower_motion.gd").new()
var wetness:=0.
var applied_wetness:=-1.
var sit_tween:Tween
var rest_cam:=Transform3D.IDENTITY
var rest_yaw:=0.
var rest_pitch:=0.
var look:=Vector2.ZERO
var quiet:=false
var seated:=false
var seat_kind:="sofa"
var seat_base:=Vector2.ZERO
var pan_anim:Tween
var last_portal_minute:=-1
var steam:MeshInstance3D
var cold_storage=preload("res://home/fridge_storage.gd").new()
var herbs=preload("res://home/herb_care.gd").new()
var radio_repair=preload("res://home/radio_repair.gd").new()
var courtyard=preload("res://home/outside_entry.gd").new()
var courtyard_cipher=preload("res://home/courtyard_cipher.gd").new()
var garden=preload("res://home/garden.gd").new()
func setup(game,prepared:PackedScene) -> void:
	room=game
	d=room.s.home
	d.merge({"circuits":{},"levels":{},"door":true,"bathdoor":true,"balcony":false,"oven":false,"fridge":false,"tv":0,"tap":false,"shower":false,"stage":"empty","heat":0,"cook":0.,"flipped":false,"result":"","meals":0,"last_meal":"","wet":0.},false)
	if not d.stage in STAGES:d.stage="empty"
	d.heat=clampi(int(d.heat),0,3)
	d.tv=clampi(int(d.tv),0,2)
	d.cook=clampf(float(d.cook),0.,55.)
	wetness=clampf(float(d.wet),0.,1.)
	for key in lighting.CIRCUITS:
		d.circuits[key]=clampi(int(d.circuits.get(key,3 if key in ["Strip"] else 0)),0,3)
		d.levels[key]=clampi(int(d.levels.get(key,3)),1,3)
	model=prepared.instantiate()
	add_child(model)
	for piece:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):nodes[str(piece.name)]=piece
	finishes.setup(model)
	solid_furniture()
	add_child(courtyard)
	courtyard.setup(self)
	var occlusion=preload("res://home/occlusion.gd").new()
	add_child(occlusion)
	occlusion.setup()
	for key in HINGES:
		stalled[key]=false
		frac[key]=float(bool(d[key]))
		build_leaf(key)
		move_leaf(key,frac[key])
	add_child(lighting)
	lighting.setup(self)
	tv.setup(self)
	tv.select_channel(d.tv)
	add_child(kitchen)
	kitchen.setup(self)
	add_child(household)
	household.setup(self)
	add_child(cold_storage)
	cold_storage.setup(self)
	add_child(loggia)
	loggia.setup(self)
	make_shower()
	add_child(washroom_life)
	washroom_life.setup(self)
	add_child(herbs)
	herbs.setup(self)
	add_child(radio_repair)
	radio_repair.setup(self)
	add_child(courtyard_cipher)
	courtyard_cipher.setup(self)
	add_child(garden)
	garden.setup(self)
	refresh_appliances()
func walkable(at:Vector3,margin:=0.) -> bool:
	return PLAN.contains(at,margin) or (courtyard!=null and courtyard.contains(at,margin))
func item(key:String) -> MeshInstance3D:return nodes[key]
func block(p:Vector3,size_:Vector3,key:="") -> StaticBody3D:
	return room.make_block(p,size_,"home_"+key if key!="" else "")
func hit(p:Vector3,size_:Vector3,key:String) -> Area3D:
	var zone:=Area3D.new()
	zone.name=key
	zone.set_meta("action","home_"+key)
	add_child(zone)
	zone.position=p
	var shape:=BoxShape3D.new()
	shape.size=size_
	room.props.collision(zone,shape)
	return zone

func solid_furniture() -> void:
	# Boundary of both rooms and separate floor-level and head-level clearances.
	block(Vector3(6.42,1.49,-5.61),Vector3(6.38,3.1,.12))
	block(Vector3(9.58,1.49,-3.82),Vector3(.12,3.1,3.60))
	block(Vector3(9.58,1.49,1.20),Vector3(.12,3.1,4.04))
	block(Vector3(9.58,2.68,-1.42),Vector3(.12,.84,1.20))
	for span in [Vector2(3.22,5.59),Vector2(7.04,9.62)]:
		block(Vector3((span.x+span.y)*.5,1.49,3.21),Vector3(span.y-span.x,3.10,.12))
	block(Vector3(6.315,2.67,3.21),Vector3(1.45,.89,.12))
	block(Vector3(7.79,.699,4.19),Vector3(.55,.038,.55))
	block(Vector3(7.79,.34,4.19),Vector3(.10,.68,.10))
	block(Vector3(7.08,.44,4.10),Vector3(.47,.083,.39),"patioseat")
	block(Vector3(7.08,.69,3.857),Vector3(.47,.39,.074),"patioseat")
	hit(Vector3(7.98,.827,4.29),Vector3(.135,.24,.135),"lantern")
	block(Vector3(6.25,.54,4.875),Vector3(5.65,1.09,.13))
	for x in [3.49,9.00]:block(Vector3(x,.46,4.06),Vector3(.15,.92,1.8))
	for flower in [Vector3(3.90,.16,4.26),Vector3(4.32,.11,4.48),Vector3(8.60,.15,4.47)]:block(flower,Vector3(.29,2.*flower.y,.29))
	block(Vector3(3.532,.40,1.33),Vector3(.397,.80,2.63))
	hit(Vector3(7.045,1.06,3.145),Vector3(.13,.27,.24),"balcony")
	hit(Vector3(6.91,.424,1.22),Vector3(.105,.10,.19),"tv")
	block(Vector3(3.26,1.49,2.98),Vector3(.12,3.1,.36))
	for span in [Vector2(-5.55,-4.23),Vector2(-3.22,-2.80)]:
		block(Vector3(3.26,1.49,(span.x+span.y)*.5),Vector3(.12,3.1,span.y-span.x))
	block(Vector3(3.26,2.60,-3.725),Vector3(.12,.80,1.01))
	block(Vector3(.419,1.5,-4.23),Vector3(.12,3.12,2.74))
	block(Vector3(1.84,1.5,-5.61),Vector3(2.85,3.12,.12))
	block(Vector3(1.84,2.99,-4.23),Vector3(2.85,.08,2.74))
	block(Vector3(6.42,3.06,-1.2),Vector3(6.32,.12,8.8))
	for span in [Vector2(3.39,5.727),Vector2(6.365,7.087),Vector2(7.794,8.60)]:
		block(Vector3((span.x+span.y)*.5,.43,-5.22),Vector3(span.y-span.x,.85,.61))
	# Sink floor support is independent of the tall cupboard shells.
	block(Vector3(6.045,.716,-5.203),Vector3(.603,.047,.389))
	block(Vector3(7.44,.207,-5.181),Vector3(.68,.043,.57))
	block(Vector3(7.44,.394,-5.17),Vector3(.48,.022,.313))
	hit(Vector3(7.44,.803,-4.86),Vector3(.65,.105,.093),"thermostat")
	for span in [Vector2(3.40,5.72),Vector2(6.36,8.59)]:
		block(Vector3((span.x+span.y)*.5,.885,-5.204),Vector3(span.y-span.x,.065,.69))
	block(Vector3(5.62,.463,-3.19),Vector3(2.27,.929,.993))
	for x in [4.95,6.20]:block(Vector3(x,.333,-2.32),Vector3(.39,.64,.36))
	sofa_base=block(Vector3(4.77,.356,1.197),Vector3(1.05,.68,2.88),"sofa")
	block(Vector3(4.43,.83,1.20),Vector3(.22,.405,2.56),"sofa")
	block(Vector3(6.75,.344,1.20),Vector3(.83,.079,1.27))
	for x in [6.44,7.06]:
		for z in [.73,1.67]:block(Vector3(x,.17,z),Vector3(.039,.34,.039))
	block(Vector3(9.235,.347,1.12),Vector3(.49,.676,2.87),"tv")
	block(Vector3(9.40,1.43,1.13),Vector3(.086,.98,1.73),"tv")
	block(Vector3(4.10,.82,2.68),Vector3(.086,1.64,.086),"light_Floor")
	block(Vector3(4.10,1.53,2.68),Vector3(.46,.37,.46),"light_Floor")
	block(Vector3(1.91,.53,-3.13),Vector3(1.01,.60,.46))
	block(Vector3(2.41,.24,-5.015),Vector3(.42,.48,.62),"toilet")
	block(Vector3(2.41,.55,-5.39),Vector3(.80,1.10,.36))
	block(Vector3(1.53,.60,-5.17),Vector3(.094,1.20,.75))
	# The refrigerator is hollow: pick rays can reach the food only through its open door.
	for x in [8.62,9.37]:block(Vector3(x,1.13,-5.15),Vector3(.067,2.25,.78))
	block(Vector3(8.995,1.13,-5.48),Vector3(.71,2.16,.055))
	for y in [.092,.34,.73,1.09,1.46,1.85,2.23]:
		var rack:=block(Vector3(8.995,y,-5.135),Vector3(.68,.033,.61))
		rack.set_meta("fridge_shelf",y)
	hit(Vector3(8.97,1.20,-4.969),Vector3(.52,.17,.27),"eggs")
	# The board is real support for loose props, not just a clickable volume.
	var board_surface:=block(Vector3(5.23,.947,-3.23),Vector3(.51,.026,.31))
	board_surface.rotation.y=.09
	breakfast_board_hit=hit(Vector3(5.24,.996,-3.23),Vector3(.55,.15,.35),"board")
	hit(Vector3(7.61,.981,-5.17),Vector3(.83,.17,.53),"hob")
	hit(Vector3(6.046,1.02,-5.25),Vector3(.49,.52,.40),"tap")
	hit(Vector3(.547,1.06,-5.11),Vector3(.22,.26,.37),"shower")
	for key in lighting.CIRCUITS:
		var rocker:=item("Rocker"+key)
		hit(rocker.position,Vector3(.22,.215,.20),"light_"+key)
	hit(Vector3(3.26,1.04,-.537),Vector3(.26,.24,.11),"door")
	hit(Vector3(3.26,1.04,-3.216),Vector3(.26,.24,.12),"bathdoor")
func build_leaf(key:String) -> void:
	var body:=AnimatableBody3D.new()
	body.sync_to_physics=false
	body.set_meta("action","home_"+key)
	add_child(body)
	var sz:=Vector3(.043,2.215,1.136)
	var offset:=Vector3(0,1.11,0)
	if key=="oven":sz=Vector3(.68,.51,.05);offset=Vector3(0,.255,0)
	if key=="balcony":sz=Vector3(1.39,2.22,.053)
	if key=="bathdoor":sz=Vector3(.043,2.205,.966)
	if key=="fridge":
		sz=Vector3(.765,2.17,.095)
		offset=Vector3(-.387,1.136,0)
	var shape:=BoxShape3D.new()
	shape.size=sz
	room.props.collision(body,shape,offset)
	var node:=item(HINGES[key][0])
	leaves[key]={"body":body,"model":node,"closed":node.position,"offset":offset,"size":sz,"shape":shape}
func leaf_pose(key:String,f:float) -> Transform3D:
	var origin:Vector3=leaves[key].closed
	var distance:float=HINGES[key][1]*smoothstep(0,1,f)
	if key=="oven":return Transform3D(Basis(Vector3.RIGHT,distance),origin)
	if key=="fridge":return Transform3D(Basis(Vector3.UP,distance),origin)
	return Transform3D(Basis.IDENTITY,origin+(Vector3.RIGHT if key=="balcony" else Vector3.BACK)*distance)
func move_leaf(key:String,f:float) -> void:
	var pose:=leaf_pose(key,f)
	leaves[key].model.transform=pose
	leaves[key].body.transform=pose
func leaf_obstacle(key:String,next:float) -> String:
	var leaf:Dictionary=leaves[key]
	var pose:=leaf_pose(key,next)
	# Use the same leaf and pose as the visible moving door. Ignore the cabinet
	# shell, but stop for the player and loose objects before moving into them.
	leaf_contact.shape=leaf.shape
	leaf_contact.transform=pose.translated_local(leaf.offset)
	leaf_contact.margin=.003
	var own:AnimatableBody3D=leaf.body
	leaf_contact.exclude=[own.get_rid()]
	for hit:Dictionary in get_world_3d().direct_space_state.intersect_shape(leaf_contact,48):
		if hit.collider==room.player:return "player"
		if hit.collider is RigidBody3D:return "prop"
	return ""
func _physics_process(dt:float) -> void:
	if not room or not room.ready_for_play:return
	for key in HINGES:
		var goal:=float(bool(d[key]))
		if is_equal_approx(frac[key],goal):continue
		var next:=move_toward(float(frac[key]),goal,dt*1.46)
		var obstruction:=leaf_obstacle(key,next)
		if obstruction!="":
			if not stalled[key]:
				stalled[key]=true
				d[key]=not d[key]
				room.hud.tell("门被物件挡住了，先移开再试。" if obstruction=="prop" else "先往后退一点，让开门的路径。")
				room.save_game()
		else:
			stalled[key]=false
			frac[key]=next
			move_leaf(key,next)
			if key=="fridge":refresh_appliances()
			if key=="oven":household.oven.update_light()
func loop_at(player:AudioStreamPlayer3D,clip:String,at:Vector3,db:float,loop:=true) -> void:
	add_child(player)
	player.position=at
	player.bus="Room"
	player.unit_size=1.05
	player.max_distance=8.
	player.volume_db=db
	var sound:AudioStreamOggVorbis=load("res://home/"+clip+".ogg")
	sound.loop=loop
	player.stream=sound
func play_loop(p:AudioStreamPlayer3D,on:bool) -> void:
	if on and not p.playing and DisplayServer.get_name()!="headless":p.play()
	elif not on and p.playing:p.stop()

func make_shower() -> void:
	loop_at(shower_sound,"shower",Vector3(.88,1.15,-5.10),-16.)
	add_child(water)
	steam=room.tea.steam(.69,1.06)
	steam.reparent(self)
	steam.position=Vector3(1.10,.82,-5.02)
func refresh_appliances() -> void:
	lighting.appliance(frac.fridge,d.tv)
	if water:
		water.emitting=d.shower
		play_loop(shower_sound,d.shower)
func flip_pan() -> void:
	if pan_anim and pan_anim.is_valid():pan_anim.kill()
	var egg:=item("PanEgg")
	pan_anim=create_tween().set_trans(Tween.TRANS_SINE)
	pan_anim.tween_property(egg,"position:y",.145,.16)
	pan_anim.tween_property(egg,"position:y",0.,.21)
func prompt(action:String) -> String:
	var key:=action.trim_prefix("home_")
	if courtyard and key.begins_with("entry_"):return courtyard.prompt(key)
	if key.begins_with("cipher_"):return courtyard_cipher.prompt(key)
	if key.begins_with("garden_"):return garden.prompt(key)
	if key.begins_with("light_"):
		var k:=key.trim_prefix("light_")
		return "E   %s%s     R   调光（%d / 3）"%["关闭" if d.circuits[k] else "打开",lighting.CIRCUITS[k][0],d.circuits[k]]
	if key=="thermostat" or key=="roast":return household.oven.prompt(key)
	if key=="swatches":return "E   翻看材质样册，换一套沙发"
	if key in ["kettle","filter"]:return household.coffee.guide(key)
	if key=="cold_milk":return cold_storage.prompt()
	if key in BREAKFAST_KEYS:return kitchen.prompt(key)
	if key in washroom_life.KEYS:return washroom_life.prompt(key)
	if key in ["herb_can","herb_pot"]:return herbs.prompt(key)
	if key.begins_with("radio_"):return radio_repair.prompt(key)
	match key:
		"oven":return "E   "+("合上烤箱门" if d.oven else "拉开烤箱门")
		"door","bathdoor":return "E   "+("合上" if d[key] else "推开")+("卧室移门" if key=="door" else "浴室移门")
		"balcony":return "E   "+("关上" if d.balcony else "推开")+"阳台玻璃门"
		"fridge":return "E   "+("关上冷藏门" if d.fridge else "拉开冰箱")
		"tv":return "E   "+("关闭电视" if d.tv else "打开电视")+"     R   换台"
		"sofa":return "E   在沙发坐下" if can_sit_sofa() else "走到沙发正面坐下"
		"patioseat":return "E   坐到阳台听院子里的声音"
		"lantern":return "E   "+("熄灭" if d.lantern else "点亮")+"阳台提灯"
		"shower":return "E   "+("关上花洒" if d.shower else "打开花洒")

	return ""
func use(action:String,alternate:=false) -> void:
	var key:=action.trim_prefix("home_")
	if courtyard and key.begins_with("entry_"):
		if not alternate:courtyard.use(key)
		return
	if key.begins_with("cipher_"):
		courtyard_cipher.use(key,alternate)
		return
	if key.begins_with("garden_"):
		garden.use(key,alternate)
		return
	if key.begins_with("light_"):
		var rocker:=item("Rocker"+key.trim_prefix("light_"))
		room.hands.touch_node(rocker,Vector3.ZERO,"press",.44)
		lighting.change(key.trim_prefix("light_"),alternate)
		return
	if key.begins_with("radio_"):
		radio_repair.use(key,alternate)
		return
	if alternate:
		if key=="filter":household.coffee.use(key,true)
		elif key=="thermostat":household.oven.set_timer()
		if key=="plate":household.pick_plate()
		if key=="hob":kitchen.cycle_heat()
		if key=="tv":set_channel(1+int(d.tv)%2)
		return
	if key in washroom_life.KEYS:
		washroom_life.use(key)
		return
	if key in ["herb_can","herb_pot"]:
		herbs.use(key)
		return
	if key in HINGES:
		var leaf:Node3D=leaves[key].model
		var grip:Vector3=HANDLES[key]
		if key in ["door","bathdoor"]:
			grip.x*=signf(leaf.to_local(room.camera.global_position).x)
		room.hands.touch_node(leaf,grip,"grip",.64)
		stalled[key]=false
		d[key]=not d[key]
		room.sfx("drawer" if key=="fridge" else "wood",leaves[key].model.position+Vector3.UP,-13)
	elif key=="thermostat":household.oven.dial()
	elif key=="roast":household.oven.take()
	elif key=="swatches":household.sample_sofa()
	elif key in ["kettle","filter"]:household.coffee.use(key)
	elif key=="cold_milk":cold_storage.take()
	elif key in BREAKFAST_KEYS:kitchen.use(key)
	elif key=="shower":
		d.shower=not d.shower
		refresh_appliances()

	elif key=="tv":set_channel(0 if d.tv else 1)
	elif key=="sofa" or key=="patioseat":sit(key)
	elif key=="lantern":loggia.toggle_lantern()
	room.save_game()
func set_channel(which:int) -> void:
	d.tv=which
	tv.select_channel(which)
	refresh_appliances()
	room.sfx("switch",Vector3(9.1,.9,1.1),-17)
	room.hud.tell(["电视已关闭","07  港湾气象台","12  七号影廊"][which])
	room.save_game()
func can_sit_sofa() -> bool:
	# Approach from the open seat side. Looking at its rear from the hall
	# used to pull the camera through the upholstered back.
	var where:Vector3=room.player.global_position
	return where.x>=5.15 and where.x<=6.26 and absf(where.z-1.20)<1.28

func sit(which:="sofa") -> void:
	if seated:return
	if which=="sofa" and not can_sit_sofa():
		room.hud.tell("走到沙发正面、靠近坐垫再坐下。")
		return
	room.props.release()
	rest_cam=room.camera.transform
	rest_yaw=room.yaw
	rest_pitch=room.pitch
	seat_kind=which
	look=Vector2.ZERO
	seated=true
	quiet=false
	room.set_mode("home_sofa")
	room.sfx("linen",washroom_life.BOWL if seat_kind=="toilet" else Vector3(4.85,.56,1.20),-17 if seat_kind=="toilet" else -10)
	var destination:=Transform3D(Basis.IDENTITY,Vector3(4.83,1.12,1.20)).looking_at(Vector3(9.36,1.40,1.13))
	if seat_kind=="patioseat":
		destination=Transform3D(Basis.IDENTITY,Vector3(7.08,1.10,4.06)).looking_at(Vector3(7.88,.98,4.84))
	elif seat_kind=="toilet":
		destination=Transform3D(Basis.IDENTITY,washroom_life.BOWL+Vector3(0,.72,.105)).looking_at(Vector3(2.41,1.12,-3.48))
	seat_base=Vector2(destination.basis.get_euler().y,destination.basis.get_euler().x)
	room.in_transition=true
	sit_tween=create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	sit_tween.tween_method(func(v:float):room.camera.transform=rest_cam.interpolate_with(destination,v),0.,1.,.38)
	sit_tween.tween_property(room.camera,"fov",59.,.38)
	sit_tween.finished.connect(func():room.in_transition=false)
func stand() -> void:
	if not seated:return
	seated=false
	if sit_tween and sit_tween.is_valid():sit_tween.kill()
	room.in_transition=false
	room.camera.transform=rest_cam
	room.yaw=rest_yaw;room.pitch=rest_pitch
	room.camera.fov=64
	room.set_mode("play")
	room.follow_player(.2)
	room.save_game()
func seat_input(e:InputEvent) -> void:
	if e is InputEventMouseMotion:
		var sens:float=[.00125,.002,.0031][room.s.sensitivity]
		look.x=clampf(look.x-e.relative.x*sens,-1.55,1.55)
		look.y=clampf(look.y-e.relative.y*sens,-.75,.8)
		room.camera.rotation=Vector3(seat_base.y+look.y,seat_base.x+look.x,0)
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_E,KEY_ESCAPE:stand()
			KEY_R:
				if seat_kind=="toilet":return
				if seat_kind=="sofa":set_channel(1+int(d.tv)%2)
				elif d.stage=="served" and household.plate.position.distance_to(Vector3(7.79,.74,4.19))<.72:kitchen.use("plate")
				else:room.hud.tell("先把盛好的餐盘端来，放在阳台小桌上。")
			KEY_SPACE:
				if seat_kind=="sofa":set_channel(0 if d.tv else 1)
				elif seat_kind=="patioseat":loggia.toggle_lantern()
			KEY_L:
				if seat_kind=="sofa":household.cinema()
			KEY_H:quiet=not quiet
			KEY_F:room.take_photo()
func _process(dt:float) -> void:
	if not room or not room.ready_for_play:return
	lighting.tick(dt)
	loggia.tick(dt)
	if courtyard:courtyard.tick(dt)
	var minute:=int(room.clockwork.minute)
	if minute!=last_portal_minute:
		last_portal_minute=minute
		lighting.sample_day()
	if room.mode in ["menu","settings","guide","journal"] or room.in_transition:return
	household.new_day()
	herbs.maintain_day()
	household.coffee.tick(dt)
	household.oven.tick(dt)
	kitchen.tick(dt)
	wetness=move_toward(wetness,float(bool(d.shower)),dt*(.095 if d.shower else .009))
	if absf(wetness-applied_wetness)<.007 and not ((wetness==0. or wetness==1.) and wetness!=applied_wetness):return
	applied_wetness=wetness
	d.wet=wetness
	steam.visible=wetness>.03
	if steam.visible:steam.material_override.set_shader_parameter("intensity",wetness*.69)
	var stone:StandardMaterial3D=finishes.materials["WetStone"]
	stone.roughness=lerpf(.78,.25,wetness)
	var silver:StandardMaterial3D=finishes.materials["VanitySilver"]
	silver.roughness=lerpf(.065,.36,wetness)
