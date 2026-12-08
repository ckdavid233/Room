extends Node3D
## Salvage the tuner knob from the tea table, restore the receiver, then find two stations.
const KNOB_NAME:="收音机调谐钮"
const TABLE:=Vector3(8.62,.0,2.59)
const KNOB_HOME:=Vector3(6.56,.427,1.02)
const CHANNELS:=["空频","庭院实况","空频","港湾电台","空频"]
var house
var room
var data:Dictionary
var knob:RigidBody3D
var fitted:Node3D
var cabinet:Node3D
var needle:MeshInstance3D
var indicator:StandardMaterial3D
var broadcast:=AudioStreamPlayer3D.new()
var power:=false
var animation:Tween
var dial_animation:Tween
var station:=-1

func setup(h) -> void:
	house=h;room=h.room
	if not house.d.get("radio_repair") is Dictionary:house.d.radio_repair={}
	data=house.d.radio_repair
	data.fitted=bool(data.get("fitted",false))
	data.band=clampi(int(data.get("band",0)),0,CHANNELS.size()-1)
	data.heard=clampi(int(data.get("heard",0)),0,3)
	var walnut:StandardMaterial3D=room.props.material("654733",.57)
	var coffee:StandardMaterial3D=room.props.material("463023",.64)
	var gold:StandardMaterial3D=room.props.material("b99054",.39,.72)
	var ivory:StandardMaterial3D=room.props.material("d9bb81",.66)
	var grill:StandardMaterial3D=room.props.material("5b4b3a",.92)
	var window:StandardMaterial3D=room.props.material("343d30",.33)
	var black:StandardMaterial3D=room.props.material("2d2720",.75)
	indicator=room.props.material("775232",.38)
	indicator.emission_enabled=true
	indicator.emission=Color("#ffc77c")
	indicator.emission_energy_multiplier=0.
	var rack:StaticBody3D=house.block(TABLE+Vector3.UP*.35,Vector3(.40,.70,.44))
	visual(rack,box(Vector3(.407,.041,.448)),walnut,Vector3.UP*.343)
	for x in [-.158,.158]:
		for z in [-.165,.165]:
			visual(rack,box(Vector3(.028,.653,.028)),coffee,Vector3(x,-.022,z))
	cabinet=Node3D.new();add_child(cabinet)
	cabinet.position=TABLE+Vector3.UP*.821
	cabinet.rotation.y=-PI*.5
	visual(cabinet,box(Vector3(.344,.200,.171)),walnut)
	visual(cabinet,box(Vector3(.316,.168,.013)),coffee,Vector3(0,0,.087))
	visual(cabinet,box(Vector3(.151,.126,.010)),grill,Vector3(-.072,.004,.095))
	for row in 5:
		visual(cabinet,box(Vector3(.139,.0025,.002)),gold,Vector3(-.071,-.036+.019*row,.102))
	visual(cabinet,box(Vector3(.106,.044,.006)),ivory,Vector3(.079,.044,.097))
	visual(cabinet,box(Vector3(.104,.018,.006)),window,Vector3(.079,.048,.102))
	for n in 5:
		visual(cabinet,box(Vector3(.0015,.012,.002)),ivory,Vector3(.039+.020*n,.048,.107))
	needle=visual(cabinet,box(Vector3(.0028,.030,.003)),indicator,Vector3(.039,.046,.110))
	visual(cabinet,box(Vector3(.019,.009,.005)),indicator,Vector3(.075,-.050,.101))
	visual(cabinet,cylinder(.018,.018,.013),black,Vector3(.130,-.035,.106)).rotation.x=PI*.5
	fitted=Node3D.new();cabinet.add_child(fitted)
	fitted.position=Vector3(.130,-.035,.111)
	dial(fitted,gold,black,ivory)
	house.hit(cabinet.to_global(Vector3(0.,0.,.064)),Vector3(.133,.197,.332),"radio_receiver")
	visual(self,box(Vector3(.143,.018,.132)),coffee,KNOB_HOME-Vector3.UP*.031)
	var s:=CylinderShape3D.new();s.radius=.035;s.height=.061
	knob=room.props.body(KNOB_NAME,.14,KNOB_HOME,s,room.s.props)
	knob.set_meta("action","home_radio_knob")
	knob.set_meta("impact_sound","brass_hit")
	knob.set_meta("grip_point",Vector3(.024,.014,0.))
	knob.set_meta("grip_close",.46)
	knob.set_meta("carry_view_offset",Vector2(.10,-.105))
	var loose_dial:=Node3D.new();knob.add_child(loose_dial);loose_dial.rotation.x=-PI*.5
	dial(loose_dial,gold,black,ivory)
	cabinet.add_child(broadcast)
	broadcast.position=Vector3(-.07,0,.091)
	broadcast.unit_size=.9;broadcast.max_distance=10.;broadcast.volume_db=-17.
	var bus:=AudioServer.get_bus_index("RoomReceiver")
	if bus<0:
		AudioServer.add_bus()
		bus=AudioServer.bus_count-1
		AudioServer.set_bus_name(bus,"RoomReceiver")
		var room_bus:=AudioServer.get_bus_index("Room")
		if room_bus>=0:AudioServer.set_bus_send(bus,"Room")
		var hi:=AudioEffectHighPassFilter.new();hi.cutoff_hz=185.;AudioServer.add_bus_effect(bus,hi)
		var lo:=AudioEffectLowPassFilter.new();lo.cutoff_hz=2870.;AudioServer.add_bus_effect(bus,lo)
	broadcast.bus="RoomReceiver"
	refresh(false)

func box(size_:Vector3) -> BoxMesh:
	var b:=BoxMesh.new();b.size=size_;return b

func cylinder(r0:float,r1:float,height:float) -> CylinderMesh:
	var c:=CylinderMesh.new()
	c.top_radius=r0;c.bottom_radius=r1;c.height=height;c.radial_segments=22
	return c

func visual(parent:Node3D,resource:Mesh,m:Material,p:=Vector3.ZERO) -> MeshInstance3D:
	return room.props.visual(parent,resource,m,p)

func dial(parent:Node3D,gold:Material,black:Material,ivory:Material) -> void:
	visual(parent,cylinder(.024,.031,.032),gold,Vector3(0,0,.010)).rotation.x=PI*.5
	visual(parent,cylinder(.026,.027,.010),black,Vector3(0,0,.024)).rotation.x=PI*.5
	visual(parent,box(Vector3(.003,.013,.002)),ivory,Vector3(0,.012,.030))

func holding() -> bool:return is_instance_valid(knob) and room.props.held==knob

func receiver_in_reach() -> bool:
	var to:Vector3=cabinet.to_global(Vector3(0,0,.10))-room.camera.global_position
	return to.length()<1.49 and to.length_squared()>.01 and -room.camera.global_basis.z.dot(to.normalized())>.91 and cabinet.to_local(room.camera.global_position).z>.12

func held_hint() -> String:
	return "F   把调谐钮装回收音机" if receiver_in_reach() else "调谐钮 · 装回客厅窗边收音机   /   E 放下"

func prompt(key:String) -> String:
	if key=="radio_knob":return "E   拿起松脱的收音机调谐钮"
	if not bool(data.fitted):return "收音机缺调谐钮 · 茶几上可能有"
	return "E   关收音机   /   R 调频 · "+CHANNELS[int(data.band)] if power else "E   打开收音机   /   R 调频"

func attach_knob() -> bool:
	if not holding() or not receiver_in_reach() or bool(data.fitted):return false
	room.props.release()
	data.fitted=true
	fitted.scale=Vector3.ONE*.75
	refresh(false)
	animation=create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	animation.tween_property(fitted,"scale",Vector3.ONE,.24)
	room.hands.touch_node(fitted,Vector3(0,0,.023),"press",.48)
	room.sfx("peg",fitted.global_position,-11.)
	room.hud.tell("调谐钮装回去了。对准收音机按 E 通电，按 R 慢慢调频。")
	room.save_game()
	return true

func use(key:String,alternate:bool) -> void:
	if key=="radio_knob":
		if alternate or bool(data.fitted) or room.props.held:return
		room.props.take(knob)
		room.hud.tell("找到调谐钮了。到客厅窗边对准收音机按 F 装回。")
		return
	if not bool(data.fitted):
		room.hud.tell("先到茶几找松脱的调谐钮。")
		return
	if not receiver_in_reach():
		room.hud.tell("靠近收音机再调试。")
		return
	if alternate:
		data.band=(int(data.band)+1)%CHANNELS.size()
		room.hands.touch_node(fitted,Vector3(0,0,.028),"dial",.42)
		room.sfx("dial",fitted.global_position,-15.)
	else:
		power=not power
		room.hands.touch_node(cabinet,Vector3(.075,-.050,.106),"press",.39)
		room.sfx("switch",cabinet.global_position,-13.)
	refresh(true)
	room.save_game()

func refresh(animate:bool) -> void:
	fitted.visible=bool(data.fitted)
	knob.visible=not fitted.visible
	knob.freeze=fitted.visible
	knob.collision_layer=0 if fitted.visible else 1
	knob.collision_mask=0 if fitted.visible else 1
	var target:float=.039+.020*int(data.band)
	if dial_animation:dial_animation.kill()
	if animate:
		dial_animation=create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		dial_animation.tween_property(needle,"position:x",target,.20)
		dial_animation.tween_property(fitted,"rotation:z",-.50*int(data.band),.20)
	else:
		needle.position.x=target
		fitted.rotation.z=-.50*int(data.band)
	var active:=int(data.band) if power and int(data.band) in [1,3] else -1
	indicator.emission_energy_multiplier=1.3 if active>=0 else (.19 if power else 0.)
	if active==station:return
	station=active
	broadcast.stop()
	if station<0:return
	var track:AudioStream=load("res://home/receiver_court.wav") if station==1 else preload("res://audio/harbour_diesel.ogg")
	if track:
		broadcast.stream=track.duplicate() as AudioStream
		if broadcast.stream is AudioStreamOggVorbis:broadcast.stream.loop=true
		if broadcast.stream is AudioStreamWAV:
			broadcast.stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
			broadcast.stream.loop_end=broadcast.stream.data.size()/2
		if DisplayServer.get_name()!="headless":broadcast.play()
	var heard_bit:=1 if station==1 else 2
	if (int(data.heard)&heard_bit)==0:
		data.heard=int(data.heard)|heard_bit
		house.household.ledger.add("收音机收到"+CHANNELS[station])
	room.hud.tell("收音机 · "+CHANNELS[station])
