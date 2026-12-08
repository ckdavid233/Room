extends RefCounted

func key(game:Node,code:int,value:=true) -> void:
	var e:=InputEventKey.new()
	e.pressed=value
	e.physical_keycode=code
	game._unhandled_input(e)

func click(game:Node) -> void:
	var e:=InputEventMouseButton.new()
	e.pressed=true
	e.button_index=MOUSE_BUTTON_LEFT
	game._unhandled_input(e)

func run(t,room) -> void:
	room.start_play()
	room.enter_computer()
	var old_camera:Transform3D=room.camera.transform
	var old_pos:Vector3=room.player.global_position
	key(room,KEY_B)
	await t.settle(9)
	var range_game=room.pulse_range
	t.check(is_instance_valid(range_game),"B launches the calibration hall from the terminal desktop")
	if not is_instance_valid(range_game):return
	var encoded_before:Dictionary=room.s.duplicate(true)
	var save_path:String=room.state.save_path
	var save_before:=FileAccess.get_sha256(save_path) if FileAccess.file_exists(save_path) else ""
	t.check(room.mode=="pulse_range" and range_game.active and range_game.portal.world_3d!=room.get_viewport().world_3d,"the computer launches a private aurora hall without loading a house scene")
	t.check(range_game.readouts.size()==7 and range_game.instrument and range_game.eye.current,"the venue contains an optical instrument and seven rigid, non-human calibration panels")
	var start:Vector3=range_game.player
	key(room,KEY_W)
	await room.get_tree().create_timer(.31).timeout
	key(room,KEY_W,false)
	t.check(range_game.player.z<start.z-.4 and room.player.global_position.distance_squared_to(old_pos)<.0001,"W navigates the calibration hall without walking the apartment")
	var motion:=InputEventMouseMotion.new()
	motion.screen_relative=Vector2(17.,-29.)
	room._unhandled_input(motion)
	t.check(absf(range_game.yaw)>.02 and range_game.pitch>.03,"captured mouse motion controls optical aim")
	var at:Vector3=range_game.readouts[2].node.global_position
	range_game.eye.look_at(at)
	range_game.yaw=range_game.eye.rotation.y
	range_game.pitch=range_game.eye.rotation.x
	await t.settle(4)
	click(room)
	await room.get_tree().create_timer(.12).timeout
	t.check(range_game.score==100 and range_game.hits==1 and range_game.attempts==1 and range_game.charge==5,"a real left click ray-hits an inert panel and scores once")
	print("QA AURORA panel angle=",range_game.readouts[2].node.rotation.x," camera peak=",range_game.kick_peak)
	t.check(range_game.readouts[2].node.rotation.x<-.03 and range_game.kick_peak>.027,"the optical panel recoils and the camera has visible spring return")
	if DisplayServer.get_name()!="headless":await t.shot("aurora-range-active")
	await room.get_tree().create_timer(.63).timeout
	t.check(absf(range_game.view_kick)<.008,"the pulse returns to the original aim without drift")
	key(room,KEY_R)
	await room.get_tree().create_timer(1.04).timeout
	t.check(range_game.charge==6 and range_game.wait_refill==0.,"R restores the fictional light capacitor")
	range_game.remaining=.02
	await room.get_tree().create_timer(.12).timeout
	t.check(range_game.ended and range_game.best==100,"the timed round ends and displays the session high score")
	if DisplayServer.get_name()!="headless":await t.shot("aurora-range-summary")
	key(room,KEY_ENTER)
	t.check(not range_game.ended and range_game.remaining>44.0 and range_game.score==0 and range_game.best==100,"Enter restarts the hall rather than reloading the apartment")
	key(room,KEY_ESCAPE)
	await t.settle(4)
	t.check(room.mode=="computer" and not range_game.active and room.camera.transform.is_equal_approx(old_camera),"Esc restores the same computer viewpoint")
	var changed:Array[String]=[]
	for field in ["pose","prints","props","stamps","terminal_solved","cloth","archive","ritual"]:
		if encoded_before[field]!=room.s.get(field):changed.append(str(field))
	var save_after:=FileAccess.get_sha256(save_path) if FileAccess.file_exists(save_path) else ""
	t.check(changed.is_empty() and save_before==save_after,"the calibration round does not write the apartment save or progress fields")
