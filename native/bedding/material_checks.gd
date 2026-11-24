extends RefCounted
func key(room,k:int,v:=true) -> void:
	var e:=InputEventKey.new()
	e.physical_keycode=k
	e.pressed=v
	room._unhandled_input(e)

func run(t,room) -> void:
	room.start_play()
	var pillow=room.cushion
	var bend=room.shade
	await t.face(Vector3(-.37,.015,-1.44),pillow.body.global_position)
	await t.settle(8)
	# Stand beside the bed. A standing character cannot walk through the mattress.
	if room.action_id!="prop":
		await t.face(Vector3(.201,.015,-1.94),pillow.body.global_position)
		await t.settle(9)
	print("QA UPHOLSTERY body=",pillow.body.global_position," eye=",room.camera.global_position," aim=",room.action_id)
	t.check(room.action_body==pillow.body,"the physical cushion on the duvet is reachable")
	if room.action_body!=pillow.body:return
	key(room,KEY_E)
	await t.settle(12)
	key(room,KEY_G)
	await t.get_tree().create_timer(.68).timeout
	t.check(pillow.squeezing and pillow.fabric.get_blend_shape_value(pillow.indices.Palm)>.42 and room.hands.engaged,"a held cushion compresses under its fabric pressure and grip controls")
	await t.shot("46-feather-cushion")
	key(room,KEY_G,false)
	var button:=InputEventMouseButton.new()
	button.button_index=MOUSE_BUTTON_LEFT
	button.pressed=true
	room._unhandled_input(button)
	await t.get_tree().create_timer(.65).timeout
	var start:Vector3=pillow.body.global_position
	button.pressed=false
	room._unhandled_input(button)
	t.check(not room.props.held and pillow.body.linear_velocity.length()>2.,"a charged release hands velocity to Jolt")
	await t.get_tree().create_timer(1.2).timeout
	t.check(pillow.body.global_position.distance_to(start)>.21 and pillow.body.global_position.y>=.063,"the feather insert lands on a real room collider")
	await t.face(Vector3(-1.79,.015,.74),bend.handle.global_position)
	await t.settle(10)
	t.check(room.action_id=="blind_chain","brass blind-chain loop is reachable independently of the curtain")
	print("QA CHAIN aim=",room.action_id," position=",room.camera.global_position," handle=",bend.handle.global_position)
	if room.action_id!="blind_chain":return
	var saved:float=bend.amount
	button.pressed=true
	room._unhandled_input(button)
	var move:=InputEventMouseMotion.new()
	move.relative=Vector2(0,202)
	room._unhandled_input(move)
	button.pressed=false
	room._unhandled_input(button)
	var drop:float=bend.amount
	var direction:Vector3=bend.blades.get_instance_transform(12).basis.x
	var wheel:=InputEventMouseButton.new()
	wheel.button_index=MOUSE_BUTTON_WHEEL_UP
	wheel.pressed=true
	for i in 7:room._unhandled_input(wheel)
	t.check(drop>saved+.37 and is_equal_approx(drop,bend.amount) and direction.dot(bend.blades.get_instance_transform(12).basis.x)<.85,"chain length and cambered slat pitch can be adjusted separately")
	await t.face(Vector3(.52,.015,1.58),Vector3(-2.69,1.42,-.15))
	await t.settle(30)
	await t.shot("47-ladder-blinds")
	var restored=room.Memory.new()
	restored.restore()
	t.check(absf(restored.data.shade.lift-drop)<.001 and absf(restored.data.shade.tilt-bend.tilt)<.001,"manual slat lift and tilt survive the save")
	key(room,KEY_F3)
	await t.settle(70)
	t.check(room.budget.display and room.budget.gpu>0 and room.budget.draws>0,"performance panel reads native GPU timings and visible draw data")
	print("QA BUDGET hybrid scale=",room.budget.viewport_scale," gpu_ms=",room.budget.gpu," cpu_ms=",room.budget.cpu," draws=",room.budget.draws," primitives=",room.budget.triangles," VRAM_MiB=",room.budget.device_mb," window=",room.get_window().size)
	room.command("quality_2")
	var times:Array[float]=[]
	for j in 85:
		var before:=Time.get_ticks_usec()
		room.yaw+=.023
		await t.settle(1)
		if j>=20:times.append((Time.get_ticks_usec()-before)/1000.)
	times.sort()
	print("QA FRAME path_walking median_ms=",snappedf(times[times.size()/2],.1)," p95_ms=",snappedf(times[floori(times.size()*.95)],.1))
	t.check(room.budget.path_moving and room.env.get("rtgi_max_bounces")==2,"camera movement uses the interactive full-path budget")
	await t.get_tree().create_timer(1.12).timeout
	t.check(not room.budget.path_moving and room.env.get("rtgi_max_bounces")==4,"stopping restores four path bounces for inspection")
