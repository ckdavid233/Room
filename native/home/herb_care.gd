extends Node3D
## A small optional house loop: carry the real can, fill it, water, and return it.
const NAME_:="搪瓷浇水壶"
const REST:=Vector3(3.83,.676,-.42)
const FILL:=Vector3(6.045,.83,-5.22)
const POT:=Vector3(5.17,.011,4.25)
const SPOUT:=Vector3(.233,.108,0.)
const CAPACITY:=2
const FUZZ:=.00001
var home
var room
var data:Dictionary
var can:RigidBody3D
var water_plane:MeshInstance3D
var soil_material:StandardMaterial3D
var earth:MeshInstance3D
var stream:MeshInstance3D
var sound:=AudioStreamPlayer3D.new()
var effect:=""
var pour_at:=Vector3.ZERO
var elapsed:=0.
var last_turn:=Quaternion.IDENTITY
var last_day:=-2

func setup(h) -> void:
	home=h;room=h.room
	if not home.d.get("herbs") is Dictionary:home.d.herbs={}
	data=home.d.herbs
	data["water"]=clampi(int(data.get("water",0)),0,CAPACITY)
	data["watered_day"]=clampi(int(data.get("watered_day",-1)),-1,int(room.s.day))
	data["visits"]=clampi(int(data.get("visits",0)),0,99999)
	var oak:StandardMaterial3D=room.props.material("8b6b4e",.69)
	var peat:StandardMaterial3D=room.props.material("4e3d26",.92)
	var oxide:StandardMaterial3D=room.props.material("a56a4b",.84)
	soil_material=peat
	var stand:StaticBody3D=home.block(Vector3(REST.x,.284,REST.z),Vector3(.38,.57,.30))
	mesh(stand,box(Vector3(.395,.041,.315)),oak,Vector3(0,.265,0))
	for x in [-.158,.158]:
		for z in [-.111,.111]:
			mesh(stand,box(Vector3(.025,.51,.027)),oak,Vector3(x,-.013,z))
	# Leave the middle of the balcony free for the pre-existing table and chair.
	home.block(POT+Vector3.UP*.13,Vector3(.34,.28,.34),"herb_pot")
	mesh(self,drum(.181,.139,.263),oxide,POT+Vector3.UP*.128)
	mesh(self,drum(.185,.184,.031),oxide,POT+Vector3.UP*.261)
	earth=mesh(self,drum(.161,.157,.007),peat,POT+Vector3.UP*.278)
	make_plant()
	var shape:=CylinderShape3D.new()
	shape.height=.202;shape.radius=.109
	can=room.props.body(NAME_,.38,REST+Vector3(.003,-.001,-.027),shape,room.s.props)
	can.set_meta("action","home_herb_can")
	can.set_meta("impact_sound","brass_hit")
	can.set_meta("grip_point",Vector3(-.122,.041,.009))
	can.set_meta("grip_close",.61)
	can.set_meta("carry_view_offset",Vector2(.13,-.12))
	var enamel:StandardMaterial3D=room.props.material("71917e",.36)
	var iron:StandardMaterial3D=room.props.material("b6ac89",.35,.62)
	var outline:StandardMaterial3D=room.props.material("3f5144",.49)
	mesh(can,can_mesh(),enamel)
	var lip:=TorusMesh.new()
	lip.inner_radius=.093;lip.outer_radius=.105;lip.rings=22;lip.ring_segments=8
	mesh(can,lip,iron,Vector3(0,.089,0))
	mesh(can,drum(.084,.083,.004),outline,Vector3(0,-.071,0))
	var handle:=TorusMesh.new()
	handle.inner_radius=.048;handle.outer_radius=.060;handle.rings=22;handle.ring_segments=8
	var loop:=mesh(can,handle,enamel,Vector3(-.084,.017,0))
	loop.rotation.x=PI*.5
	link(can,Vector3(.077,-.035,0),Vector3(.170,.046,0),.019,enamel)
	link(can,Vector3(.170,.046,0),SPOUT,.012,enamel)
	link(can,SPOUT-Vector3(.014,.011,0),SPOUT+Vector3(.012,.011,0),.025,iron)
	var wet_mat:StandardMaterial3D=room.props.material("80a4a1",.20)
	water_plane=mesh(can,drum(.083,.082,.003),wet_mat,Vector3(0,.067,0))
	var flow_mat:StandardMaterial3D=room.props.material("bed2ce",.19)
	flow_mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	flow_mat.albedo_color.a=.68
	flow_mat.emission_enabled=true
	flow_mat.emission=Color("#a5b8af")
	flow_mat.emission_energy_multiplier=.14
	stream=mesh(self,drum(.005,.004,1.),flow_mat)
	stream.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stream.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	stream.hide()
	home.loop_at(sound,"faucet",FILL,-21.)
	set_process(false)
	refresh()

func box(size_:Vector3) -> BoxMesh:
	var b:=BoxMesh.new();b.size=size_;return b

func drum(top:float,bottom:float,height:float) -> CylinderMesh:
	var c:=CylinderMesh.new()
	c.top_radius=top;c.bottom_radius=bottom;c.height=height
	c.radial_segments=22
	return c

func mesh(parent:Node3D,m:Mesh,material:Material,at:=Vector3.ZERO) -> MeshInstance3D:
	return room.props.visual(parent,m,material,at)

func link(parent:Node3D,a:Vector3,b:Vector3,r:float,m:Material) -> void:
	var bar:=mesh(parent,drum(r*.83,r,(a-b).length()),m,(a+b)*.5)
	bar.basis=Basis(Quaternion(Vector3.UP,(b-a).normalized()))

func can_mesh() -> ArrayMesh:
	var m:=SurfaceTool.new()
	m.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring:Array[Vector2]=[Vector2(.002,-.098),Vector2(.087,-.098),Vector2(.096,-.085),Vector2(.102,.078),Vector2(.100,.091),Vector2(.089,.091),Vector2(.087,-.074),Vector2(.002,-.074)]
	for p in ring.size()-1:
		for i in 24:
			for k:Vector2i in [Vector2i(0,0),Vector2i(1,0),Vector2i(1,1),Vector2i(0,0),Vector2i(1,1),Vector2i(0,1)]:
				var angle:=TAU*float(i+k.y)/24.
				var r:Vector2=ring[p+k.x]
				m.add_vertex(Vector3(cos(angle)*r.x,r.y,sin(angle)*r.x))
	m.generate_normals()
	return m.commit()

func make_plant() -> void:
	var leaves:=SurfaceTool.new()
	leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tender:=room.props.material("87936c",.78) as StandardMaterial3D
	tender.albedo_color=Color.WHITE
	tender.vertex_color_use_as_albedo=true
	tender.cull_mode=BaseMaterial3D.CULL_DISABLED
	var stem:=room.props.material("79664a",.83) as StandardMaterial3D
	for i in 7:
		var a:=float(i)*2.399963
		var dir:=Vector3(cos(a),0,sin(a))
		var side:=dir.cross(Vector3.UP)
		var edge:=POT+Vector3.UP*(.42+.045*sin(float(i)*2.2))+dir*(.065+.009*i)
		link(self,POT+Vector3.UP*.274,edge,.0019,stem)
		for j in 3:
			var f:=float(j+1)*.26
			var base:= (POT+Vector3.UP*.28).lerp(edge,f)
			var d:Vector3=side*(1. if (i+j)%2==0 else -1.)
			var tip:=base+dir*.044+d*.033+Vector3.UP*(.025+.009*(j%2))
			var mid:=base.lerp(tip,.50)+Vector3.UP*.009
			var ridge:=d.cross(Vector3.UP)
			var le:=mid+ridge*.015
			var ri:=mid-ridge*.013
			leaf_tri(leaves,base,le,mid,Color("#52653a").lerp(Color("#7c975a"),.33+f*.57))
			leaf_tri(leaves,mid,ri,base,Color("#66834a"))
			leaf_tri(leaves,le,tip,mid,Color("#738e4c"))
			leaf_tri(leaves,tip,ri,mid,Color("#637d41"))
	leaves.generate_normals()
	mesh(self,leaves.commit(),tender)

func leaf_tri(s:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,col:Color) -> void:
	for v in [a,b,c]:
		s.set_color(col)
		s.add_vertex(v)

func refresh() -> void:
	if not can:return
	var wet:bool=int(data.watered_day)==int(room.s.day)
	soil_material.albedo_color=Color("#352a1e") if wet else Color("#5d4934")
	soil_material.roughness=.53 if wet else .93
	last_day=int(room.s.day)
	water_plane.visible=int(data.water)>0
	can.mass=.38+.2*int(data.water)

func maintain_day() -> void:
	if can and last_day!=int(room.s.day):refresh()

func holding() -> bool:
	return is_instance_valid(can) and room.props.held==can

func aim(at:Vector3,near:=1.75,alignment:=.88) -> bool:
	var v:Vector3=at-room.camera.global_position
	var length:=v.length()
	return length<near and length>.05 and -room.camera.global_basis.z.dot(v/length)>alignment

func station() -> String:
	if not holding():return ""
	if room.player.position.z>3.21 and aim(POT+Vector3.UP*.29,1.68,.90):return "plant"
	if room.player.position.z< -3.70 and aim(FILL,1.60,.88):return "fill"
	if aim(REST-Vector3.UP*.09,1.55,.94):return "return"
	return ""

func prompt(key:String) -> String:
	if key=="herb_pot":
		return "E   查看阳台香草" if int(data.watered_day)!=int(room.s.day) else "E   查看刚浇过的香草"
	return "E   拿起搪瓷浇水壶"

func door_in_reach() -> bool:
	if not holding() or bool(home.d.balcony):return false
	var hit:Dictionary=room.props.hand_ray(room.camera,1.84)
	var body:Variant=hit.get("collider")
	return body!=null and body.get_meta("action","")=="home_balcony"

func front_in_reach() -> bool:
	if not holding() or home.courtyard.opened or absf(room.player.position.x-9.58)>1.9:return false
	var hit:Dictionary=room.props.hand_ray(room.camera,1.86)
	var body:Variant=hit.get("collider")
	return body!=null and body.get_meta("action","")=="home_entry_door"

func push_glass() -> bool:
	if effect!="":return false
	if door_in_reach():home.use("home_balcony")
	elif front_in_reach():home.use("home_entry_door")
	else:return false
	return true

func held_hint() -> String:
	if not holding():return ""
	if effect!="":return "水正在流动   /   E 放手"
	if door_in_reach():return "E   用空着的手推开阳台玻璃门"
	if front_in_reach():return "E   用空着的手推开前院门"
	if home.garden.habitat.focus(self):
		if home.garden.habitat.filled():return "鸟浴盆已满 · 退到长椅附近观察"
		return "F   往鸟浴盆添水" if int(data.water)>0 else "壶空了 · 回厨房水槽按 F 接水"
	var pot:int=home.garden.focused(self)
	if pot>=0:return home.garden.held_prompt(pot,int(data.water))
	match station():
		"fill":return "F   在厨房水槽接水" if int(data.water)<CAPACITY else "浇水壶已装满"
		"plant":
			if int(data.watered_day)==int(room.s.day):return "土还湿，不用再浇"
			return "F   给香草浇水" if int(data.water)>0 else "浇水壶空了 · 去厨房水槽接水"
		"return":return "F   将浇水壶放回木架"
	return "浇水壶 %d/%d   ·   %s   /   E 放下"%[int(data.water),CAPACITY,"去前院花圃或阳台香草" if int(data.water)>0 else "在厨房水槽接水"]

func use(key:String) -> void:
	if key=="herb_can":
		if room.props.held and not holding():return
		room.props.take(can)
		room.props.keep_rotation=true
		room.props.aim_rotation=Quaternion(Vector3.UP,room.yaw+.36)
		room.hud.tell("拿起浇水壶。去厨房水槽接水，或直接到阳台照料香草。" if int(data.water)>0 else "拿起空壶。去厨房对准水槽按 F 接水。")
	else:
		room.hud.tell("香草今天已经浇过，土色变深了。" if int(data.watered_day)==int(room.s.day) else "土有些干。卧室移门外的小木架上有浇水壶。")

func use_held() -> bool:
	if not holding():return false
	if effect!="":return true
	if home.garden.habitat.focus(self):
		if home.garden.habitat.filled():room.hud.tell("水盆已经满了。")
		elif int(data.water)<=0:room.hud.tell("壶里没水了，回厨房接一点。")
		else:
			data.water=int(data.water)-1
			home.garden.habitat.fill()
			start_effect("garden",home.garden.habitat.BASIN+Vector3.UP*.015)
			refresh()
			room.save_game()
			room.hud.tell("把水倒进盆里了。退到长椅附近等一会儿。")
		return true
	var garden_pot:int=home.garden.focused(self)
	if garden_pot>=0:
		if home.garden.stage(garden_pot)!=1:room.hud.tell("这盆暂不用浇。")
		elif int(data.water)<=0:room.hud.tell("壶里没水了，回厨房接一点。")
		else:
			data.water=int(data.water)-1
			home.garden.wet(garden_pot)
			start_effect("garden",home.garden.soil_at(garden_pot))
			refresh()
			room.hud.tell("水渗进陶盆了。过会儿回来看看新芽。")
		return true
	match station():
		"fill":
			if int(data.water)>=CAPACITY:room.hud.tell("壶已经装满。")
			else:
				data.water=CAPACITY
				start_effect("fill")
				room.hud.tell("接满了。可以浇前院陶盆或阳台左侧的香草。")
		"plant":
			if int(data.watered_day)==int(room.s.day):
				room.hud.tell("土还湿，今天不用再浇。")
			elif int(data.water)<=0:room.hud.tell("先去厨房水槽接水。")
			else:
				data.water=int(data.water)-1
				data.watered_day=int(room.s.day)
				data.visits=int(data.visits)+1
				home.household.ledger.add("给阳台香草浇水")
				start_effect("plant")
				room.hud.tell("水渗进土里。可以把壶放回卧室移门外的木架。")
		"return":
			room.props.put_down(can,Transform3D(Basis.IDENTITY,REST+Vector3(.003,-.001,-.027)))
			room.sfx("wood",REST,-17.)
			room.hud.tell("浇水壶回到木架上了。")
		_:return false
	refresh()
	room.save_game()
	return true

func start_effect(which:String,target:=Vector3.ZERO) -> void:
	effect=which
	elapsed=0.
	last_turn=room.props.aim_rotation
	pour_at=target if which=="garden" else POT+Vector3.UP*.284
	sound.position=FILL if which=="fill" else pour_at
	home.play_loop(sound,which!="fill" or not bool(home.d.tap))
	set_process(true)

func _process(dt:float) -> void:
	if room.mode!="play" or not holding():
		stop_effect()
		return
	elapsed+=dt
	if elapsed>=.94:
		stop_effect()
		return
	var f:=smoothstep(0.,.22,elapsed)*(1.-smoothstep(.71,.94,elapsed))
	if effect in ["plant","garden"]:
		room.props.aim_rotation=last_turn*Quaternion(Vector3.BACK,-.83*f)
		line_water(can.to_global(SPOUT),pour_at)
	elif not bool(home.d.tap):
		line_water(FILL+Vector3(0,.29,-.019),can.to_global(Vector3(0,.092,0)))

func line_water(a:Vector3,b:Vector3) -> void:
	var delta:=a-b
	if delta.length_squared()<FUZZ or delta.length()>1.24:
		stream.hide()
		return
	stream.transform=Transform3D(Basis(Quaternion(Vector3.UP,delta.normalized())).scaled_local(Vector3(1.,delta.length(),1.)),(a+b)*.5)
	stream.show()

func stop_effect() -> void:
	if holding():room.props.aim_rotation=last_turn
	effect=""
	stream.hide()
	home.play_loop(sound,false)
	set_process(false)
