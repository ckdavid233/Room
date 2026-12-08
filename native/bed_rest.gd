extends Node

const PILLOW:=Vector3(-1.43,.966,-2.345)
var room
var active:=false
var covered:=false
var quiet:=false
var previous:=Transform3D.IDENTITY
var saved_yaw:=0.
var saved_pitch:=0.
var base_yaw:=0.
var yaw_offset:=0.
var pitch:=.045
var body:=0.
var cover:=0.
var clock:=0.
var pause:=0.
var original:=PackedVector3Array()
var pillow:MeshInstance3D
var tween:Tween
var fx_bus:=-1
var absorb:=AudioEffectLowPassFilter.new()
var filtered:=false

func setup(game) -> void:
	room=game
	set_process(false)

func make_pillow() -> void:
	if pillow:return
	pillow=room.finish.part("亚麻大枕 · 左")
	if not pillow or not pillow.mesh:return
	var old:Mesh=pillow.mesh
	# Keep the underside resting on the mattress, with a soft uplift around the head.
	var low:=INF
	var high:=-INF
	for surface in old.get_surface_count():
		var sample:PackedVector3Array=old.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
		for vertex in sample:
			var y:=pillow.to_global(vertex).y
			low=minf(low,y)
			high=maxf(high,y)
	var height:=maxf(.012,high-low)
	var shaped:=ArrayMesh.new()
	shaped.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_RELATIVE
	shaped.add_blend_shape("HeadRest")
	for s in old.get_surface_count():
		var arrays:=old.surface_get_arrays(s)
		var morph:Array=[]
		morph.resize(Mesh.ARRAY_MAX)
		var verts:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var offset:=PackedVector3Array()
		offset.resize(verts.size())
		for i in verts.size():
			var world:=pillow.to_global(verts[i])
			var dx:=world.x-PILLOW.x
			var dz:=world.z-PILLOW.z
			var radius:=dx*dx/.032+dz*dz/.022
			var weight:=exp(-radius)
			var top:=smoothstep(.16,.76,(world.y-low)/height)
			var loft:=.008*exp(-pow((radius-1.36)/.49,2.))*(1.-weight)
			offset[i]=pillow.global_basis.inverse()*Vector3(dx*.17*weight,loft-.053*weight,dz*.16*weight)*top
		morph[Mesh.ARRAY_VERTEX]=offset
		if arrays[Mesh.ARRAY_NORMAL]!=null:
			var zero:=PackedVector3Array()
			zero.resize(verts.size())
			morph[Mesh.ARRAY_NORMAL]=zero
		if arrays[Mesh.ARRAY_TANGENT]!=null:
			var tg:=PackedFloat32Array()
			tg.resize(verts.size()*4)
			morph[Mesh.ARRAY_TANGENT]=tg
		shaped.add_surface_from_arrays(old.surface_get_primitive_type(s),arrays,[morph])
		shaped.surface_set_material(s,old.surface_get_material(s))
	pillow.mesh=shaped

func get_in() -> void:
	if active or room.mode not in ["rest","play"]:return
	if room.linen.making:
		room.hud.tell("等被面落平再躺下。")
		return
	room.linen.release(false)
	var linen=room.linen
	if linen.ready_rig:
		if not is_equal_approx(linen.current_pose,room.poses.bed):linen.reset(false)
		original=linen.points.duplicate()
		linen.set_physics_process(false)
	make_pillow()
	previous=room.camera.global_transform
	saved_yaw=room.yaw
	saved_pitch=room.pitch
	active=true
	covered=false
	quiet=false
	body=0.
	cover=0.
	clock=0.
	yaw_offset=0
	pitch=.045
	var end:=Transform3D(Basis.IDENTITY,PILLOW).looking_at(PILLOW+Vector3(-.45,.032,1.))
	base_yaw=end.basis.get_euler().y
	room.set_mode("bedrest")
	room.in_transition=true
	room.sfx("linen",PILLOW,-7)
	var start:=previous.origin
	var q0:=previous.basis.get_rotation_quaternion()
	var q1:=end.basis.get_rotation_quaternion()
	var edge:=Vector3(clampf(start.x,-2.20,.13),1.24,clampf(start.z,-1.96,-.72))
	tween=room.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_method(func(x:float):
		room.camera.global_position=start.bezier_interpolate(edge,PILLOW+Vector3(.17,.07,.11),PILLOW,x)
		room.camera.global_basis=Basis(q0.slerp(q1,x))
		room.camera.fov=lerpf(64.,69.,x)
		body=smoothstep(.16,1.,x)
		shape_cloth(),0.,1.,1.04)
	await tween.finished
	room.in_transition=false
	set_process(true)

func shape_cloth() -> void:
	if pillow:pillow.set_blend_shape_value(0,body)
	var linen=room.linen
	if not linen.ready_rig or original.size()!=linen.bones.size():return
	for i in original.size():
		var p:Vector3=linen.rig.to_global(original[i])
		var dx:=p.x-PILLOW.x
		var z:=p.z+1.55
		var torso:=exp(-dx*dx/.163-z*z/.49)
		var thigh:=exp(-dx*dx/.12-pow((p.z+.85)/.57,2.))
		var edge:=exp(-dx*dx/.30-pow((p.z+1.90)/.43,2.))
		var breathing:=.0037*sin(clock*.98)*torso
		var offset:=Vector3(.024*dx*torso,.096*torso+.057*thigh+breathing,0.)*body
		offset+=Vector3(-dx*.034,.096*edge,-.189*edge)*cover
		linen.points[i]=original[i]+linen.rig.global_basis.inverse()*offset
	linen.apply_joints()

func acoustics() -> void:
	if fx_bus<0:
		fx_bus=AudioServer.get_bus_index("Room")
		AudioServer.add_bus_effect(fx_bus,absorb)
	var idx:=AudioServer.get_bus_effect_count(fx_bus)-1
	AudioServer.set_bus_effect_enabled(fx_bus,idx,cover>.015)
	absorb.cutoff_hz=lerpf(19000.,5100.,cover)
	filtered=cover>.015

func toggle_cover() -> void:
	covered=not covered
	room.sfx("linen",PILLOW+Vector3(.1,-.2,.3),-8)
	room.hud.tell("被角拉到胸口。" if covered else "把被角轻轻放下。")

func leave(instantly:=false) -> void:
	if not active:return
	active=false
	set_process(false)
	if tween and tween.is_running():tween.kill()
	var from:Transform3D=room.camera.global_transform
	var begin_body:=body
	var begin_cover:=cover
	if not instantly:
		room.in_transition=true
		room.sfx("linen",PILLOW,-8)
		tween=room.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tween.tween_method(func(f:float):
			room.camera.global_transform=from.interpolate_with(previous,f)
			body=begin_body*(1.-f)
			cover=begin_cover*(1.-f)
			shape_cloth(),0.,1.,.55)
		await tween.finished
	restore()

func restore() -> void:
	body=0.
	cover=0.
	shape_cloth()
	if filtered:acoustics()
	var linen=room.linen
	if linen.ready_rig and original.size()==linen.bones.size():
		linen.points=original.duplicate()
		linen.last=original.duplicate()
		linen.settled=true
		linen.apply_joints()
	original.clear()
	room.yaw=saved_yaw
	room.pitch=saved_pitch
	room.camera.global_transform=previous
	room.camera.fov=64.
	room.in_transition=false
	room.set_mode("play")
	room.follow_player(.1)

func input(e:InputEvent) -> void:
	if e is InputEventMouseMotion:
		var sens:float=[.00125,.002,.0031][room.s.sensitivity]
		yaw_offset=clampf(yaw_offset-e.relative.x*sens,-1.72,1.72)
		pitch=clampf(pitch-e.relative.y*sens,-.59,1.23)
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_E,KEY_ESCAPE:leave()
			KEY_G:toggle_cover()
			KEY_R:
				room.return_mode="bedrest"
				room.set_mode("rest")
			KEY_TAB:quiet=not quiet
			KEY_V:room.tape.toggle()
			KEY_P:room.take_photo()

func _process(dt:float) -> void:
	if not active or room.mode!="bedrest" or room.in_transition:return
	clock+=dt
	var was:=cover
	cover=move_toward(cover,float(covered),dt*1.5)
	pause+=dt
	if pause>.050 or was!=cover:
		pause=0
		shape_cloth()
		if was!=cover:acoustics()
	room.camera.global_position=PILLOW+Vector3(0,.0024*sin(clock*.98),.0015*cos(clock*.97))
	room.camera.rotation=Vector3(pitch,base_yaw+yaw_offset,-.052)
