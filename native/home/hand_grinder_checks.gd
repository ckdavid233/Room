extends RefCounted

func press(room,code:int) -> void:
	var event:=InputEventKey.new()
	event.pressed=true
	event.physical_keycode=code
	room._unhandled_input(event)

func pointer(room,pressed:bool) -> void:
	var event:=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_LEFT
	event.pressed=pressed
	room._unhandled_input(event)

func drag(room,dx:float) -> void:
	var event:=InputEventMouseMotion.new()
	event.relative=Vector2(dx,0.)
	room._unhandled_input(event)

func run(t,room) -> void:
	room.start_play()
	room.quiet_walk=true
	var grinder=room.hand_grinder
	await t.face(Vector3(5.59,.016,-4.59),grinder.to_global(Vector3(0,.13,.06)))
	await t.settle(8)
	t.check(room.action_id==grinder.ACTION,"the real camera ray selects the grinder on the countertop")
	if room.action_id!=grinder.ACTION:return
	t.check(grinder.state.stage==0,"the fresh QA profile starts with an empty burr grinder")
	if grinder.state.stage!=0:return
	press(room,KEY_E)
	t.check(grinder.state.stage==1 and grinder.beans.visible,"E loads visible beans before grinding")
	pointer(room,true)
	await room.get_tree().create_timer(.25).timeout
	t.check(grinder.held and is_zero_approx(float(grinder.state.angle)),"holding without a drag cannot grind")
	var initial_handle:Vector3=grinder.grip_world()
	var old_yaw:float=room.yaw
	drag(room,-26.)
	await room.get_tree().create_timer(.13).timeout
	t.check(is_zero_approx(float(grinder.state.angle)),"the reverse stroke does not grind")
	for i in 7:
		drag(room,31.)
		await room.get_tree().create_timer(.085).timeout
	t.check(float(grinder.state.angle)>2.0 and is_equal_approx(room.yaw,old_yaw),"drag moves the crank without turning the player's view")
	var travel:=initial_handle.distance_to(grinder.grip_world())
	print("QA GRINDER HAND travel=",travel," reach=",room.hands.contact_distance,
		" engaged=",room.hands.engaged," visible=",room.hands.visible," error=",room.hands.contact_error)
	t.check(travel>.09,"the wooden knob visibly travels along the crank arc")
	t.check(room.hands.engaged and room.hands.visible and room.hands.contact_error<.035,"the hand follows the crank's moving wooden knob")
	await t.shot("grinder-crank-contact")
	pointer(room,false)
	var checkpoint:float=grinder.state.angle
	await room.get_tree().create_timer(.26).timeout
	var saved=room.Memory.new()
	saved.restore()
	var saved_grinder:Dictionary=saved.data.home.get("hand_grinder",{})
	t.check(not grinder.held and is_equal_approx(float(grinder.state.angle),checkpoint) and absf(float(saved_grinder.get("angle",-1.))-checkpoint)<.001,"letting go stops the crank and saves the partial grind")
	t.check("续磨" in grinder.prompt() and "现磨粉 0 份" in grinder.prompt(),"a partly finished batch explicitly shows how to resume and its stock")
	pointer(room,true)
	for i in 40:
		if not grinder.held:break
		drag(room,33.)
		await room.get_tree().create_timer(.093).timeout
	pointer(room,false)
	t.check(grinder.state.stage==2 and grinder.powder.visible and not grinder.beans.visible,"the full crank run converts loaded beans into visible grounds")
	press(room,KEY_E)
	await room.get_tree().create_timer(.46).timeout
	t.check(grinder.state.stage==3 and grinder.drawer.position.z>.10,"E draws out the grounds tray on its rails")
	await t.shot("grinder-open-drawer")
	press(room,KEY_E)
	t.check(grinder.state.stage==0 and grinder.state.servings==1,"collecting the tray closes the work cycle and stores one serving")
	var coffee=room.home.household.coffee
	await t.face(Vector3(4.81,.016,-4.59),coffee.FILTER_CENTER)
	await t.settle(8)
	t.check(room.action_id=="home_filter","the player can select the real pour-over filter")
	if room.action_id!="home_filter":return
	t.check("现磨粉（1 份）" in coffee.guide("filter"),"the filter shows the actual ground-coffee stock")
	await t.shot("coffee-dose-choice")
	var start_cups:=int(coffee.d.cups)
	# Preheat the fixture directly; actual key and mouse events select and pour.
	coffee.d.temp=92.
	press(room,KEY_R)
	t.check(coffee.d.stage=="filter" and coffee.d.dose=="pantry" and grinder.state.servings==1,"R prepares pantry grounds without spending any fresh stock")
	pointer(room,true)
	coffee.tick(.55)
	coffee.tick(12.0)
	pointer(room,false)
	var ready_save=room.Memory.new()
	ready_save.restore()
	var saved_coffee:Dictionary=ready_save.data.home.get("coffee",{})
	t.check(coffee.d.stage=="cup" and saved_coffee.get("stage")=="cup" and saved_coffee.get("dose")=="pantry","a full pour automatically saves the ready cup and its actual dose")
	press(room,KEY_E)
	var pantry_log:Array=room.home.d.house_log
	t.check(int(coffee.d.cups)==start_cups+1 and not pantry_log.is_empty() and str(pantry_log[0].entry).begins_with("预磨 · "),"drinking the pantry cup records its true source in the household log")
	coffee.d.temp=92.
	press(room,KEY_E)
	press(room,KEY_R)
	t.check(coffee.d.stage=="filter" and coffee.d.dose=="fresh" and grinder.state.servings==0,"E spends exactly one fresh serving, and R cannot replace a loaded filter")
	pointer(room,true)
	coffee.tick(.55)
	coffee.tick(6.0)
	pointer(room,false)
	press(room,KEY_E)
	t.check(coffee.d.stage=="cup" and coffee.cup_description().begins_with("现磨 · "),"a manually finished fresh cup preserves its provenance through extraction")
	await t.shot("coffee-fresh-cup")
	press(room,KEY_E)
	var fresh_log:Array=room.home.d.house_log
	t.check(int(coffee.d.cups)==start_cups+2 and fresh_log.size()>=2 and str(fresh_log[0].entry).begins_with("现磨 · ") and str(fresh_log[1].entry).begins_with("预磨 · "),"two drinks retain their separate ground-coffee sources in order")
	press(room,KEY_E)
	t.check(coffee.d.stage=="filter" and coffee.d.dose=="pantry","E still prepares a normal brew when the fresh stock is empty")
