extends Node

# Run with -- --qa. Use the real renderer, input handlers and physics world.
var room
var failed:Array[String]=[]
var target_dir:=""
func check(ok:bool, label:String) -> void:
	print("CHECK ", "PASS " if ok else "FAIL ",label)
	if not ok:failed.append(label)

func settle(n:int) -> void:
	for i in n:await get_tree().process_frame

func shot(name_:String) -> void:
	await RenderingServer.frame_post_draw
	var file:=target_dir.path_join(name_+".jpg")
	var image:=get_viewport().get_texture().get_image()
	check(image!=null and not image.is_empty() and image.save_jpg(file,.93)==OK,"capture "+name_)

func measure_frames(label:String) -> void:
	await settle(20)
	var times:Array[float]=[]
	for i in 48:
		var begin:=Time.get_ticks_usec()
		await get_tree().process_frame
		times.append((Time.get_ticks_usec()-begin)/1000.0)
	times.sort()
	print("QA FRAME ",label," median_ms=",snappedf(times[24],.1)," p95_ms=",snappedf(times[45],.1))

func face(at:Vector3, look:Vector3) -> void:
	room.player.position=at
	room.camera.position=at+Vector3.UP*1.59
	room.camera.look_at(look)
	room.yaw=room.camera.rotation.y
	room.pitch=room.camera.rotation.x
	await get_tree().physics_frame
	room.follow_player(.2)
	room.update_target()

func measure_walk() -> void:
	var step:=InputEventKey.new()
	step.physical_keycode=KEY_W
	step.pressed=true
	Input.parse_input_event(step)
	var times:Array[float]=[]
	var start:=Time.get_ticks_usec()
	var walked_from:Vector3=room.player.position
	while Time.get_ticks_usec()-start<4600000:
		var begin:=Time.get_ticks_usec()
		await get_tree().process_frame
		var ms:float=(Time.get_ticks_usec()-begin)/1000.0
		times.append(ms)
		room.yaw+=minf(ms,100.0)*.00058
	step=step.duplicate()
	step.pressed=false
	Input.parse_input_event(step)
	times.sort()
	check(walked_from.distance_to(room.player.position)>.4,"walking benchmark advances player")
	print("QA FRAME hybrid_walking median_ms=",snappedf(times[times.size()/2],.1)," p95_ms=",snappedf(times[floori(times.size()*.95)],.1)," samples=",times.size())

func run(game) -> void:
	room=game
	target_dir=OS.get_environment("AFTERLIGHT_QA_DIR")
	if target_dir=="":target_dir=OS.get_cache_dir().path_join("afterlight-qa")
	DirAccess.make_dir_recursive_absolute(target_dir)
	await settle(32)
	if OS.get_cmdline_user_args().has("--life-detail-check"):
		await preload("res://home/life_detail_checks.gd").new().run(self,room)
		print("QA RESULT ", "PASS" if failed.is_empty() else failed)
		get_tree().quit(0 if failed.is_empty() else 1)
		return
	var args:=OS.get_cmdline_user_args()
	if args.has("--creek-wade-check"):
		await preload("res://forest/creek_wade_checks.gd").new().run(self,room)
		print("QA RESULT ", "PASS" if failed.is_empty() else failed)
		get_tree().quit(0 if failed.is_empty() else 1)
		return
	if args.has("--pulse-range-check"):
		var suite:=load("res://range/pulse_range_checks.gd") as Script
		if not suite or not suite.can_instantiate():check(false,"could not load the 3D range fixture")
		else:await suite.new().run(self,room)
		print("QA RESULT ", "PASS" if failed.is_empty() else failed)
		get_tree().quit(0 if failed.is_empty() else 1)
		return
	if args.has("--furniture-contact-check"):
		await preload("res://home/furniture_contact_checks.gd").new().run(self,room)
		print("QA RESULT ", "PASS" if failed.is_empty() else failed)
		get_tree().quit(0 if failed.is_empty() else 1)
		return
	if args.has("--garden-check"):
		await preload("res://home/garden_checks.gd").new().run(self,room)
		print("QA RESULT ", "PASS" if failed.is_empty() else failed)
		get_tree().quit(0 if failed.is_empty() else 1)
		return
	if args.has("--courtyard-cipher-check"):
		await preload("res://home/courtyard_cipher_checks.gd").new().run(self,room)
		print("QA RESULT ", "PASS" if failed.is_empty() else failed)
		get_tree().quit(0 if failed.is_empty() else 1)
		return
	if args.has("--arcade-check"):
		await preload("res://home/pulse_arcade_live_checks.gd").new().run(self,room)
		print("QA RESULT ", "PASS" if failed.is_empty() else failed)
		get_tree().quit(0 if failed.is_empty() else 1)
		return
	if args.has("--water-motion-check"):
		await preload("res://home/water_motion_checks.gd").new().run(self,room)
		print("QA RESULT ", "PASS" if failed.is_empty() else failed)
		get_tree().quit(0 if failed.is_empty() else 1)
		return
	for entry: String in ["garden","wildlife"]:
		if not args.has("--"+entry+"-check"):continue
		var script_path: String="res://home/"+("garden_checks" if entry=="garden" else "outside_wildlife_checks")+".gd"
		var suite: Script=load(script_path)
		if not suite:
			check(false,"could not load "+entry+" test")
		else:
			await suite.new().run(self,room)
		print("QA RESULT ", "PASS" if failed.is_empty() else failed)
		get_tree().quit(0 if failed.is_empty() else 1)
		return
	if args.has("--forest-benchmark"):
		var perf_fixture:Script=load("res://forest/forest_benchmark.gd")
		if perf_fixture and perf_fixture.can_instantiate():await perf_fixture.new().run(self,room)
		else:check(false,"forest benchmark module loads")
		print("QA RESULT ", "PASS" if failed.is_empty() else failed)
		get_tree().quit(0 if failed.is_empty() else 1)
		return
	if args.has("--traversal-check"):
		await load("res://camera/traversal_checks.gd").new().run(self,room)
		print("QA RESULT ", "PASS" if failed.is_empty() else failed)
		get_tree().quit(0 if failed.is_empty() else 1)
		return
	if args.has("--forest-visit-check") or args.has("--lounge-finish-check") or args.has("--interior-materials-check"):
		var file: String="res://forest/forest_visit_checks.gd" if args.has("--forest-visit-check") else "res://home/living_window_finish_checks.gd"
		if args.has("--interior-materials-check"):file="res://home/interior_material_checks.gd"
		var fixture: Script=load(file)
		if fixture:await fixture.new().run(self,room)
		else:check(false,"visual fixture not yet available")
		print("QA RESULT ", "PASS" if failed.is_empty() else failed)
		get_tree().quit(0 if failed.is_empty() else 1)
		return
	if args.has("--courtyard-check"):
		await preload("res://home/outside_entry_checks.gd").new().run(self,room)
		print("QA RESULT ", "PASS" if failed.is_empty() else failed)
		get_tree().quit(0 if failed.is_empty() else 1)
		return
	if args.has("--outdoors-check"):
		await preload("res://atmosphere/exterior_checks.gd").new().run(self,room)
		print("QA RESULT ", "PASS" if failed.is_empty() else failed)
		get_tree().quit(0 if failed.is_empty() else 1)
		return
	if args.has("--radio-check"):
		await preload("res://home/radio_repair_checks.gd").new().run(self,room)
		print("QA RESULT ", "PASS" if failed.is_empty() else failed)
		get_tree().quit(0 if failed.is_empty() else 1)
		return
	if args.has("--herb-check"):
		await preload("res://home/herb_care_checks.gd").new().run(self,room)
		print("QA RESULT ", "PASS" if failed.is_empty() else failed)
		get_tree().quit(0 if failed.is_empty() else 1)
		return
	if args.has("--fridge-check") or args.has("--fridge-reload-check") or args.has("--fridge-shelf-check"):
		var fridge=preload("res://home/fridge_storage_checks.gd").new()
		if args.has("--fridge-reload-check"):await fridge.verify_reload(self,room)
		elif args.has("--fridge-shelf-check"):await fridge.verify_shelf_reload(self,room)
		else:await fridge.run(self,room)
		print("QA RESULT ", "PASS" if failed.is_empty() else failed)
		get_tree().quit(0 if failed.is_empty() else 1)
		return
	if OS.get_cmdline_user_args().has("--paper-check"):
		await preload("res://guide/paper_checks.gd").new().run(self,room)
		print("QA RESULT ", "PASS" if failed.is_empty() else failed)
		get_tree().quit(0 if failed.is_empty() else 1)
		return
	if OS.get_cmdline_user_args().has("--grinder-check"):
		await preload("res://home/hand_grinder_checks.gd").new().run(self,room)
		print("QA RESULT ", "PASS" if failed.is_empty() else failed)
		get_tree().quit(0 if failed.is_empty() else 1)
		return
	if OS.get_cmdline_user_args().has("--embodiment-check"):
		await preload("res://hands/embodiment_checks.gd").new().run(self,room)
		print("QA RESULT ", "PASS" if failed.is_empty() else failed)
		get_tree().quit(0 if failed.is_empty() else 1)
		return
	if OS.get_cmdline_user_args().has("--return-check") or OS.get_cmdline_user_args().has("--leave-check"):
		await preload("res://camera/return_checks.gd").new().run(self,room,OS.get_cmdline_user_args().has("--return-check"))
		print("QA RESULT ", "PASS" if failed.is_empty() else failed)
		get_tree().quit(0 if failed.is_empty() else 1)
		return
	if OS.get_cmdline_user_args().has("--resolve-check"):
		await preload("res://home/resolve_checks.gd").new().run(self,room)
		print("QA RESULT ", "PASS" if failed.is_empty() else failed)
		get_tree().quit(0 if failed.is_empty() else 1)
		return
	if OS.get_cmdline_user_args().has("--circuit-check"):
		await preload("res://home/light_checks.gd").new().run(self,room)
		print("QA RESULT ", "PASS" if failed.is_empty() else failed)
		get_tree().quit(0 if failed.is_empty() else 1)
		return
	if OS.get_cmdline_user_args().has("--resident-check"):
		await preload("res://home/resident_checks.gd").new().run(self,room)
		print("QA RESULT ", "PASS" if failed.is_empty() else failed)
		get_tree().quit(0 if failed.is_empty() else 1)
		return
	if OS.get_cmdline_user_args().has("--house-look"):
		await preload("res://home/home_checks.gd").new().compare(self,room)
		print("QA RESULT ", "PASS" if failed.is_empty() else failed)
		get_tree().quit(0 if failed.is_empty() else 1)
		return
	if OS.get_cmdline_user_args().has("--house-check"):
		await preload("res://home/home_checks.gd").new().run(self,room)
		print("QA RESULT ", "PASS" if failed.is_empty() else failed)
		get_tree().quit(0 if failed.is_empty() else 1)
		return
	if OS.get_cmdline_user_args().has("--raw-check"):
		await preload("res://camera/raw_checks.gd").new().run(self,room)
		print("QA RESULT ", "PASS" if failed.is_empty() else failed)
		get_tree().quit(0 if failed.is_empty() else 1)
		return
	if OS.get_cmdline_user_args().has("--visitor-check"):
		await preload("res://atmosphere/bird_checks.gd").new().run(self,room)
		print("QA RESULT ", "PASS" if failed.is_empty() else failed)
		get_tree().quit(0 if failed.is_empty() else 1)
		return
	if OS.get_cmdline_user_args().has("--interior-check"):
		await preload("res://camera/interior_photographs.gd").new().run(self,room)
		print("QA RESULT ", "PASS" if failed.is_empty() else failed)
		get_tree().quit(0 if failed.is_empty() else 1)
		return
	if OS.get_cmdline_user_args().has("--silver-check"):
		await preload("res://silver/silver_checks.gd").new().run(self,room)
		print("QA RESULT ", "PASS" if failed.is_empty() else failed)
		get_tree().quit(0 if failed.is_empty() else 1)
		return
	if OS.get_cmdline_user_args().has("--material-check"):
		await preload("res://bedding/material_checks.gd").new().run(self,room)
		print("QA RESULT ", "PASS" if failed.is_empty() else failed)
		get_tree().quit(0 if failed.is_empty() else 1)
		return
	if OS.get_cmdline_user_args().has("--yard-check"):
		await preload("res://boatyard/yard_checks.gd").new().run(self,room)
		print("QA RESULT ", "PASS" if failed.is_empty() else failed)
		get_tree().quit(0 if failed.is_empty() else 1)
		return
	if OS.get_cmdline_user_args().has("--clock-check"):
		await preload("res://clock/clock_checks.gd").new().run(self,room)
		print("QA RESULT ", "PASS" if failed.is_empty() else failed)
		get_tree().quit(0 if failed.is_empty() else 1)
		return
	if OS.get_cmdline_user_args().has("--light-check"):
		await preload("res://lighting/light_checks.gd").new().run(self,room)
		print("QA RESULT ", "PASS" if failed.is_empty() else failed)
		get_tree().quit(0 if failed.is_empty() else 1)
		return
	if OS.get_cmdline_user_args().has("--mirror-check"):
		await preload("res://mirror/mirror_checks.gd").new().run(self,room)
		print("QA RESULT ", "PASS" if failed.is_empty() else failed)
		get_tree().quit(0 if failed.is_empty() else 1)
		return
	if OS.get_cmdline_user_args().has("--post-check"):
		await preload("res://post/post_checks.gd").new().run(self,room)
		print("QA RESULT ", "PASS" if failed.is_empty() else failed)
		get_tree().quit(0 if failed.is_empty() else 1)
		return
	if OS.get_cmdline_user_args().has("--studio-check"):
		await preload("res://optics/studio_checks.gd").new().run(self,room)
		print("QA RESULT ", "PASS" if failed.is_empty() else failed)
		get_tree().quit(0 if failed.is_empty() else 1)
		return
	if OS.get_cmdline_user_args().has("--deck-check"):
		await preload("res://turntable/deck_checks.gd").new().run(self,room)
		print("QA RESULT ", "PASS" if failed.is_empty() else failed)
		get_tree().quit(0 if failed.is_empty() else 1)
		return
	if OS.get_cmdline_user_args().has("--window-check"):
		await preload("res://atmosphere/window_checks.gd").new().run(self,room)
		print("QA RESULT ", "PASS" if failed.is_empty() else failed)
		get_tree().quit(0 if failed.is_empty() else 1)
		return
	if OS.get_cmdline_user_args().has("--harbour-check"):
		await preload("res://harbour/harbour_checks.gd").new().run(self,room)
		print("QA RESULT ", "PASS" if failed.is_empty() else failed)
		get_tree().quit(0 if failed.is_empty() else 1)
		return
	if OS.get_cmdline_user_args().has("--tea-check"):
		await preload("res://tea/tea_checks.gd").new().run(self,room)
		print("QA RESULT ", "PASS" if failed.is_empty() else failed)
		get_tree().quit(0 if failed.is_empty() else 1)
		return
	if args.has("--record-transmission-check"):
		await preload("res://audio/record_transmission_checks.gd").new().run(self,room)
		print("QA RESULT ", "PASS" if failed.is_empty() else failed)
		get_tree().quit(0 if failed.is_empty() else 1)
		return
	if OS.get_cmdline_user_args().has("--optics-check"):
		await preload("res://optics_checks.gd").new().run(self,room)
		print("QA RESULT ", "PASS" if failed.is_empty() else failed)
		get_tree().quit(0 if failed.is_empty() else 1)
		return
	if OS.get_cmdline_user_args().has("--sound-check"):
		await preload("res://soundroom/field_checks.gd").new().run(self,room)
		print("QA RESULT ", "PASS" if failed.is_empty() else failed)
		get_tree().quit(0 if failed.is_empty() else 1)
		return
	if OS.get_cmdline_user_args().has("--living-check"):
		await preload("res://living_checks.gd").new().run(self,room)
		print("QA RESULT ", "PASS" if failed.is_empty() else failed)
		get_tree().quit(0 if failed.is_empty() else 1)
		return
	if OS.get_cmdline_user_args().has("--ferry-check"):
		await preload("res://archive/diagnostics.gd").new().run(self,room)
		print("QA RESULT ", "PASS" if failed.is_empty() else failed)
		get_tree().quit(0 if failed.is_empty() else 1)
		return
	await shot("01-arrival")
	room.s.quality=1
	room.configure_quality()
	await measure_frames("hybrid")
	check(room.mixers.size()==3,"three furniture animations imported")
	check(room.screen!=null and room.screen.material_override.albedo_texture!=null,"live monitor material")
	print("QA ADAPTER ",RenderingServer.get_video_adapter_name()," | RT enabled: ",room.env.get("rtgi_enabled"))
	print("QA SIZE ",get_window().size," | initial 3D scale ",get_viewport().scaling_3d_scale)
	room.start_play()
	await settle(8)
	await shot("02-first-person")
	await measure_walk()
	await face(Vector3(-.60,.02,.34),Vector3(-1.02,.66,-1.1))
	check(room.action_id=="bed","player ray reaches duvet")
	var before:bool=room.s.made
	room.interact()
	await get_tree().create_timer(1.15).timeout
	check(room.s.made!=before and is_equal_approx(room.poses.bed,float(room.s.made)),"duvet interaction animates")
	await face(Vector3(2.57,.02,-1.09),Vector3(1.78,.60,-1.69))
	check(room.action_id=="chair","player ray reaches chair")
	var seat:Vector3=room.chair_body.position
	room.interact()
	await get_tree().create_timer(.95).timeout
	check(seat.distance_to(room.chair_body.position)>.22,"moving chair moves its collision volume")
	await face(Vector3(2.08,.02,.42),Vector3(2.92,.9,.42))
	check(room.action_id=="record","player ray reaches turntable")
	room.interact()
	check(room.music.playing and room.s.vinyl,"spatial record audio plays")
	room.interact()
	check(not room.music.playing and not room.s.vinyl,"spatial record audio pauses")
	room.open_panel("rest")
	room.sleep_to(2)
	await get_tree().create_timer(2.1).timeout
	check(room.s.hour==2 and room.mode=="play","rest returns to player at sunset")
	await face(Vector3(1.23,.02,-1.12),Vector3(1.76,1.20,-2.47))
	check(room.action_id=="computer","player ray reaches monitor")
	room.enter_computer()
	room.terminal.key(KEY_ENTER)
	await settle(12)
	await shot("03-computer")
	room.leave_computer()
	await face(Vector3(-2.30,.02,-1.59),room.lamp.position)
	check(room.action_id=="lamp","player ray reaches lamp")
	var was:bool=room.s.lamp
	room.interact()
	check(was!=room.s.lamp,"lampshade and photometric light toggle")
	await face(Vector3(-2.1,.02,-.32),Vector3(-3.06,1.60,-.3))
	check(room.action_id=="blinds","player ray reaches window")
	room.interact()
	await get_tree().create_timer(1.0).timeout
	check(is_equal_approx(room.poses.blinds,float(room.s.blinds)),"blind lift animation completes")
	await face(Vector3(-1.70,.02,1.65),room.props.loose["青釉杯"].position)
	check(room.action_id=="prop","player ray reaches movable cup")
	room.interact()
	check(room.props.held!=null,"rigid body held")
	room.props.release()
	await settle(20)
	check(room.props.loose["青釉杯"].position.y>.01,"released cup collides with room")
	# Walk into the east wall with the actual capsule motion solver.
	room.player.position=Vector3(2.62,.035,1.86)
	room.yaw=-PI/2
	var press:=InputEventKey.new()
	press.physical_keycode=KEY_W
	press.pressed=true
	Input.parse_input_event(press)
	await get_tree().create_timer(.70).timeout
	press=press.duplicate()
	press.pressed=false
	Input.parse_input_event(press)
	check(room.player.position.x>2.80 and room.player.position.x<3.02,"capsule stops at wall")
	room.s.hour=1
	room.s.blinds=false
	room.goals.blinds=0.0
	room.poses.blinds=0.0
	room.sample_animation("blinds",0.0)
	room.apply_hour()
	room.player.position=room.START
	room.reset_overview()
	room.set_mode("photo")
	room.camera.fov=61
	room.s.quality=2
	room.configure_quality()
	await settle(55)
	await shot("04-path-traced")
	await measure_frames("full_path")
	var previous:int=room.photo_count
	room.take_photo()
	while room.saving_photo:
		await get_tree().process_frame
	check(room.photo_count==previous+1,"shutter writes JPEG and album count")
	room.open_panel("journal")
	check(room.hud.album.size()>0,"album reads photo thumbnails")
	await shot("05-journal")
	room.s.quality=0
	room.configure_quality()
	var poses:Array=[Vector3(-.86,.02,.50),Vector3(-1.34,.02,-.05),Vector3(1.28,.02,-1.04),Vector3(-2.33,.02,-1.25)]
	for h in 4:
		room.s.hour=h
		room.s.made=true
		room.s.blinds=true
		room.s.lamp=true
		room.apply_hour()
		room.set_lamp()
		room.set_mode("photo")
		await face(poses[h],room.vec(room.meta.lampPosition) if h==3 else room.SUBJECTS[h])
		check(room.framed_subject(),"commission framing "+str(h))
		room.take_photo()
		while room.saving_photo:await get_tree().process_frame
	check(room.s.stamps.size()==4 and room.exhibited.size()==4,"four commissions display four gallery prints")
	room.save_game()
	var reloaded=room.Memory.new()
	reloaded.restore()
	check(reloaded.data.stamps.size()==4 and reloaded.data.prints.size()==4 and reloaded.data.props.has_all(room.props.loose.keys()),"room, photo collection and rigid-body poses persist")
	room.s.hour=1
	room.s.blinds=false
	room.apply_hour()
	room.set_mode("menu")
	room.reset_overview()
	await get_tree().create_timer(.35).timeout
	await shot("06-raster")
	await measure_frames("raster")
	if not OS.get_cmdline_user_args().has("--room-check"):
		await preload("res://soundroom/field_checks.gd").new().run(self,room)
		await preload("res://archive/diagnostics.gd").new().run(self,room)
		await preload("res://living_checks.gd").new().run(self,room)
		await preload("res://tea/tea_checks.gd").new().run(self,room)
	print("QA RESULT ", "PASS" if failed.is_empty() else failed)
	get_tree().quit(0 if failed.is_empty() else 1)

