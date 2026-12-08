extends RefCounted

func key(t,code:Key) -> void:
	var e:=InputEventKey.new()
	e.physical_keycode=code
	e.pressed=true
	Input.parse_input_event(e)
	await t.settle(2)
	e=e.duplicate()
	e.pressed=false
	Input.parse_input_event(e)
	await t.settle(2)

func click(room,at:Vector2) -> void:
	var e:=InputEventMouseButton.new()
	e.position=at
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=true
	room._unhandled_input(e)

func run(t,room) -> void:
	room.start_play()
	room.quiet_walk=false
	room.clockwork.data.speed=0
	room.clockwork.set_minute(946)
	room.apply_hour()
	await t.face(Vector3(8.78,.012,-3.67),Vector3(8.68,1.26,-4.69))
	await t.settle(12)
	t.check(room.action_id=="home_fridge","normal view targets the breakfast fridge")
	await key(t,KEY_F7)
	await key(t,KEY_N)
	t.check(room.hud.ritual_open and room.hud.ritual_state().active,"paper journal opens and starts with its original keys")
	t.check(room.hud.interaction_guide_open,"context guide is exposed by default")
	await t.shot("paper-day-guide-and-journal")
	await key(t,KEY_F6)
	await key(t,KEY_F7)
	t.check(not room.hud.interaction_guide_open and not room.hud.ritual_open,"paper cards both fold away without ending the ritual")
	t.check(room.hud.ritual_state().active,"folded paper journal retains the active page")
	await t.shot("paper-folded")
	await key(t,KEY_F6)
	await key(t,KEY_F7)
	room.clockwork.set_minute(1270)
	room.apply_hour()
	await t.settle(8)
	await t.shot("paper-night-guide-and-journal")
	await key(t,KEY_F1)
	t.check(room.mode=="guide" and room.guide.visible and room.guide.whole,"paper handbook opens on the whole-home map")
	if room.mode!="guide":return
	await t.settle(8)
	var grinder_index:=-1
	for i in room.guide.BOOK.size():
		if "磨豆" in str(room.guide.BOOK[i][0]):
			grinder_index=i
			break
	t.check(grinder_index>=0,"handbook includes the grinder")
	if grinder_index<0:return
	var region_found:=false
	for region:Array in room.guide.regions:
		if int(region[1])==grinder_index:
			var marker:Rect2=region[0]
			click(room,room.guide.origin()+marker.get_center()*room.guide.factor())
			region_found=true
			break
	await t.settle(3)
	t.check(region_found and room.guide.selected==grinder_index,"clicking the grinder's drawn marker selects its guide")
	await t.shot("paper-handbook-grinder")
	if room.guide.selected!=grinder_index:return
	await key(t,KEY_ENTER)
	t.check(room.mode=="play" and room.guide.marked==grinder_index,"Enter pins the grinder and returns to the house")
	await t.settle(3)
	await t.shot("paper-grinder-marker")