extends RefCounted

func wait(room,duration:float) -> void:await room.get_tree().create_timer(duration).timeout

func key(room,code:int,pressed:=true) -> void:
	var e:=InputEventKey.new()
	e.physical_keycode=code
	e.pressed=pressed
	Input.parse_input_event(e)
	await room.get_tree().process_frame
	if pressed and code!=KEY_SPACE:
		var up:=e.duplicate()
		up.pressed=false
		Input.parse_input_event(up)
		await room.get_tree().process_frame

func walk_to(room,goal:Vector2) -> void:
	var step:=InputEventKey.new()
	step.physical_keycode=KEY_W
	step.pressed=true
	Input.parse_input_event(step)
	var end:=Time.get_ticks_msec()+4300
	while Time.get_ticks_msec()<end:
		var here:=Vector2(room.player.position.x,room.player.position.z)
		var span:=goal-here
		if span.length()<.12:break
		room.yaw=atan2(-span.x,-span.y)
		room.pitch=-.23
		await room.get_tree().physics_frame
	step=step.duplicate()
	step.pressed=false
	Input.parse_input_event(step)
	await wait(room,.12)

func run(t,room) -> void:
	room.start_play()
	var tea=room.tea
	var d:Dictionary=tea.d
	var station:Vector3=tea.to_global(tea.pot_home+Vector3.UP*.045)
	await t.face(Vector3(-2.12,.02,2.09),station)
	t.check(room.action_id=="tea","tea trolley reachable from the room")
	if room.action_id!="tea":return
	await key(room,KEY_E)
	t.check(room.mode=="tea" and tea.working,"E enters three-dimensional tea workstation")
	t.check(tea.on_dock(),"physics cup starts upright on its saucer")
	await key(room,KEY_1)
	await key(room,KEY_E)
	t.check(d.heating,"stove switch starts simulated heating")
	var started:=Time.get_ticks_msec()
	while d.temp<79. and Time.get_ticks_msec()-started<27000:await room.get_tree().process_frame
	await key(room,KEY_E)
	t.check(not d.heating and d.temp>=78.5,"stove raises temperature, player switches off at target")
	await t.shot("19-harbour-tea")
	var water:float=d.water
	await key(room,KEY_SPACE)
	await wait(room,2.35)
	t.check(tea.holding and tea.drip.visible and tea.pouring.playing,"tilting kettle produces ballistic stream and spatial pour")
	await t.shot("20-tea-pour")
	await key(room,KEY_SPACE,false)
	await wait(room,.72)
	t.check(d.brew>58. and d.brew<152. and absf(water-d.water-d.brew)<1.,"kettle loses the measured volume that reaches the infuser")
	var previous:float=d.brew
	tea.aim=Vector2(.079,.064)
	await key(room,KEY_SPACE)
	await wait(room,1.05)
	await key(room,KEY_SPACE,false)
	await wait(room,.70)
	t.check(tea.spilled>2 and absf(d.brew-previous)<1.,"missing the pot wets the tray and consumes separate water")
	tea.aim=Vector2.ZERO
	await key(room,KEY_ESCAPE)
	var time:float=d.time
	await wait(room,2.0)
	t.check(d.time>time+1. and room.mode=="play","tea keeps steeping while the player moves away")
	await t.face(Vector3(-2.12,.02,2.09),station)
	await key(room,KEY_E)
	var before:float=d.brew+d.cup
	await key(room,KEY_F)
	await wait(room,3.65)
	t.check(d.strained and d.cup>55. and absf(before-d.brew-d.cup)<1.0,"straining and serving conserve liquid between pot and cup")
	tea.panel.act("pick")
	t.check(room.mode=="play" and room.props.held==tea.cup,"served teacup becomes a movable physics object")
	var sip:float=d.cup
	await key(room,KEY_R)
	await wait(room,.20)
	var deadline:=Time.get_ticks_msec()+2200
	while tea.drinking and Time.get_ticks_msec()<deadline:await room.get_tree().process_frame
	print("QA TEA sip before=",sip," after=",d.cup," mode=",room.mode," holding=",room.props.held==tea.cup," log=",d.tastings.size()," drinking=",tea.drinking)
	t.check(d.cup<sip-10 and d.tastings.size()>0 and room.props.held==tea.cup,"sip produces a tasting entry and returns cup to hand")
	# Move near the reading chair through the same movement/camera setup.
	await walk_to(room,Vector2(-1.12,2.08))
	print("QA TEA at chair pos=",room.player.position," held=",room.props.held==tea.cup," distance=",room.camera.global_position.distance_to(room.reading.position))
	await key(room,KEY_T)
	await wait(room,.65)
	t.check(room.mode=="seat" and tea.seated_cup,"tea can be carried to the reading chair")
	if room.mode=="seat":
		await key(room,KEY_R)
		await wait(room,.98)
		await t.shot("21-tea-by-window")
		await key(room,KEY_E)
		t.check(room.mode=="play" and room.props.held==tea.cup and not tea.cup.freeze,"standing returns the physical cup")
	await walk_to(room,Vector2(-2.15,2.10))
	await t.face(room.player.position,tea.to_global(tea.cup_home))
	var surface:Dictionary=room.props.hand_ray(room.camera,2.3) if room.props.held else {}
	print("QA TEA return before held=",room.props.held==tea.cup," pos=",room.player.position," range=",room.camera.position.distance_to(tea.to_global(tea.cup_home))," intersection=",surface.get("position")," saucer=",tea.to_global(tea.cup_home))
	await key(room,KEY_F)
	await wait(room,.28)
	print("QA TEA returned held=",room.props.held==tea.cup," cup=",tea.cup.position," saucer distance=",tea.cup.global_position.distance_to(tea.to_global(tea.cup_home))," upright=",tea.cup.global_basis.y.dot(Vector3.UP))
	t.check(room.props.held==null and tea.on_dock(),"cup can be returned to its actual saucer with F")
	room.save_game()
	var restored=room.Memory.new()
	restored.restore()
	t.check(restored.data.tea.tastings.size()>0 and absf(float(restored.data.tea.cup)-d.cup)<.01,"brew, fill and tasting notes persist")
