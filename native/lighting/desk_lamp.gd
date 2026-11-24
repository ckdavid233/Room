extends Node3D
## Two coordinates drive the original articulated rig. Each pose uses its
## measured bulb, hinge and cable geometry from the same Blender evaluation.
const BRIGHTNESS:=[0.,.46,1.05,1.85]
const KELVIN:=[2700,3400,4500,5600]
const TINT:=[Color("#ffc18c"),Color("#ffd7ac"),Color("#ffe8ce"),Color("#fff5eb")]
var room
var rig:Node3D
var parts:Array[MeshInstance3D]=[]
var names:Array=[]
var samples:Array=[]
var bends:Array[int]=[]
var active_weights:PackedInt32Array=[]
var emitter:=SpotLight3D.new()
var bulb:StandardMaterial3D
var head:=StaticBody3D.new()
var state:Dictionary
var grab:=false
var inspect:=false
var pose:Transform3D
var fov:=64.
var optical_center:=Vector3.ZERO
var optical_axis:=Vector3.DOWN
var last_shade:=Vector3.ZERO
var meter
var travel:=0.

func setup(game) -> void:
	room=game
	var anchor:Node3D=room.room_model.find_child("BalancedTaskLamp",true,false)
	global_transform=anchor.global_transform
	rig=preload("res://lighting/balanced-lamp.glb").instantiate()
	add_child(rig)
	var raw:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://lighting/mechanism.json"))
	names=raw.names
	for n in names:
		var part:=rig.find_child(n,true,false) as MeshInstance3D
		parts.append(part)
		if part.get_blend_shape_count()>0:bends.append(parts.size()-1)
		if n=="lamp_head":
			for j in part.get_surface_override_material_count():
				var mat:=part.get_active_material(j) as StandardMaterial3D
				if mat and ("light" in mat.resource_name.to_lower() or mat.emission_enabled):
					bulb=mat.duplicate()
					part.set_surface_override_material(j,bulb)
	for row:Dictionary in raw.poses:
		var joints:Array[Transform3D]=[]
		for a:Array in row.parts:
			joints.append(Transform3D(Basis(Vector3(a[0],a[1],a[2]),Vector3(a[3],a[4],a[5]),Vector3(a[6],a[7],a[8])),Vector3(a[9],a[10],a[11])))
		samples.append({"joints":joints,"bulb":room.vec(row.bulb),"axis":room.vec(row.axis),"pivot":room.vec(row.pivot)})
	state=room.s.task_light
	var defaults:={"reach":.64,"height":.46,"yaw":-2.23,"tilt":.41,"level":0,"memory":2,"temp":1}
	for item in defaults:
		if typeof(state.get(item))!=typeof(defaults[item]):state[item]=defaults[item]
	state.reach=clampf(float(state.reach),.0,1.)
	state.height=clampf(float(state.height),.0,1.)
	state.yaw=clampf(float(state.yaw),-3.30,-.95)
	state.tilt=clampf(float(state.tilt),-.18,.94)
	state.level=clampi(int(state.level),0,3)
	state.memory=clampi(int(state.memory),1,3)
	state.temp=clampi(int(state.temp),0,3)
	add_child(head)
	head.set_meta("action","task_lamp")
	var pick:=SphereShape3D.new()
	pick.radius=.131
	room.props.collision(head,pick,Vector3.ZERO)
	add_child(emitter)
	emitter.spot_range=4.3
	emitter.spot_angle=44.
	emitter.spot_angle_attenuation=1.25
	emitter.spot_attenuation=1.61
	emitter.light_size=.028
	emitter.shadow_enabled=true
	emitter.shadow_bias=.025
	emitter.shadow_normal_bias=.52
	apply_pose()
	illuminate()
	meter=preload("res://lighting/meter.gd").new()
	room.add_child(meter)
	meter.setup(room,self)

func mix_matrix(a:Transform3D,b:Transform3D,t:float) -> Transform3D:
	return Transform3D(Basis(a.basis.x.lerp(b.basis.x,t),a.basis.y.lerp(b.basis.y,t),a.basis.z.lerp(b.basis.z,t)),a.origin.lerp(b.origin,t))

func vector_sample(key:String,ids:Array,fx:float,fy:float) -> Vector3:
	var a:Vector3=samples[ids[0]][key]
	var b:Vector3=samples[ids[1]][key]
	var c:Vector3=samples[ids[2]][key]
	var d:Vector3=samples[ids[3]][key]
	return a.lerp(b,fx).lerp(c.lerp(d,fx),fy)

func apply_pose() -> void:
	var uv:=Vector2(float(state.reach),float(state.height))*4.
	var x:=mini(3,floori(uv.x))
	var y:=mini(3,floori(uv.y))
	var f:=uv-Vector2(x,y)
	var k:=y*5+x
	var ids:=[k,k+1,k+5,k+6]
	var pivot:=vector_sample("pivot",ids,f.x,f.y)
	var axis:=vector_sample("axis",ids,f.x,f.y).normalized()
	var tilt:=Basis(axis.cross(Vector3.DOWN).normalized(),float(state.tilt))
	var base:=Basis(Vector3.UP,float(state.yaw))
	optical_axis=(base*tilt*axis).normalized()
	optical_center=base*(pivot+tilt*(vector_sample("bulb",ids,f.x,f.y)-pivot))
	for j in parts.size():
		var low:=mix_matrix(samples[ids[0]].joints[j],samples[ids[1]].joints[j],f.x)
		var high:=mix_matrix(samples[ids[2]].joints[j],samples[ids[3]].joints[j],f.x)
		var joint:=mix_matrix(low,high,f.y)
		if names[j] in ["lamp_head","lamp_head_button"]:
			joint.origin=pivot+tilt*(joint.origin-pivot)
			joint.basis=tilt*joint.basis
		if names[j]!="lamp_base_pivot":joint=Transform3D(base,Vector3.ZERO)*joint
		parts[j].transform=joint
	for j in bends:
		for old in active_weights:parts[j].set_blend_shape_value(old,0.)
		var weights:=[(1.-f.x)*(1.-f.y),f.x*(1.-f.y),(1.-f.x)*f.y,f.x*f.y]
		for n in 4:parts[j].set_blend_shape_value(ids[n],weights[n])
	active_weights=PackedInt32Array(ids)
	emitter.transform=Transform3D(Basis.looking_at(optical_axis,Vector3.UP),optical_center+optical_axis*.087)
	head.position=optical_center-optical_axis*.018
	last_shade=parts[names.find("lamp_head_button")].global_position

func illuminate() -> void:
	var level:int=state.level
	var idx:int=state.temp
	emitter.visible=level>0
	emitter.light_color=TINT[idx]
	emitter.light_energy=BRIGHTNESS[level]
	if bulb:
		bulb.emission_enabled=level>0
		bulb.emission=TINT[idx]
		bulb.emission_energy_multiplier=2.5*BRIGHTNESS[level]
	room.reflection_due=.75

func adjust(which:String) -> void:
	match which:
		"on":state.level=0 if int(state.level)>0 else int(state.memory)
		"power":
			state.memory=int(state.level)%3+1
			state.level=state.memory
		"color":state.temp=(int(state.temp)+1)%KELVIN.size()
	illuminate()
	room.hands.touch(last_shade,"dial",.36)
	room.sfx("switch",last_shade,-12.)
	if not inspect:room.hud.tell(readout())
	room.save_game()

func readout() -> String:
	return "建筑师灯   /   "+("已熄灯" if int(state.level)==0 else "%d 档   ·   %d K"%[state.level,KELVIN[int(state.temp)]])

func open() -> void:
	if room.mode!="play":return
	pose=room.camera.transform
	fov=room.camera.fov
	room.set_mode("task_light")
	inspect=true
	room.hud.notice=""
	room.camera.global_position=Vector3(2.44,1.43,-1.39)
	room.camera.look_at(Vector3(2.56,1.03,-2.34))
	room.camera.fov=47.
	meter.show_reference()

func close() -> void:
	release()
	inspect=false
	meter.hide_reference()
	room.camera.transform=pose
	room.camera.fov=fov
	room.set_mode("play")

func release() -> void:
	if not grab:return
	grab=false
	room.reflection_due=.48
	room.save_game()

func input(e:InputEvent) -> bool:
	var near:bool=inspect or room.action_id=="task_lamp"
	if inspect and e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_ESCAPE,KEY_T:close();return true
			KEY_E:adjust("on");return true
			KEY_M:meter.sample();return true
			KEY_C:meter.set_origin();return true
			KEY_Z:meter.zoom();return true
			KEY_ENTER,KEY_KP_ENTER:meter.record_study();return true
	if near and e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_R:adjust("color");return true
			KEY_F:adjust("power");return true
	var button:bool=e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT
	var hold:bool=e is InputEventKey and e.physical_keycode==KEY_G and not e.echo
	if button or hold:
		if e.pressed and near and not room.props.held:
			grab=true
			travel=0.
			return true
		if not e.pressed and grab:release();return true
	if grab and e is InputEventMouseMotion:
		var delta:Vector2=e.relative
		if e.shift_pressed:
			state.yaw=clampf(float(state.yaw)-delta.x*.006,-3.30,-.95)
		else:
			state.reach=clampf(float(state.reach)-delta.x*.004,0,1)
			state.height=clampf(float(state.height)-delta.y*.005,0,1)
		if travel<3. and travel+delta.length()>=3.:room.sfx("wood",last_shade,-24.)
		travel+=delta.length()
		apply_pose()
		return true
	if near and e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		state.tilt=clampf(float(state.tilt)+(.085 if e.button_index==MOUSE_BUTTON_WHEEL_DOWN else -.085),-.18,.94)
		apply_pose()
		room.reflection_due=.5
		room.save_game()
		return true
	return false
