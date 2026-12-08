extends RefCounted

func run(tester,room) -> void:
	if OS.get_environment("AFTERLIGHT_HAND_RT")=="1":
		room.s.quality=3
		room.configure_quality()
		print("QA CLOTH RT quality=",room.quality_in_use," active=",room.env.get("rtgi_enabled"))
	room.start_play()
	var linen=room.linen
	tester.check(linen.ready_rig and linen.bones.size()==72,"cloth cage binds all 72 imported joints")
	if not linen.ready_rig:return
	linen.reset()
	var index:int=(linen.rows-2)*linen.cols+linen.cols-2
	var corner:Vector3=linen.rig.to_global(linen.points[index])
	# The stress pull below must still start inside an actual arm-reach pose.
	await tester.face(Vector3(.31,.02,-.26),corner)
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
	var pin:float=room.hands.hand.get_blend_shape_value(room.hands.pinch_index)
	print("QA CLOTH CONTACT metres=",room.hands.contact_distance," pose=",room.hands.grip_kind," strength=",pin)
	tester.check(room.hands.visible and room.hands.upper!=null and pin>.75 and room.hands.contact_error<.04,"first-person wrist and articulated elbow follow the grasp")
	var flipped:int=linen.inverted_cells()
	print("QA CLOTH CREASE inversions=",flipped," stretch=",linen.max_stretch)
	tester.check(flipped==0,"a real drag retains the surface winding of the whole duvet")
	print("QA CLOTH ARM wrist=",room.hands.cloth_wrist_clearance," elbow=",room.hands.cloth_elbow_clearance)
	tester.check(room.hands.cloth_wrist_clearance>.065 and room.hands.cloth_elbow_clearance>.18,"the wrist and sleeve approach the raised quilt from above")
	await tester.shot("14-pulling-the-duvet")
	# Pull across the near hem as well as upwards. This is the pose which can
	# push the cloth into itself while the grab point remains in reach.
	e=e.duplicate()
	e.relative=Vector2(-236,102)
	Input.parse_input_event(e)
	await room.get_tree().create_timer(.35).timeout
	print("QA CLOTH SIDEWAYS inversions=",linen.inverted_cells()," stretch=",linen.max_stretch)
	tester.check(linen.inverted_cells()==0,"oblique dragging does not invert the overlapped cloth layers")
	tester.check(room.hands.contact_error<.04 and room.hands.cloth_elbow_clearance>.18,"a diagonal pull stays attached without swinging the sleeve under the seam")
	await tester.shot("14b-pulling-across-the-duvet")
	e=e.duplicate()
	e.relative=Vector2(-630,-39)
	Input.parse_input_event(e)
	await room.get_tree().create_timer(.34).timeout
	var hand=room.hands
	var peak:=0.
	var line:PackedVector3Array=hand.sleeve_curve
	for i in range(1,line.size()-1):
		peak=maxf(peak,rad_to_deg((line[i]-line[i-1]).angle_to(line[i+1]-line[i])))
	print("QA SLEEVE FAR-LEFT curve_rings=",line.size()," largest_step_deg=",peak," centre_depth=",hand.sleeve_min_depth," screen_width=",hand.sleeve_screen_width," contact_error=",hand.contact_error," left_hand=",hand.left)
	tester.check(hand.flowing_sleeve.visible and not hand.upper.visible and not hand.fore_sleeve.visible and peak<24. and hand.sleeve_min_depth>=.12 and hand.sleeve_screen_width<=.057 and hand.contact_error<.035,"far-left cloth drag uses the continuous sleeve, clear of camera, and keeps grip")
	await tester.shot("14c-duvet-far-left")
	e=e.duplicate()
	e.relative=Vector2(1140,11)
	Input.parse_input_event(e)
	await room.get_tree().create_timer(.39).timeout
	print("QA SLEEVE FAR-RIGHT left_hand=",hand.left," contact_error=",hand.contact_error)
	tester.check(hand.active_contact and hand.contact_error<.045,"right-side sweep holds contact after the anatomical hand exchange")
	await tester.shot("14d-duvet-far-right")
	grip=grip.duplicate()
	grip.pressed=false
	Input.parse_input_event(grip)
	Input.flush_buffered_events()
	tester.check(linen.grabbed==-1,"key-up immediately releases the folded cloth")
	room.hands._process(.022)
	tester.check(room.hands.engaged and room.hands.flowing_sleeve.visible and not room.hands.upper.visible,"the old hard sleeve does not pop back during rapid release")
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
	var pillow:MeshInstance3D=room.bed_rest.pillow
	var capped:=false
	if pillow and pillow.mesh is ArrayMesh:
		var mesh:=pillow.mesh as ArrayMesh
		var low:=INF
		for surface in mesh.get_surface_count():
			for vertex in mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
				low=minf(low,pillow.to_global(vertex).y)
		var bottom_move:=0.
		var top_drop:=0.
		for surface in mesh.get_surface_count():
			var verts:PackedVector3Array=mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			var morphs:=mesh.surface_get_blend_shape_arrays(surface)
			if morphs.is_empty():continue
			var changes:PackedVector3Array=morphs[0][Mesh.ARRAY_VERTEX]
			for i in verts.size():
				var delta:=pillow.global_basis*changes[i]
				if pillow.to_global(verts[i]).y<low+.004:bottom_move=maxf(bottom_move,delta.length())
				top_drop=maxf(top_drop,-delta.y)
		capped=bottom_move<.001 and top_drop>.030
	tester.check(capped,"pillow depresses at the head without pushing its underside down")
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
	await make_by_hand(tester,room)

func make_by_hand(tester,room) -> void:
	var linen=room.linen
	room.s.made=false
	room.poses.bed=0.
	room.goals.bed=0.
	room.sample_animation("bed",0.)
	linen.reset()
	for side in 2:
		var index:int=0 if side==0 else linen.cols-1
		var eye:=Vector3(-2.42,.02,-1.81) if side==0 else Vector3(.43,.02,-1.81)
		await tester.face(eye,linen.rig.to_global(linen.points[index]))
		var pinched:bool=linen.pinch()
		tester.check(pinched and linen.align_side==side,"normal targeting can pinch head corner %d"%side)
		if not pinched or linen.align_side!=side:
			linen.release(false)
			return
		if side==0:
			linen.release()
			tester.check(linen.alignment==0 and not room.s.made,"early release leaves duvet unfinished")
			await tester.face(eye,linen.rig.to_global(linen.points[index]))
			pinched=linen.pinch()
			tester.check(pinched and linen.align_side==side,"early release may be retried")
			if not pinched or linen.align_side!=side:
				linen.release(false)
				return
		# Feed the authored target to test deterministic two-corner outcomes at
		# every quality/viewport size. The normal drag input is checked above.
		linen.target=linen.made[linen.grabbed]
		linen.bound_target()
		await tester.settle(12)
		print("QA LINEN ALIGN side=",side," id=",linen.grabbed," origin=",linen.origin," target=",linen.target," cloth=",linen.points[linen.grabbed]," made=",linen.made[linen.grabbed])
		tester.check(linen.near_alignment() and linen.align_hint_ready,"cloth reaches the alignment threshold visibly")
		linen.release()
		var restored=room.Memory.new()
		restored.restore()
		if side==0:
			tester.check(linen.alignment==1 and restored.data.linen_alignment==1 and not restored.data.made,"the first corner persists alone")
			await tester.shot("24-linen-one-corner")
		else:
			tester.check(linen.making and restored.data.made and restored.data.linen_alignment==0,"both corners start the gradual final settle and save")
			await room.get_tree().create_timer(1.25).timeout
			tester.check(linen.settled and not linen.making and not linen.is_physics_processing() and room.s.cloth.is_empty(),"made bedding finishes flat and the solver sleeps")
			await tester.shot("25-linen-made-by-hand")
