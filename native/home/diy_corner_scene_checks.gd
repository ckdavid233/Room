extends RefCounted
func press(room,code:int) -> void:
	var event:=InputEventKey.new()
	event.pressed=true
	event.physical_keycode=code
	room._unhandled_input(event)
func run(t,room) -> void:
	room.start_play()
	room.quiet_walk=true
	await t.face(Vector3(7.65,.02,.25),Vector3(6.54,.44,.73))
	await t.settle(5)
	var diy=room.diy_corner
	press(room,KEY_B)
	await t.settle(3)
	t.check(diy.active and room.mode=="diy","B enters bounded tabletop DIY through real input")
	if not diy.active:return
	t.check(diy.valid,"default book placement has clear real-scene volume")
	await t.shot("diy-green-preview")
	var before:int=diy.entries.size()
	press(room,KEY_ENTER)
	await t.settle(3)
	t.check(diy.entries.size()==before+1 and not diy.valid,"confirmed solid item makes overlapping preview red")
	await t.shot("diy-red-overlap")
	press(room,KEY_Z)
	await t.settle(3)
	t.check(diy.entries.size()==before and diy.valid,"Z undoes and restores free volume")
	press(room,KEY_R)
	t.check(diy.quarter==1,"R rotates volume 90 degrees")
	press(room,KEY_2)
	t.check(diy.selected==1,"number key changes item")
	press(room,KEY_ESCAPE)
	t.check(not diy.active and room.mode=="play","Escape cancels preview without modifying saved items")
	press(room,KEY_B)
	diy._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	t.check(not diy.active and room.mode=="menu" and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE,"focus loss cancels preview and frees mouse safely")
	room.start_play()
