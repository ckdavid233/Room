extends SceneTree
## Use -- --qa --study with AFTERLIGHT_QA_DIR set to isolate the save.
var failures:=0
var room

func _initialize() -> void:
	call_deferred("run")

func check(ok:bool,what:String) -> void:
	print("WASHROOM ", "PASS " if ok else "FAIL ",what)
	if not ok:failures+=1

func face(at:Vector3,target:Vector3) -> void:
	room.player.position=at
	room.player.velocity=Vector3.ZERO
	room.camera.position=at+Vector3.UP*1.59
	room.camera.look_at(target)
	room.yaw=room.camera.rotation.y
	room.pitch=room.camera.rotation.x
	await physics_frame
	room.follow_player(.2)
	room.update_target()

func key(code:Key) -> void:
	var e:=InputEventKey.new()
	e.physical_keycode=code
	e.pressed=true
	room._unhandled_input(e)

func run() -> void:
	if not OS.get_cmdline_user_args().has("--qa") or not OS.get_cmdline_user_args().has("--study") or OS.get_environment("AFTERLIGHT_QA_DIR").is_empty():
		push_error("Use -- --qa --study with an isolated AFTERLIGHT_QA_DIR.")
		quit(2)
		return
	room=load("res://room.tscn").instantiate()
	root.add_child(room)
	var until:=Time.get_ticks_msec()+20000
	while not room.ready_for_play and Time.get_ticks_msec()<until:await process_frame
	if not room.ready_for_play:quit(3);return
	room.start_play()
	var bath=room.home.washroom_life
	await face(Vector3(2.42,.006,-4.37),bath.BOWL)
	check(room.action_id=="home_toilet","toilet is targetable via normal first-person ray")
	key(KEY_E)
	await create_timer(.52).timeout
	check(room.mode=="home_sofa" and room.home.seat_kind=="toilet" and room.camera.position.y<1.3,"E seats at sensible eye height")
	key(KEY_R)
	check(not room.s.home.tv,"R does not toggle living-room TV from the bathroom")
	key(KEY_ESCAPE)
	check(room.mode=="play" and not room.home.seated and room.camera.position.y>1.3,"Escape stands and restores look")
	await face(Vector3(2.42,.006,-4.48),bath.BUTTON)
	check(room.action_id=="home_flush","flush button has its own hit zone")
	key(KEY_E);key(KEY_E)
	check(bath.flushes==1 and bath.cooldown>0.,"cistern begins once; repeat press is guarded")
	await face(Vector3(1.77,.006,-3.87),bath.TAP)
	check(room.action_id=="home_washbasin","basin tap is targetable without affecting kitchen")
	key(KEY_E)
	check(bath.washing and bath.flow.running,"wash animates local stream")
	var dst:=OS.get_environment("AFTERLIGHT_QA_DIR").path_join("bathroom-wash.jpg")
	if DisplayServer.get_name()!="headless":
		await create_timer(.28).timeout
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_jpg(dst,.93)==OK,"capture wash in original scene")
	await create_timer(bath.WASH_SECONDS+.20).timeout
	check(bath.washes==1 and not bath.washing and not bath.flow.running,"completed wash stops water")
	await face(Vector3(1.77,.006,-3.87),bath.TAP)
	key(KEY_E)
	await face(Vector3(2.7,.006,-4.35),bath.TAP)
	await process_frame
	await process_frame
	check(bath.washes==1 and not bath.flow.running,"walking away cancels without awarding wash")
	check(not room.s.home.tap,"kitchen tap state stays unchanged")
	print("WASHROOM RESULT ","PASS" if failures==0 else str(failures)+" failures")
	quit(0 if failures==0 else 1)
