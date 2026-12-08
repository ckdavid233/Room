extends RefCounted
## Real game bodies, actual Jolt queries and key-driven placement.
var t
var room

func ticks(n:int) -> void:
	for i in n:await room.get_tree().physics_frame

func key(code:int) -> void:
	var evt:=InputEventKey.new()
	evt.physical_keycode=code
	evt.pressed=true
	room._unhandled_input(evt)

func park(prop:RigidBody3D,at:Vector3) -> void:
	prop.freeze=true
	var pose:=Transform3D(Basis.IDENTITY,at)
	prop.global_transform=pose
	PhysicsServer3D.body_set_state(prop.get_rid(),PhysicsServer3D.BODY_STATE_TRANSFORM,pose)
	prop.reset_physics_interpolation()

func run(report,game) -> void:
	t=report
	room=game
	room.start_play()
	await t.face(Vector3(-1.26,.035,2.21),Vector3(-2.28,.60,1.38))
	await ticks(4)
	t.check(room.action_id=="prop" and str(room.action_body.name)=="青釉杯","actual crosshair reaches the cup, not the table")
	key(KEY_E)
	var mug:RigidBody3D=room.props.loose["青釉杯"]
	t.check(room.props.held==mug,"normal E picks up the cup")
	if room.props.held!=mug:room.props.take(mug)
	await ticks(8)
	# Isolate geometry in blank space; use the exact live cup handle shapes.
	var marker:=Vector3(39.,1.2,0.)
	var wall:StaticBody3D=room.make_block(marker+Vector3(.235,0,0),Vector3(.06,.4,.7))
	await ticks(3)
	var pose:=Transform3D(Basis.IDENTITY,marker)
	var fraction:float=room.props.sweep_fraction(pose,Vector3(.15,0,0))
	t.check(fraction>.62 and fraction<.84,"held cup sweep stops the handle before the wall, not just the cup body")
	t.check(not room.props.world_clearance(Transform3D(Basis.IDENTITY,marker+Vector3(.128,0,0))),"handle contributes to the no-overlap query")
	t.check(room.props.world_clearance(pose),"away from wall there is no false collision")
	wall.queue_free()
	room.props.release()
	park(mug,Vector3(-2.28,.589,1.38))
	await ticks(2)
	mug.freeze=false
	# Hit the real low table center and reject the precarious rounded edge.
	await t.face(Vector3(-1.35,.035,2.73),Vector3(-2.15,.527,1.42))
	await ticks(2)
	room.props.take(mug)
	var top:=Vector3(-2.15,.527,1.42)
	t.check(room.props.stable_support(top,Basis.IDENTITY,Vector2(.025,.025)),"four-point test accepts actual solid table")
	t.check(not room.props.stable_support(top+Vector3(.368,0,0),Basis.IDENTITY,Vector2(.038,.038)),"placement refuses the rounded table edge")
	var empty_spot:=Vector3(-2.27,.527,1.58)
	room.camera.look_at(empty_spot)
	key(KEY_F)
	await ticks(6)
	t.check(room.props.held==null and mug.position.distance_to(empty_spot+Vector3.UP*.062)<.085,"normal F leaves cup stably on the table")
	if room.props.held:room.props.release()
	await t.face(Vector3(4.10,.03,1.24),Vector3(4.44,.82,1.20))
	room.home.sit("sofa")
	t.check(not room.home.seated and room.mode=="play","cannot trigger a sofa camera transition through its back")
	await t.face(Vector3(5.73,.03,.78),Vector3(4.83,.50,1.0))
	room.home.sit("sofa")
	t.check(room.home.seated and room.mode=="home_sofa","normal front approach still allows sitting")
	room.home.stand()
	var book:RigidBody3D=room.props.loose["靛蓝速写本"]
	var door:Dictionary=room.home.leaves.fridge
	var leaf:Transform3D=room.home.leaf_pose("fridge",.66)
	park(book,leaf*Vector3(door.offset.x,.68,door.offset.z))
	await ticks(3)
	t.check(room.home.leaf_obstacle("fridge",.66)=="prop","fridge prospective leaf sees the real loose book")
	room.home.d.fridge=true
	await ticks(57)
	t.check(room.home.frac.fridge<.45 and not room.home.d.fridge,"moving fridge retreats instead of cutting through the book")
	book.queue_free()
	room.props.loose.erase("靛蓝速写本")
	await ticks(8)
	room.home.d.fridge=true
	await ticks(64)
	t.check(room.home.frac.fridge>.98 and room.home.d.fridge,"after clearing the path the fridge opens normally")
	if DisplayServer.get_name()!="headless":
		await t.face(Vector3(7.95,.02,-3.42),Vector3(8.98,1.14,-5.03))
		await t.settle(12)
		await t.shot("furniture-fridge-clear")
