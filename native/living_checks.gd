extends RefCounted

func run(tester,room) -> void:
	room.start_play()
	var linen=room.linen
	tester.check(linen.ready_rig and linen.bones.size()==72,"cloth cage binds all 72 imported joints")
	if not linen.ready_rig:return
	linen.reset()
	var index:int=(linen.rows-2)*linen.cols+linen.cols-2
	var corner:Vector3=linen.rig.to_global(linen.points[index])
	await tester.face(Vector3(.48,.02,.10),corner)
	tester.check(room.action_id=="bed","ray reaches a near duvet corner")
	var grip:=InputEventKey.new()
	grip.physical_keycode=KEY_G
	grip.pressed=true
	Input.parse_input_event(grip)
	await tester.settle(6)
	tester.check(linen.grabbed>=0,"normal input pinches deformable cloth")
	if linen.grabbed<0:return
	var id:int=linen.grabbed
	var rest:Vector3=linen.rest[id]
	var rest_all:PackedVector3Array=linen.rest.duplicate()
	var e:=InputEventMouseMotion.new()
	e.relative=Vector2(-82,-174)
	Input.parse_input_event(e)
	await room.get_tree().create_timer(.6).timeout
	var shifted:=0
	for i in linen.points.size():
		if linen.points[i].distance_to(rest_all[i])>.033:shifted+=1
	tester.check(linen.points[id].distance_to(rest)>.12 and shifted>4,"pinch deforms the held point and neighbouring particles")
	tester.check(room.hands.visible and room.hands.upper!=null and room.hands.hand.get_blend_shape_value(room.hands.pinch_index)>.75,"first-person wrist and articulated elbow follow the grasp")
	await tester.shot("14-pulling-the-duvet")
	grip=grip.duplicate()
	grip.pressed=false
	Input.parse_input_event(grip)
	await room.get_tree().create_timer(3.45).timeout
	tester.check(linen.grabbed==-1 and linen.settled and not linen.is_physics_processing(),"cloth falls, settles and solver sleeps")
	var old=room.Memory.new()
	old.restore()
	tester.check(old.data.cloth.size()==72,"hand-made crease is saved")
	var bounded:=true
	for i in linen.points.size():
		if not linen.points[i].is_finite() or linen.points[i].distance_to(rest_all[i])>.88:bounded=false
	tester.check(bounded,"all simulated points remain bounded")
	await tester.shot("15-settled-linen")
	await tester.face(Vector3(.48,.02,.10),corner)
	room.interact()
	await room.get_tree().create_timer(1.15).timeout
	tester.check(room.s.cloth.is_empty() and is_equal_approx(room.poses.bed,float(room.s.made)),"quick bed-making still resets local creases")
	room.open_panel("rest")
	room.command("lie")
	await room.get_tree().create_timer(1.3).timeout
	tester.check(room.mode=="bedrest" and room.bed_rest.active and room.camera.position.distance_to(room.bed_rest.PILLOW)<.015,"reclining transitions from the bedside to pillow height")
	var before:PackedVector3Array=linen.points.duplicate()
	room.bed_rest.toggle_cover()
	await room.get_tree().create_timer(.9).timeout
	var distance:=0.
	for i in before.size():distance=maxf(distance,before[i].distance_to(linen.points[i]))
	tester.check(distance>.08 and room.bed_rest.pillow.get_blend_shape_value(0)>.9 and room.bed_rest.filtered,"body, pillow and pulled blanket share the resting pose")
	await tester.shot("23-reclining-under-linen")
	var bed_event:=InputEventKey.new()
	bed_event.physical_keycode=KEY_R
	bed_event.pressed=true
	room._unhandled_input(bed_event)
	tester.check(room.mode=="rest" and room.return_mode=="bedrest","bedside alarm opens without leaving the pillow")
	room.command("back")
	tester.check(room.mode=="bedrest","alarm back returns to reclining view")
	await room.bed_rest.leave()
	tester.check(room.mode=="play" and not room.bed_rest.active and not room.bed_rest.filtered,"get up restores posture, cloth and room acoustics")
