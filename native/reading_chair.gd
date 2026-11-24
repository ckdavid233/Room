extends Node

var room
var previous:Transform3D
var old_yaw:=0.
var old_pitch:=0.
var base_yaw:=0.
var yaw_offset:=0.
var seat_pitch:=0.
var quiet:=false
var position:=Vector3(-.012,1.037,2.055)
var active:=false
var time:=0.

func setup(value) -> void:
	room=value
	set_process(false)

func sit() -> void:
	if room.mode!="play" or active:return
	room.props.release()
	room.linen.release()
	previous=room.camera.transform
	old_yaw=room.yaw
	old_pitch=room.pitch
	var watch:=Vector3(-2.94,1.48,-.08)
	var target:=Transform3D(Basis.IDENTITY,position).looking_at(watch)
	base_yaw=target.basis.get_euler().y
	seat_pitch=target.basis.get_euler().x
	yaw_offset=0
	quiet=false
	active=true
	time=0
	room.set_mode("seat")
	room.in_transition=true
	room.sfx("linen",position,-11)
	var move:Tween=room.create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	move.tween_property(room.camera,"position",position,.42)
	move.tween_method(func(t:float):room.camera.basis=Basis(previous.basis.get_rotation_quaternion().slerp(target.basis.get_rotation_quaternion(),t)),0.,1.,.42)
	move.tween_property(room.camera,"fov",59.,.42)
	await move.finished
	room.in_transition=false
	set_process(true)

func stand() -> void:
	if not active:return
	active=false
	set_process(false)
	room.camera.transform=previous
	room.camera.fov=64
	room.yaw=old_yaw
	room.pitch=old_pitch
	room.set_mode("play")
	room.follow_player(.16)
	room.tea.finish_seat()
	room.save_game()

func input(e:InputEvent) -> void:
	if e is InputEventMouseMotion:
		var sens:float=[.00125,.002,.0031][room.s.sensitivity]
		yaw_offset=clampf(yaw_offset-e.relative.x*sens,-1.75,1.75)
		seat_pitch=clampf(seat_pitch-e.relative.y*sens,-.84,1.)
		room.camera.rotation=Vector3(seat_pitch,base_yaw+yaw_offset,0)
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_E,KEY_ESCAPE:stand()
			KEY_TAB:quiet=not quiet
			KEY_F:room.take_photo()
			KEY_V:room.tape.toggle()
			KEY_R:room.tea.drink()

func _process(delta:float) -> void:
	if not active:return
	time+=delta
	room.camera.position=position+Vector3(0,.002*sin(time*1.04),.001*cos(time*.97))
