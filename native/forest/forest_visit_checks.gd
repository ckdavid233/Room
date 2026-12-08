extends RefCounted
const START:=Vector3(16.78,.02,-.76)

func key(room,code:int) -> void:
	var e:=InputEventKey.new()
	e.physical_keycode=code
	e.pressed=true
	room._unhandled_input(e)

func run(t,room) -> void:
	room.start_play()
	var visit=room.forest_visit
	var home_far:float=room.camera.far
	var env:Environment=room.camera.environment
	var sun:bool=room.sun.visible
	await t.face(START,visit.ENTRY)
	t.check(room.action_id=="home_forest_trail","first-person ray discovers optional creek trail marker")
	key(room,KEY_E)
	var stop:=Time.get_ticks_msec()+28000
	while visit.loading and Time.get_ticks_msec()<stop:
		await room.get_tree().process_frame
	t.check(visit.active and is_instance_valid(visit.scene),"ordinary E lazily enters the creek without changing the house scene")
	if not visit.active:return
	await t.settle(18)
	t.check(visit.scene.contains(room.player.position) and room.player.position.x>48. and room.camera.far<home_far,"spawn and local camera stay inside creek bounds")
	t.check(not room.sun.visible,"main courtyard sun does not light the forest a second time")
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
	key(room,KEY_ESCAPE)
	t.check(not visit.active and room.player.position.distance_to(START)<.12,"Esc returns to the original courtyard approach")
	t.check(room.camera.far==home_far and room.camera.environment==env and room.sun.visible==sun,"courtyard light and camera state restore precisely")
