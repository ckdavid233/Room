extends RefCounted
const START:=Vector3(16.78,.02,-.76)

func key(room,code:int) -> void:
	var e:=InputEventKey.new()
	e.physical_keycode=code
	e.pressed=true
	room._unhandled_input(e)

func wait_swap(t,visit,ms:=27000) -> void:
	var stop:=Time.get_ticks_msec()+ms
	while visit.loading and Time.get_ticks_msec()<stop:
		await t.get_tree().process_frame

func run(t,room) -> void:
	room.start_play()
	var visit=room.forest_visit
	var home_far:float=room.camera.far
	var env:Environment=room.camera.environment
	var sun:bool=room.sun.visible
	await t.face(START,visit.ENTRY)
	t.check(room.action_id=="home_forest_trail","first-person ray discovers optional creek trail marker")
	t.check(is_instance_valid(visit.entrance) and visit.entrance.name=="CourtyardTrailLight","approach uses the sheltered stone trail light")
	var motion_:int=room.s.head_motion
	room.s.head_motion=0
	t.check(visit.particle_budget()==0,"reduced motion turns off decorative particles")
	room.s.head_motion=motion_
	if DisplayServer.get_name()!="headless":
		await t.settle(18)
		await t.shot("forest-trail-light")
	key(room,KEY_E)
	if DisplayServer.get_name()!="headless":
		var reveal_limit:=Time.get_ticks_msec()+900
		while room.hud.transition_alpha<.48 and Time.get_ticks_msec()<reveal_limit and visit.loading:
			await t.get_tree().process_frame
		t.check(room.in_transition and room.hud.transition_alpha>=.45,"transition covers the view before the playable scene swaps")
		await t.shot("forest-transition-curtain")
	await wait_swap(t,visit)
	t.check(visit.active and is_instance_valid(visit.scene),"ordinary E lazily enters the creek without changing the house scene")
	if not visit.active:return
	await t.settle(18)
	t.check(visit.scene.contains(room.player.position) and room.player.position.x>48. and room.camera.far<home_far,"spawn and local camera stay inside creek bounds")
	t.check(not room.sun.visible,"main courtyard sun does not light the forest a second time")
	t.check(room.hud.transition_alpha<.015 and not room.in_transition and is_instance_valid(visit.scene.exit_gateway),"fade clears completely and the matching physical return light is present")
	var at:Vector3=room.player.position
	var w:=InputEventKey.new()
	w.physical_keycode=KEY_W
	w.pressed=true
	Input.parse_input_event(w)
	for i in 52:await room.get_tree().physics_frame
	w=w.duplicate()
	w.pressed=false
	Input.parse_input_event(w)
	t.check(room.player.position.distance_to(at)>.42 and visit.scene.contains(room.player.position),"WASD navigates real 3D terrain with a valid walking pose")
	room.save_game()
	var saved:=preload("res://world_state.gd").new()
	saved.restore()
	t.check(saved.data.pose[0] is Vector3 and saved.data.pose[0].x<20.,"no forest coordinate is written to an ordinary home save")
	if DisplayServer.get_name()!="headless":
		await t.shot("forest-creek-walk")
		var creek:=Vector3(55.80,.42,7.9)
		var cabin:=Vector3(57.60,.42,4.5)
		creek.y=visit.scene.terrain_y(creek.x-55.,creek.z)+.03
		cabin.y=visit.scene.terrain_y(cabin.x-55.,cabin.z)+.03
		await t.face(creek,Vector3(54.2,1.65,-4.9))
		await t.shot("forest-creek-composition")
		await t.face(cabin,Vector3(60.5,2.0,-2.7))
		await t.shot("forest-cabin-path")
	var endpoint:Vector3=visit.scene.EXIT
	await t.face(endpoint+Vector3(0,-.58,-1.29),endpoint)
	t.check(room.action_id=="forest_exit","first-person ray discovers the stone return light")
	if DisplayServer.get_name()!="headless":
		await t.settle(14)
		await t.shot("forest-return-light")
	key(room,KEY_E)
	await wait_swap(t,visit,2600)
	t.check(not visit.active and room.player.position.distance_to(START)<.12,"physical return with E restores the original courtyard approach")
	t.check(room.camera.far==home_far and room.camera.environment==env and room.sun.visible==sun,"courtyard light and camera state restore precisely")
	t.check(room.hud.transition_alpha<.015 and not room.in_transition,"return curtain clears without leaving input locked")
	await t.face(START,visit.ENTRY)
	room.s.head_motion=0
	key(room,KEY_E)
	await wait_swap(t,visit)
	t.check(visit.active and visit.particle_budget()==0,"shorter reduced-motion entry remains playable")
	key(room,KEY_ESCAPE)
	await wait_swap(t,visit,2600)
	room.s.head_motion=motion_
	t.check(not visit.active and room.player.position.distance_to(START)<.12,"Esc still returns to the exact courtyard pose")
