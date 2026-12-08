extends RefCounted
const ENTRY:=Vector3(16.78,.02,-.76)
func key(room,code:int) -> void:
	var e:=InputEventKey.new()
	e.physical_keycode=code
	e.pressed=true
	room._unhandled_input(e)
func hold(on:bool) -> void:
	var e:=InputEventKey.new()
	e.physical_keycode=KEY_W
	e.pressed=on
	Input.parse_input_event(e)
func run(t,g) -> void:
	g.start_play()
	g.clockwork.data.speed=0
	g.s.hand=true
	var v=g.forest_visit
	await t.face(ENTRY,v.ENTRY)
	t.check(g.action_id=="home_forest_trail","normal E prompt accesses creek")
	key(g,KEY_E)
	var stop:=Time.get_ticks_msec()+25000
	while v.loading and Time.get_ticks_msec()<stop:await g.get_tree().process_frame
	t.check(v.active and not v.loading,"real forest instance active after E")
	if not v.active or not v.scene:return
	var w=v.wade
	var forest=v.scene
	var Z:=3.96
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--cross-z="):Z=float(arg.trim_prefix("--cross-z="))
	var start:=Vector3(57.21,1.,Z)
	start.y=forest.terrain_y(start.x-55.,Z)+.09
	await t.face(start,start+Vector3(-2.,-.48,0.))
	for i in 20:await g.get_tree().physics_frame
	t.check(w.moisture<.01 and w.water_depth<.014,"dry at the top of the bank")
	if DisplayServer.get_name()!="headless":
		g.pitch=-1.1
		g.camera.rotation.x=g.pitch
		await t.shot("wade-01-dry")
	hold(true)
	var deepest:=0.
	var leaving:=false
	var got_wet_shot:=false
	for i in 295:
		await g.get_tree().physics_frame
		deepest=maxf(deepest,w.water_depth)
		if w.water_depth>.085 and w.wade_count>0 and not got_wet_shot:
			got_wet_shot=true
			if DisplayServer.get_name()!="headless":
				g.pitch=-1.10
				g.camera.rotation.x=g.pitch
				await t.shot("wade-02-water-splash")
		if w.wade_count>=2 and w.water_depth<.015:
			leaving=true
			break
	hold(false)
	print("WADE MID ",g.player.position," depth=",deepest," moisture=",w.moisture," hem=",w.soaked_height," wade=",w.wade_count," prints=",w.print_count)
	t.check(deepest>.095 and w.wade_count>=2 and w.moisture>.4,"actual WASD crosses water with multiple measured splashing contacts")
	t.check(w.soaked_height<=deepest+.071 and w.soaked_height>=deepest+.022,"wet hem follows maximum measured depth instead of all trousers")
	if not leaving:
		g.yaw=-PI*.5
		g.camera.rotation.y=g.yaw
	g.pitch=-1.05
	g.camera.rotation.x=g.pitch
	hold(true)
	for i in 135:
		await g.get_tree().physics_frame
		if w.print_count>=4:break
	hold(false)
	for i in 5:await g.get_tree().physics_frame
	print("WADE EXIT ",g.player.position," depth=",w.water_depth," moisture=",w.moisture," hem=",w.soaked_height," wade=",w.wade_count," prints=",w.print_count)
	t.check(w.print_count>=2 and w.water_depth<.026,"leaving water deposits a bounded trail of individual wet soles")
	var all_dry:=true
	var both:=false
	var first_side:=-1.
	for stamp in w.prints:
		var at:Vector3=forest.to_global(stamp.at)
		all_dry=all_dry and w.water_height(at)<at.y+.012
		if first_side<0.:first_side=stamp.side
		both=both or first_side!=stamp.side
	t.check(all_dry and both,"both feet printed on dry ground; creek never gets a soil mark")
	for i in 16:await g.get_tree().process_frame
	if DisplayServer.get_name()!="headless":
		t.check(g.mirror.resident.wet_overlay_on,"looking down uses the resident's own rigged lower-body overlay")
		if not w.prints.is_empty():
			var first:Vector3=forest.to_global(w.prints.front().at)
			var bank:Vector3=forest.to_global(w.prints[mini(1,w.prints.size()-1)].at)
			var standing:=bank+Vector3(.04,0.,.42)
			standing.y=forest.terrain_y(standing.x-55.,standing.z)+.03
			await t.face(standing,standing+Vector3(.34,0.,.04))
			await t.shot("wade-03-wet-trousers")
			await t.face(standing,bank.lerp(first,.57))
			await t.shot("wade-04-footprints")
		else:
			await t.shot("wade-03-wet-trousers")
			await t.shot("wade-04-footprints")
	var start_amount:float=w.moisture
	key(g,KEY_ESCAPE)
	stop=Time.get_ticks_msec()+9000
	while v.loading and Time.get_ticks_msec()<stop:await g.get_tree().process_frame
	for i in 10:await g.get_tree().physics_frame
	t.check(not v.active and w.moisture>0. and w.moisture<start_amount and w.prints.is_empty(),"courtyard return keeps damp trousers drying without leaking forest marks")
