extends RefCounted

func key(room, code:int) -> void:
	var event:=InputEventKey.new()
	event.physical_keycode=code
	event.pressed=true
	room._unhandled_input(event)

func joint_flex(actor,upper:String,joint:String,tip:String) -> float:
	var a:Vector3=actor.skeleton.get_bone_global_pose(actor.ids[upper]).origin
	var b:Vector3=actor.skeleton.get_bone_global_pose(actor.ids[joint]).origin
	var c:Vector3=actor.skeleton.get_bone_global_pose(actor.ids[tip]).origin
	return 180.-rad_to_deg(acos(clampf((a-b).normalized().dot((c-b).normalized()),-1.,1.)))

func prove_limbs(t,room,label:String) -> void:
	var actor=room.mirror.resident
	await t.face(Vector3(7.18,.024,-.32),Vector3(6.96,1.52,1.64))
	for i in 32:
		if actor.load_body():break
		await t.settle(1)
	if not actor.skeleton:
		t.check(false,"the original skin is available for the motion comparison")
		return
	var old_processing:bool=room.is_physics_processing()
	var old_mirror:bool=room.mirror.is_processing()
	var old_actor_visible:bool=actor.visible
	var old_lower_visible:bool=actor.lower_visible
	var old_phase:float=room.foot_phase
	var old_velocity:Vector3=room.view_motion.actual_velocity
	var part_visibility:Array[bool]=[]
	for part in actor.lower_meshes:part_visibility.append(part.visible)
	room.set_physics_process(false)
	room.mirror.set_process(false)
	actor.render_lower(false)
	actor.show()
	for part in actor.lower_meshes:part.show()
	var forward:Vector3=-room.camera.global_basis.z
	forward.y=0.
	forward=forward.normalized()
	var actor_at:Vector3=room.view_motion.feet() if room.view_motion.initialized else room.player.global_position
	var witness:=Camera3D.new()
	room.add_child(witness)
	witness.cull_mask=room.camera.cull_mask|actor.LAYER
	witness.fov=44.
	witness.global_position=actor_at+forward*2.95+Vector3.UP*.99+forward.cross(Vector3.UP)*1.22
	witness.look_at(actor_at+Vector3.UP*.86)
	witness.make_current()
	for i in 4:
		var cycle:float=[.11,.36,.61,.86][i]
		room.view_motion.actual_velocity=forward*1.65
		room.foot_phase=cycle*TAU
		for step in 4:actor.pose(.05)
		var right_elbow:=joint_flex(actor,"upperarm01_R","lowerarm01_R","wrist_R")
		var left_elbow:=joint_flex(actor,"upperarm01_L","lowerarm01_L","wrist_L")
		var right_knee:=joint_flex(actor,"upperleg01_R","lowerleg01_R","foot_R")
		var left_knee:=joint_flex(actor,"upperleg01_L","lowerleg01_L","foot_L")
		var right_hand:Vector3=actor.skeleton.get_bone_global_pose(actor.ids.wrist_R).origin
		var left_hand:Vector3=actor.skeleton.get_bone_global_pose(actor.ids.wrist_L).origin
		var right_foot:Vector3=actor.skeleton.get_bone_global_pose(actor.ids.foot_R).origin
		var left_foot:Vector3=actor.skeleton.get_bone_global_pose(actor.ids.foot_L).origin
		print("QA LIMBS ",label," phase=",cycle," elbow=",right_elbow,"/",left_elbow," knee=",right_knee,"/",left_knee," arm_delta_z=",right_hand.z-left_hand.z," foot_delta_z=",right_foot.z-left_foot.z)
		await t.shot("embodiment-limbs-%s-%02d"%[label,i])
	room.camera.make_current()
	witness.queue_free()
	for i in actor.lower_meshes.size():actor.lower_meshes[i].visible=part_visibility[i]
	actor.visible=old_actor_visible
	actor.render_lower(old_lower_visible)
	room.view_motion.actual_velocity=old_velocity
	room.foot_phase=old_phase
	room.set_physics_process(old_processing)
	room.mirror.set_process(old_mirror)

func run(t, room) -> void:
	room.start_play()
	room.quiet_walk=true
	var proof:=OS.get_environment("AFTERLIGHT_LIMB_PROOF")
	if proof in ["before","after"]:
		await prove_limbs(t,room,proof)
		if proof=="before":return
	await t.face(Vector3(8.01,.015,-.78),Vector3(7.99,.29,-1.04))
	await t.settle(20)
	var actor=room.mirror.resident
	if actor.rocketbox_shell:
		var proxy:MeshInstance3D=actor.lower_meshes[0] if actor.lower_meshes.size()==1 else null
		t.check(actor.lower_visible and actor.lower_instances.size()==1 and proxy!=null and proxy.skin!=null and proxy.mesh.get_surface_count()==2,"eye-view combines skinned trousers and shoes with a capped torso proxy")
	else:
		t.check(actor.lower_visible and actor.lower_instances.size()==2,"the eye sees the same skinned boots and trousers as the reflected resident")
	t.check(actor.global_basis.z.dot(Vector3.BACK.rotated(Vector3.UP,actor.body_yaw))>.98,"body yaw remains world-aligned before the mirror is opened")
	if actor.rocketbox_shell:
		var proxy:MeshInstance3D=actor.lower_meshes[0]
		var all:PackedVector3Array=proxy.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for side:String in ["R","L"]:
			var bottom:Array[Vector3]=[]
			var sign_:float=-1. if side=="R" else 1.
			for vertex in all:
				if vertex.x*sign_>0. and vertex.y<.047 and not bottom.has(vertex):bottom.append(vertex)
			bottom.sort_custom(func(a:Vector3,b:Vector3):return a.z<b.z)
			var n:=mini(20,bottom.size()/4)
			var span:=Vector3.ZERO
			for i in n:span+=bottom[bottom.size()-1-i]-bottom[i]
			var live:Vector3=(actor.sole_axis(side) as Vector3).normalized()
			t.check(n>=5 and absf(live.x-span.normalized().x)<.035 and absf(actor.sole_yaw_degrees(side))<6.,"Rocketbox "+side+" uses its own measured shoe axis and stands almost straight")
	await t.shot("embodiment-looking-down")
	var vectors=room.view_motion
	t.check(vectors.initialized and vectors.current_eye.distance_to(room.camera.global_position)<.05,"rendered eye follows the collision body")
	var direction:=InputEventKey.new()
	direction.physical_keycode=KEY_W
	direction.pressed=true
	Input.parse_input_event(direction)
	await room.get_tree().create_timer(.41).timeout
	t.check(vectors.current_eye.distance_to(vectors.previous_eye)>.002,"moving eye retains distinct physics tick endpoints")
	var widest:=0.
	var narrowest:=1.
	var toe_limit:=0.
	var gait_frames:=0
	for i in 8:
		await room.get_tree().physics_frame
		if actor.pace<.30:continue
		gait_frames+=1
		widest=maxf(widest,actor.ankle_span())
		narrowest=minf(narrowest,actor.ankle_span())
		toe_limit=maxf(toe_limit,maxf(absf(actor.sole_yaw_degrees("R")),absf(actor.sole_yaw_degrees("L"))))
	print("QA GAIT frames=",gait_frames," min_span=",narrowest," max_span=",widest," max_toe_deg=",toe_limit)
	t.check(gait_frames>=5 and narrowest>.15 and widest<.28 and toe_limit<8.0,"actual keyboard walking keeps ankles under the hips and both visible boot soles mostly straight")
	direction=direction.duplicate()
	direction.pressed=false
	Input.parse_input_event(direction)
	await t.settle(14)
	await t.face(Vector3(8.22,.015,-.61),Vector3(4.65,1.55,1.02))
	await t.settle(6)
	t.check(not actor.lower_visible,"hidden lower body stops submitting first-person instances")
	var book:RigidBody3D=room.props.loose["靛蓝速写本"]
	await t.face(Vector3(-1.51,.016,1.74),book.global_position)
	room.hands.touch_node(book,Vector3(.034,.024,.02),"dial",.48)
	key(room,KEY_E)
	await room.get_tree().create_timer(.19).timeout
	t.check(room.props.held==book and room.hands.engaged and room.hands.contact_error<.04,"an ordinary book responds to E and its hand locks in under 190 ms")
	await room.get_tree().create_timer(.37).timeout
	await t.face(room.player.position,Vector3(-2.05,.5275,1.64))
	await t.settle(10)
	key(room,KEY_F)
	await room.get_tree().create_timer(.23).timeout
	print("QA BOOK PLACEMENT y=",book.global_position.y," position=",book.global_position," upright=",book.global_basis.y.dot(Vector3.UP)," holding=",room.props.held!=null," engaged=",room.hands.engaged)
	# .5275 round table collision height + .033 / 2 book body.
	t.check(absf(book.global_position.y-.544)<.011 and book.global_basis.y.dot(Vector3.UP)>.95 and Vector2(book.global_position.x+2.05,book.global_position.z-1.64).length()<.09,"F sets the book flat on the intended tabletop")
	t.check(room.props.held==null and not room.hands.engaged,"the expired touch does not replay after the book is released")
	var cup:RigidBody3D=room.props.loose["青釉杯"]
	await t.face(Vector3(-1.51,.016,1.38),cup.global_position)
	key(room,KEY_E)
	await room.get_tree().create_timer(.19).timeout
	t.check(room.props.held==cup and room.hands.engaged,"the ceramic mug also engages promptly from actual E input")
	await room.get_tree().create_timer(.75).timeout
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
