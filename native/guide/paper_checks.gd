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
	var ink:Font=room.hud.paper_body
	t.check(ink is FontFile and ink.resource_path.ends_with("MaShanZheng-Regular.ttf"),"paper body uses the bundled handwritten font, not the system fallback")
	t.check(ink.has_char(0x624b) and ink.has_char(0x6809) and ink.has_char(0x95e8),"handwritten asset supports representative Chinese glyphs")
	var title_width:=ink.get_string_size("居家手记  0/3",HORIZONTAL_ALIGNMENT_LEFT,-1,22).x
	t.check(title_width<=149.,"handwritten heading fits beside the close key on a narrow paper card")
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
	await t.face(Vector3(.62,.012,-.49),Vector3(3.25,1.03,-1.145))
	await key(t,KEY_F1)
	t.check(room.mode=="guide" and room.guide.visible and room.guide.whole,"paper handbook opens the whole-home map even from the bedroom")
	t.check(room.guide.selected==room.guide.BEDROOM_DOOR_PAGE and room.guide.location_name(room.guide.selected)=="卧室木移门","first selected marker is the named bedroom sliding door")
	if room.mode!="guide":return
	await t.settle(8)
	var door_pin:=false
	var details_toggle:=Rect2()
	for region:Array in room.guide.regions:
		if int(region[1])==room.guide.BEDROOM_DOOR_PAGE:door_pin=true
		if int(region[1])==-6:details_toggle=region[0]
	t.check(door_pin,"door pin was actually drawn on the whole-home map")
	await t.shot("paper-handbook-full-doorway")
	if details_toggle.size.x>0.:
		click(room,room.guide.origin()+details_toggle.get_center()*room.guide.factor())
		await t.settle(3)
		t.check(not room.guide.whole,"bedroom details remain selectable")
		click(room,room.guide.origin()+details_toggle.get_center()*room.guide.factor())
		await t.settle(3)
		t.check(room.guide.whole,"whole-home map can be restored")
	t.check(not room.guide.tour_open and room.guide.tour_pin<0,"first tour is optional, with no automatic waypoint")
	await key(t,KEY_T)
	t.check(room.guide.tour_open and room.guide.tour_stage==0 and room.guide.selected==room.guide.BEDROOM_DOOR_PAGE,"T opens a first tour at the bedroom door")
	await t.shot("paper-first-tour-doorway")
	var kitchen_tab:=Rect2()
	for region:Array in room.guide.regions:
		if int(region[1])==-12:kitchen_tab=region[0]
	t.check(kitchen_tab.size.x>0.,"kitchen stage tab is drawn")
	if kitchen_tab.size.x>0.:
		click(room,room.guide.origin()+kitchen_tab.get_center()*room.guide.factor())
		await t.settle(3)
		t.check(room.guide.tour_stage==2 and room.guide.selected==13,"stage tab selects kitchen")
		await key(t,KEY_RIGHT)
		t.check(room.guide.tour_stage==3 and room.guide.selected==18,"right edge selects the final balcony stage")
		await t.shot("paper-first-tour-watering")
		await key(t,KEY_RIGHT)
		t.check(room.guide.tour_stage==3,"tour does not wrap past the last stage")
		await key(t,KEY_LEFT)
		await key(t,KEY_LEFT)
		t.check(room.guide.tour_stage==1 and room.guide.selected==14,"Left visits the living-room stage")
		await t.shot("paper-first-tour-radio")
		await key(t,KEY_LEFT)
	await key(t,KEY_ENTER)
	t.check(room.mode=="play" and room.guide.marked==room.guide.BEDROOM_DOOR_PAGE and room.guide.tour_pin==0,"Enter pins the first-tour door and goes back to the game")
	await t.face(Vector3(2.30,.012,-1.14),Vector3(3.25,1.03,-1.145))
	await t.settle(8)
	t.check(room.guide.marked<0 and room.guide.tour_seen.has(0) and room.guide.tour_stage==1,"walking within a metre clears the waypoint and queues living room")
	await key(t,KEY_F1)
	t.check(room.mode=="guide" and room.guide.tour_open and room.guide.tour_stage==1,"F1 resumes the optional tour at its next stage")
	await key(t,KEY_T)
	t.check(not room.guide.tour_open and room.guide.whole and room.guide.selected==room.guide.BEDROOM_DOOR_PAGE,"T returns to the same normal handbook view")
	var grinder_index:=-1
	for i in room.guide.BOOK.size():
		if "磨豆" in str(room.guide.BOOK[i][0]):
			grinder_index=i
			break
	t.check(grinder_index==16,"handbook retains the grinder at point 17")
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