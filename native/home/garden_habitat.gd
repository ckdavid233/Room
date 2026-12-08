extends Node3D
## Outside-only fountain habitat. Watering the basin creates an observable behavior, not a reward popup.
const BASIN:=Vector3(17.96,.665,-2.86)
const WATCH:=Vector3(16.44,.73,-2.78)
const PERCH:=BASIN+Vector3(.21,.034,.10)
const TREE_SPARROW=preload("res://atmosphere/sparrow.glb")
var home
var game
var data:Dictionary
var water:MeshInstance3D
var stone_finish:StandardMaterial3D
var water_finish:ShaderMaterial
var guest:Node3D
var head:Node3D
var head_rest:=Transform3D.IDENTITY
var folded:Array[Node3D]=[]
var wings:Array[Node3D]=[]
var wing_rest:Array[Basis]=[]
var wait_time:=0.
var t:=0.
var state:="away"
var from:=Vector3.ZERO
var to:=Vector3.ZERO
var wave:=0.
var rain_time:=0.

func setup(g) -> void:
	home=g.home
	game=g.room
	data=g.data
	data.basin_day=clampi(int(data.get("basin_day",-1)),-1,int(game.s.day))
	data.bird_day=clampi(int(data.get("bird_day",-1)),-1,int(game.s.day))
	name="CourtyardBirdBath"
	stone_finish=game.props.material("b9ad96",.79)
	stone_finish.albedo_texture=load("res://forest/trail_light_stone.webp")
	stone_finish.normal_enabled=true
	stone_finish.normal_texture=load("res://forest/trail_light_stone_normal.webp")
	stone_finish.normal_scale=.52
	stone_finish.uv1_triplanar=true
	var profile:=PackedVector2Array([Vector2(0.,-.057),Vector2(.20,-.057),Vector2(.253,-.040),Vector2(.293,.004),Vector2(.297,.040),Vector2(.282,.054),Vector2(.254,.048),Vector2(.242,.023),Vector2(.192,-.009),Vector2(.094,-.024),Vector2(0.,-.024)])
	game.props.visual(self,game.props.ring_profile(profile,52),stone_finish,BASIN)
	game.props.visual(self,game.props.cylinder(.108,.147,.57),stone_finish,BASIN+Vector3.DOWN*.35)
	game.props.visual(self,game.props.cylinder(.204,.23,.076),stone_finish,BASIN+Vector3.DOWN*.625)
	var physical=home.block(BASIN+Vector3.DOWN*.338,Vector3(.222,.65,.222),"garden_basin")
	var top:=CylinderShape3D.new()
	top.radius=.28
	top.height=.084
	game.props.collision(physical,top,Vector3.UP*.347)
	home.hit(BASIN+Vector3.UP*.060,Vector3(.54,.25,.54),"garden_basin")
	home.hit(WATCH,Vector3(.35,.28,.29),"garden_watch")
	var marker:=Label3D.new()
	marker.text="庭院观察"
	marker.font_size=52
	marker.pixel_size=.0012
	marker.modulate=Color("#ebdac1")
	marker.outline_size=3
	add_child(marker)
	marker.position=WATCH+Vector3(0,.06,-.075)
	marker.rotation.x=-.16
	var b:=BoxMesh.new()
	b.size=Vector3(.28,.132,.025)
	game.props.visual(self,b,game.props.material("514638",.85),WATCH+Vector3(0,.06,-.093)).rotation.x=-.16
	var plane:=CylinderMesh.new()
	plane.top_radius=.234
	plane.bottom_radius=.234
	plane.height=.004
	plane.radial_segments=52
	water_finish=ShaderMaterial.new()
	water_finish.shader=preload("res://home/birdbath_surface.gdshader")
	water=game.props.visual(self,plane,water_finish,BASIN+Vector3.UP*.012)
	water.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	guest=TREE_SPARROW.instantiate()
	guest.scale=Vector3.ONE*.83
	add_child(guest)
	guest.hide()
	head=guest.find_child("AlertHead",true,false)
	head_rest=head.transform
	for side in ["Near","Far"]:
		folded.append(guest.find_child("Folded"+side,true,false))
		var wing:=guest.find_child("Flying"+side,true,false) as Node3D
		wings.append(wing)
		wing_rest.append(wing.basis)
	for mesh:MeshInstance3D in guest.find_children("*","MeshInstance3D",true,false):
		mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	refresh()

func filled() -> bool:return int(data.basin_day)==int(game.s.day)

func refresh() -> void:
	water.visible=filled()

func focus(care) -> bool:
	if game.player.global_position.distance_to(BASIN)>2.25 or not care.aim(BASIN,1.98,.86):return false
	var query:=PhysicsRayQueryParameters3D.create(game.camera.global_position,game.camera.global_position-game.camera.global_basis.z*2.1)
	query.exclude=[game.player.get_rid(),care.can.get_rid()]
	query.collide_with_areas=true
	var hit:=get_world_3d().direct_space_state.intersect_ray(query)
	var collider:Variant=hit.get("collider")
	return collider!=null and collider.get_meta("action","")=="home_garden_basin"

func fill() -> void:
	data.basin_day=int(game.s.day)
	wave=.70
	wait_time=0.
	refresh()

func hint(key:String) -> String:
	if key=="watch":
		return "E   记录来饮水的麻雀" if state=="drink" and int(data.bird_day)!=int(game.s.day) else "E   查看庭院观察牌"
	return "E   查看鸟浴盆" if filled() else "E   查看干水盆"

func interact(key:String) -> void:
	if key=="basin":
		game.hud.tell("水盆已满。退到长椅附近，别匆忙靠近。" if filled() else "水盆干了。用浇水壶按 F 加水，或等下一阵雨。")
		return
	if state=="drink":
		data.bird_day=int(game.s.day)
		game.save_game()
		game.hud.tell("记下了：树麻雀落在盆边，啜一口，抬头，再低下去。")
	else:
		game.hud.tell("先给水盆加水，再离开两步耐心等。太靠近会把它惊走；阵雨后也能来观察。")

func winged(on:bool) -> void:
	for i in 2:
		folded[i].visible=not on
		wings[i].visible=on

func travel(start:Vector3,finish:Vector3,phase:String) -> void:
	from=start
	to=finish
	t=0.
	state=phase
	winged(true)
	guest.show()

func tick(dt:float) -> void:
	var player:Vector3=game.player.global_position
	# Actual foreground behavior only in the garden; no ticking wildlife while inside.
	if player.x<11.0 or player.x>19.7 or player.z<-5.2 or player.z>2.8 or game.mode!="play":
		if guest.visible:guest.hide()
		state="away"
		wait_time=0.
		return
	refresh()
	if game.air.rainfall>.45 and not filled():
		rain_time+=dt
		if rain_time>=9.:
			fill()
			game.save_game()
	else:rain_time=0.
	var dist:=Vector2(player.x-BASIN.x,player.z-BASIN.z).length()
	var sky_ok:bool=game.clockwork.minute>=430 and game.clockwork.minute<1120 and game.air.rainfall<.19
	wave=move_toward(wave,0.,dt*.86)
	water_finish.set_shader_parameter("amplitude",wave)
	if state=="away":
		if filled() and sky_ok and dist>=1.65 and dist<6.:
			wait_time+=dt
			if wait_time>=2.4:travel(BASIN+Vector3(1.48,1.61,.73),PERCH,"arrive")
		else:wait_time=0.
		return
	if state in ["arrive","leave"]:
		t+=dt
		var u:=minf(1.,t/(.71 if state=="arrive" else .83))
		guest.position=from.lerp(to,smoothstep(0.,1.,u))+Vector3.UP*(sin(u*PI)*.34)
		var bearing:=to-from
		guest.rotation.y=atan2(-bearing.z,bearing.x)
		guest.rotation.z=.22*sin(u*PI)
		for i in 2:wings[i].basis=Basis(Vector3.RIGHT,(1. if i==1 else -1.)*.89*sin(t*TAU*8.9))*wing_rest[i]
		if state=="arrive" and (dist<1.30 or not sky_ok):travel(guest.position,BASIN+Vector3(.97,1.72,-.48),"leave")
		elif u>=1. and state=="arrive":
			state="drink"
			t=0.
			guest.rotation=Vector3(0,atan2(.10,-.21),0)
			winged(false)
			wave=.29
		elif u>=1.:
			guest.hide()
			state="away"
			wait_time=-4.
		return
	t+=dt
	if dist<1.30 or not filled() or not sky_ok or t>14.:
		travel(guest.position,BASIN+Vector3(.97,1.72,-.48),"leave")
		return
	var dip:=pow(maxf(0.,sin(t*3.65)),8.)
	head.transform=head_rest
	head.rotate_z(-.63*dip)
	head.rotate_y(.21*sin(t*2.13)*(1.-dip))
	guest.rotation.z=-.13*dip
	if dip>.87:wave=maxf(wave,.34)

func append_border() -> void:
	# An independently imported, author-supplied groundcover cluster; one mesh batch per surface.
	var path:="res://home/periwinkle-border.glb"
	if not ResourceLoader.exists(path):return
	var model:PackedScene=load(path)
	if model==null:return
	for at:Vector3 in [Vector3(12.92,.37,1.19),Vector3(14.86,.37,1.22),Vector3(16.90,.37,1.14),Vector3(13.94,.37,-4.08),Vector3(16.09,.37,-4.18)]:
		var plant:Node3D=model.instantiate()
		add_child(plant)
		plant.position=at
		plant.rotation.y=at.x*.73
		plant.scale=Vector3.ONE*(.71+.14*sin(at.x))
		for mesh:MeshInstance3D in plant.find_children("*","MeshInstance3D",true,false):
			mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mesh.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
