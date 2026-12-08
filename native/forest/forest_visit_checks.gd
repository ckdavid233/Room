extends RefCounted
const START:=Vector3(16.78,.02,-.76)
const ENTRY_APPROACH:=Vector3(61.31,.60,-.67)
const CABIN_INSIDE:=Vector3(61.31,.65,-3.44)
const Station=preload("res://forest/field_station.gd")

func key(room,code:int,down:=true) -> void:
	var e:=InputEventKey.new()
	e.physical_keycode=code
	e.pressed=down
	Input.parse_input_event(e)

func tap(t,room,code:int) -> void:
	key(room,code,true)
	await t.settle(3)
	key(room,code,false)
	await t.settle(3)

func wait_swap(t,visit,ms:=27000) -> void:
	var stop:=Time.get_ticks_msec()+ms
	while visit.loading and Time.get_ticks_msec()<stop:
		await t.get_tree().process_frame

func face_here(t,room,at:Vector3) -> void:
	room.player.velocity=Vector3.ZERO
	await t.face(room.player.position,at)
	await t.settle(5)
	room.update_target()

func shot(t,name_:String) -> void:
	if DisplayServer.get_name()!="headless":await t.shot(name_)

func run(t,room) -> void:
	room.start_play()
	var visit=room.forest_visit
	var yard=room.home.courtyard
	var home_far:float=room.camera.far
	var env:Environment=room.camera.environment
	var sun:bool=room.sun.visible
	var walker=preload("res://home/herb_care_checks.gd").new()
	var controls=preload("res://home/home_checks.gd").new()
	controls.t=t;controls.room=room;controls.home=room.home
	await t.face(yard.INSIDE_SAFE,Vector3(9.57,1.17,-1.42))
	await tap(t,room,KEY_E)
	await room.get_tree().create_timer(.76).timeout
	t.check(yard.opened,"ordinary E opens the real door to the front-yard route")
	var yard_route:bool=await walker.along(t,room,controls,[yard.YARD_IN,Vector3(13.2,0.,-1.42),Vector3(16.7,0.,-1.42),START])
	t.check(yard_route,"real WASD brings the player from inside to the courtyard stone")
	if not yard_route:await t.face(START,visit.ENTRY)
	await face_here(t,room,visit.ENTRY-Vector3.UP*.57)
	t.check(room.action_id=="home_forest_trail" and "林溪" in room.prompt,"ordinary gaze at the stone body finds visible trail prompt, not just a floating lamp tip")
	await face_here(t,room,visit.ENTRY)
	t.check(room.action_id=="home_forest_trail","the upper lens also resolves the same normal E interaction")
	t.check(is_instance_valid(visit.entrance) and visit.entrance.name=="CourtyardTrailLight","approach identifies physical trail light and its new sign")
	var motion_:int=room.s.head_motion
	room.s.head_motion=0
	t.check(visit.particle_budget()==0,"reduced motion turns off decorative particles")
	room.s.head_motion=motion_
	await shot(t,"forest-trail-light")
	var previous_pose:Vector3=room.player.position
	await tap(t,room,KEY_E)
	if DisplayServer.get_name()!="headless":
		var reveal_limit:=Time.get_ticks_msec()+900
		while room.hud.transition_alpha<.48 and Time.get_ticks_msec()<reveal_limit and visit.loading:
			await t.get_tree().process_frame
		t.check(room.in_transition and room.hud.transition_alpha>=.45,"transition covers the view before the playable scene swaps")
		await shot(t,"forest-transition-curtain")
	await wait_swap(t,visit)
	t.check(visit.active and is_instance_valid(visit.scene),"ordinary E enters the creek")
	if not visit.active:return
	await t.settle(18)
	t.check(visit.scene.contains(room.player.position) and room.player.position.x>48. and room.camera.far<home_far,"valid forest spawn and local camera")
	t.check(not room.sun.visible,"only the forest light illuminates the forest")
	t.check(room.hud.transition_alpha<.015 and not room.in_transition and is_instance_valid(visit.scene.exit_gateway),"fade clears and physical return light is present")
	var spawn:Vector3=room.player.position
	var at:Vector3=room.player.position
	key(room,KEY_W)
	for i in 52:await room.get_tree().physics_frame
	key(room,KEY_W,false)
	t.check(room.player.position.distance_to(at)>.42 and visit.scene.contains(room.player.position),"WASD stays on real terrain")
	room.save_game()
	var saved:=preload("res://world_state.gd").new()
	saved.restore()
	t.check(saved.data.pose[0] is Vector3 and saved.data.pose[0].distance_to(previous_pose)<.13,"no forest coordinate is written to the residential save")
	if DisplayServer.get_name()!="headless":
		await shot(t,"forest-creek-walk")
		var creek:=Vector3(55.80,.42,7.9)
		creek.y=visit.scene.terrain_y(creek.x-55.,creek.z)+.03
		await t.face(creek,Vector3(54.2,1.65,-4.9))
		await shot(t,"forest-creek-composition")
	if ResourceLoader.exists("res://forest/cabin_art_checks.gd"):
		var art:Variant=ResourceLoader.load("res://forest/cabin_art_checks.gd")
		if art is Script:await art.new().capture(t,room,visit)
	await t.face(spawn,spawn+Vector3.FORWARD)
	if OS.get_cmdline_user_args().has("--cabin-art-before") or OS.get_environment("AFTERLIGHT_CABIN_BEFORE")=="1":
		await t.face(visit.scene.EXIT+Vector3(0,-.58,-1.29),visit.scene.EXIT)
	else:
		var ridge:=[Vector3(57.2,0.,7.72),Vector3(59.38,0.,5.61),Vector3(61.25,0.,3.26),Vector3(61.31,0.,.52),ENTRY_APPROACH]
		var reached:bool=await walker.along(t,room,controls,ridge)
		print("QA FIELD approach=",room.player.position," terrain before=",visit.scene.terrain_y(ENTRY_APPROACH.x-55.,.22))
		t.check(reached,"center trail and porch are physically walkable from creek spawn")
		if not reached:
			await t.face(ENTRY_APPROACH,Station.HANDLE)
		await face_here(t,room,Station.HANDLE)
		t.check(room.action_id=="forest_cabin_door" and "推开" in room.prompt,"physical cabin leaf resolves the authored E prompt")
		var forced:bool=await walker.walk_to(t,room,controls,Vector3(61.31,0.,-2.32))
		print("QA FIELD closed=",room.player.position," forced=",forced)
		t.check(not forced and room.player.position.z> -1.68 and room.player.position.z< -1.15,"closed cabin leaf blocks ordinary forward movement at the actual jamb")
		await face_here(t,room,Station.HANDLE)
		await tap(t,room,KEY_E)
		await room.get_tree().create_timer(.51).timeout
		t.check(visit.station.door_open and visit.station.gateway.rotation.y>1.46,"ordinary E swings the same collision-bearing wood leaf")
		var crossed:bool=await walker.walk_to(t,room,controls,CABIN_INSIDE)
		print("QA FIELD inside=",room.player.position," crossed=",crossed)
		t.check(crossed and room.player.position.z< -3.11 and absf(room.player.position.y-Station.FLOOR)<.11,"walk through actual doorway onto the cabin floor")
		if not crossed:return
		await face_here(t,room,Station.BOOK)
		t.check(room.action_id=="forest_cabin_book","the actual table notebook can be aimed")
		await tap(t,room,KEY_E)
		t.check(visit.station.notebook and visit.station.chart.visible and visit.station.ledger_seen and room.in_transition,"field log opens a legible reading panel and acknowledges this visit")
		await shot(t,"forest-cabin-log")
		var seated_at:Vector3=room.player.position
		key(room,KEY_W)
		for i in 18:await room.get_tree().physics_frame
		key(room,KEY_W,false)
		t.check(room.player.position.distance_to(seated_at)<.054,"reading doesn't send the player walking through furniture")
		await tap(t,room,KEY_ESCAPE)
		t.check(not visit.station.notebook and visit.active and not room.in_transition,"Esc closes the notebook, not the forest visit")
		await face_here(t,room,Station.LAMP)
		t.check(room.action_id=="forest_cabin_lamp","working cabin lantern can be aimed normally")
		await tap(t,room,KEY_E)
		t.check(not visit.station.lamp_on and not visit.station.lantern.visible,"E extinguishes the actual local light")
		await tap(t,room,KEY_E)
		t.check(visit.station.lamp_on and visit.station.lantern.visible,"E relights the lantern")
		await face_here(t,room,Vector3(61.53,1.46,-4.52))
		await shot(t,"forest-cabin-interior")
		var exit_route:=[Vector3(61.31,0.,-.35),Vector3(61.31,0.,.52),Vector3(61.25,0.,3.26),Vector3(59.38,0.,5.61),Vector3(57.3,0.,7.72),Vector3(57.42,0.,9.0)]
		var returned:bool=await walker.along(t,room,controls,exit_route)
		t.check(returned,"ordinary walking exits the cabin and follows the same trail back")
		if not returned:await t.face(visit.scene.EXIT+Vector3(0,-.58,-1.29),visit.scene.EXIT)
	await face_here(t,room,visit.scene.EXIT)
	t.check(room.action_id=="forest_exit","gaze on matching stone discovers physical return")
	await shot(t,"forest-return-light")
	await tap(t,room,KEY_E)
	await wait_swap(t,visit,2600)
	t.check(not visit.active and room.player.position.distance_to(previous_pose)<.15 and (visit.ledger_seen or OS.get_cmdline_user_args().has("--cabin-art-before") or OS.get_environment("AFTERLIGHT_CABIN_BEFORE")=="1"),"E returns to the exact courtyard with this session's field-log acknowledgment")
	t.check(room.camera.far==home_far and room.camera.environment==env and room.sun.visible==sun,"courtyard environmental state restores precisely")
	t.check(room.hud.transition_alpha<.015 and not room.in_transition,"return clears without leaving input locked")
	await face_here(t,room,visit.ENTRY)
	room.s.head_motion=0
	await tap(t,room,KEY_E)
	await wait_swap(t,visit)
	t.check(visit.active and visit.particle_budget()==0,"reduced-motion entry remains playable")
	await tap(t,room,KEY_ESCAPE)
	await wait_swap(t,visit,2600)
	room.s.head_motion=motion_
	t.check(not visit.active and room.player.position.distance_to(previous_pose)<.15,"Esc still returns to the same courtyard pose")
