extends RefCounted

func key(room, code:int) -> void:
	var event:=InputEventKey.new()
	event.physical_keycode=code
	event.pressed=true
	room._unhandled_input(event)

func run(t, room) -> void:
	room.start_play()
	room.quiet_walk=true
	await t.face(Vector3(8.01,.015,-.78),Vector3(7.99,.29,-1.04))
	await t.settle(20)
	var actor=room.mirror.resident
	t.check(actor.lower_visible and actor.lower_instances.size()==2,"the eye sees the same skinned boots and trousers as the reflected resident")
	t.check(actor.global_basis.z.dot(Vector3.BACK.rotated(Vector3.UP,actor.body_yaw))>.98,"body yaw remains world-aligned before the mirror is opened")
	await t.shot("embodiment-looking-down")
	var vectors=room.view_motion
	t.check(vectors.initialized and vectors.current_eye.distance_to(room.camera.global_position)<.05,"rendered eye follows the collision body")
	var direction:=InputEventKey.new()
	direction.physical_keycode=KEY_W
	direction.pressed=true
	Input.parse_input_event(direction)
	await room.get_tree().create_timer(.41).timeout
	t.check(vectors.current_eye.distance_to(vectors.previous_eye)>.002,"moving eye retains distinct physics tick endpoints")
	direction=direction.duplicate()
	direction.pressed=false
	Input.parse_input_event(direction)
	await t.settle(14)
	await t.face(Vector3(8.22,.015,-.61),Vector3(4.65,1.55,1.02))
	await t.settle(6)
	t.check(not actor.lower_visible,"hidden lower body stops submitting first-person instances")
	var cup:RigidBody3D=room.props.loose["青釉杯"]
	await t.face(Vector3(-1.51,.016,1.38),cup.global_position)
	key(room,KEY_E)
	await room.get_tree().create_timer(.94).timeout
	t.check(room.props.held==cup,"input picks up the ceramic mug")
	t.check(room.hands.engaged and room.hands.grip_kind=="grip" and room.hands.contact_error<.035,"the wrist locks the authored mug handle without a visible gap")
	var cup_handle:Vector3=cup.global_basis.x
	t.check(cup_handle.dot(room.camera.global_basis.x)>.70 and cup.global_basis.y.dot(Vector3.UP)>.92,"the held mug presents an upright handle to the right hand")
	await t.shot("embodiment-mug-handle")
	# Place on the unobstructed left-front quadrant of the small round table.
	await t.face(room.player.position,Vector3(-2.31,.5275,1.56))
	await t.settle(18)
	key(room,KEY_F)
	await t.settle(20)
	t.check(not room.props.held and not room.hands.engaged,"placing releases the rigid body and retracts the arm")
	t.check(absf(cup.global_position.y-.5885)<.012 and Vector2(cup.global_position.x+2.31,cup.global_position.z-1.56).length()<.095,"the mug foot settles onto the intended table surface")
	room.props.take(cup)
	await room.get_tree().create_timer(.35).timeout
	key(room,KEY_E)
	await t.settle(20)
	t.check(not room.props.held and not room.hands.engaged,"letting go still drops the rigid body and retracts the arm")
	room.open_panel("settings")
	room.command("head_motion")
	room.command("mirror_detail")
	var stored:RefCounted=room.Memory.new()
	stored.restore()
	t.check(stored.data.head_motion==0 and stored.data.mirror_detail==2,"first-person comfort and mirror detail persist independently")
	await t.shot("embodiment-settings")
