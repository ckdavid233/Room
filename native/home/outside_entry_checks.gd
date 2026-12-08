extends RefCounted

func run(t,g) -> void:
	g.start_play()
	var yard=g.home.courtyard
	t.check(is_instance_valid(yard) and not yard.opened,"front door exists and starts closed")
	if not is_instance_valid(yard):return
	var mesh: ArrayMesh=yard.close_green.get_child(0).mesh
	var arrays: Array=mesh.surface_get_arrays(0)
	var uvs: PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
	var verts: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var weighted:=0
	var herbs: PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV2]
	var herb_maturity:=0
	var grounded:=0
	var roots:=true
	for i in uvs.size():
		if uvs[i].x>.95:weighted+=1
		if herbs[i].x>.28:herb_maturity+=1
		if verts[i].y<.389:
			grounded+=1
			roots=roots and uvs[i].x==0.
	t.check(mesh.get_surface_count()==1 and weighted>1500 and grounded>0 and roots,"one foliage batch, attached blade tips and pinned roots")
	t.check(herb_maturity>500 and yard.close_green.triangle_count<13500,"fern and sedge carry independent stem bend within original geometry budget")
	var controls=preload("res://home/home_checks.gd").new()
	controls.t=t;controls.room=g;controls.home=g.home
	var walker=preload("res://home/herb_care_checks.gd").new()
	g.quiet_walk=true
	# A second process with the same private QA directory exercises a true reopen.
	if yard.state.received:
		t.check(yard.contains(g.player.position,.15) and not yard.opened and not yard.postcard.visible,"reload restores a safe walkable exterior pose with closed door and no duplicate mail")
		await t.face(Vector3(10.80,0.,-1.21),Vector3(9.58,1.17,-1.16))
		t.check(g.action_id=="home_entry_door","outside-facing restored camera reaches the same door")
		await controls.tap(KEY_E)
		await controls.wait_real(.68)
		var pass_:bool=await walker.along(t,g,controls,[Vector3(9.78,0.,-1.21),Vector3(9.08,0.,-1.21),yard.INSIDE_SAFE])
		print("QA YARD REOPEN door=",yard.opened," turn=",yard.turn," position=",g.player.position," action=",g.action_id)
		t.check(yard.opened and pass_,"reloaded courtyard can open the same physical door and re-enter")
		return
	await t.face(yard.INSIDE_SAFE,Vector3(9.59,1.17,-1.42))
	controls.press(KEY_W)
	for i in 50:await g.get_tree().physics_frame
	controls.press(KEY_W,false)
	await t.settle(4)
	t.check(g.player.position.x<9.49 and g.player.position.x>9.05,"closed leaf blocks genuine forward input before threshold")
	await t.face(yard.INSIDE_SAFE,Vector3(9.57,1.17,-1.42))
	t.check(g.action_id=="home_entry_door","ordinary camera ray hits front door")
	await controls.tap(KEY_E)
	await controls.wait_real(.72)
	t.check(yard.opened and yard.turn>1.26,"E opens hinged leaf and turns its collider")
	var landed:bool=await walker.walk_to(t,g,controls,yard.YARD_IN)
	t.check(landed and g.player.position.x>10.48,"ordinary WASD crosses the same scene threshold")
	if not landed:return
	var along:bool=await walker.along(t,g,controls,[Vector3(12.8,0.,-1.42),Vector3(15.5,0.,-1.42),Vector3(17.56,0.,-1.42),Vector3(17.68,0.,-2.30)])
	t.check(along and yard.contains(g.player.position,.06),"bounded stone path and mailbox approach are walkable")
	if not along:return
	g.s.forecast=2
	g.s.hour=2
	g.apply_hour()
	# The same value is eased by air.gd for every window and the outdoor court.
	g.s.weather=1
	g.air.rainfall=1.
	g.air.update_appearance()
	await controls.wait_real(.4)
	t.check(yard.rain.visible and yard.impact.visible and yard.ground.get_shader_parameter("wetness")>.9,"weather binds rain, impacts and wet stone outside")
	t.check(yard.rain.multimesh.instance_count==400 and yard.impact.multimesh.instance_count==54,"outdoor precipitation remains two bounded instance batches")
	# Dummy/headless has no RenderingServer instance buffer to read back.
	if DisplayServer.get_name()!="headless":
		var rain_matched := true
		for i in yard.impact.multimesh.instance_count:
			var drop: Transform3D=yard.rain.multimesh.get_instance_transform(i)
			var ripple: Transform3D=yard.impact.multimesh.get_instance_transform(i)
			rain_matched=rain_matched and drop.origin.distance_to(ripple.origin)<.0001 and drop.origin.x>11.70
			rain_matched=rain_matched and yard.rain.multimesh.get_instance_custom_data(i).is_equal_approx(yard.impact.multimesh.get_instance_custom_data(i))
		t.check(rain_matched,"stone impacts share falling drops' phase/location, clear of sheltered landing")
	if DisplayServer.get_name()!="headless":
		await t.face(Vector3(11.70,0.,-1.41),Vector3(17.8,.92,-2.07))
		await controls.wait_real(.25)
		yard.set_detail(false)
		await t.settle(12)
		await t.shot("courtyard-detail-before")
		yard.set_detail(true)
		await t.settle(12)
		await t.shot("courtyard-detail-after")
		await t.shot("courtyard-day-rain")
		if OS.get_cmdline_user_args().has("--courtyard-botanic-proof"):
			var rain_layers:int=yard.rain.layers
			var impact_layers:int=yard.impact.layers
			yard.rain.layers=0
			yard.impact.layers=0
			await t.face(Vector3(14.14,0.,-2.21),Vector3(14.15,.66,-4.18))
			yard.foliage.set_shader_parameter("wind_motion",0.)
			await t.settle(12)
			await t.shot("courtyard-botanic-still")
			yard.foliage.set_shader_parameter("wind_motion",1.)
			for phase in [1.4,3.25,5.6]:
				yard.foliage.set_shader_parameter("wind_test_phase",phase)
				await t.settle(12)
				await t.shot("courtyard-botanic-gust-"+str(phase))
			yard.foliage.set_shader_parameter("wind_test_phase",-1.)
			yard.rain.layers=rain_layers
			yard.impact.layers=impact_layers
			await t.face(Vector3(11.70,0.,-1.41),Vector3(17.8,.92,-2.07))
		if OS.get_cmdline_user_args().has("--courtyard-wind-proof"):
			await t.face(Vector3(14.15,0.,.03),Vector3(15.70,1.90,1.14))
			var rain_layers:int=yard.rain.layers
			var impact_layers:int=yard.impact.layers
			# Keep gust strength; remove flying/splash pixels from the paired foliage evidence.
			yard.rain.layers=0
			yard.impact.layers=0
			yard.foliage.set_shader_parameter("wind_test_phase",5.8)
			yard.foliage.set_shader_parameter("wind_motion",0.)
			await t.settle(12)
			await t.shot("courtyard-wind-off")
			yard.foliage.set_shader_parameter("wind_motion",1.)
			await t.settle(12)
			await t.shot("courtyard-wind-on")
			yard.foliage.set_shader_parameter("wind_test_phase",-1.)
			for motion in [0.,1.,1.,0.]:
				yard.foliage.set_shader_parameter("wind_motion",motion)
				await t.measure_frames("courtyard_wind_off" if motion==0. else "courtyard_wind_on")
			yard.foliage.set_shader_parameter("wind_motion",1.)
			yard.rain.layers=rain_layers
			yard.impact.layers=impact_layers
			await t.face(Vector3(11.70,0.,-1.41),Vector3(17.8,.92,-2.07))
		if OS.get_cmdline_user_args().has("--courtyard-detail-bench"):
			for enabled in [false,true,true,false]:
				yard.set_detail(enabled)
				await t.measure_frames("courtyard_detail_on" if enabled else "courtyard_detail_off")
			await t.face(Vector3(15.11,0.,-1.92),Vector3(16.44,.72,-3.13))
			yard.set_detail(false)
			await t.settle(12)
			await t.shot("courtyard-bench-before")
			yard.set_detail(true)
			await t.settle(12)
			await t.shot("courtyard-bench-after")
		t.check(yard.close_green.triangle_count<13500 and yard.close_green.get_child_count()==1,"close foliage stays one batched geometry draw")
		await t.face(Vector3(17.68,0.,-2.30),yard.MAILBOX)
	else:
		await t.face(g.player.position,yard.MAILBOX)
	t.check(g.action_id=="home_entry_mail","ordinary camera ray resolves mailbox hitbox")
	await controls.tap(KEY_E)
	await controls.wait_real(.46)
	t.check(yard.box_open and yard.mailbox_lid.rotation.z>1.2 and yard.postcard.visible,"E opens mailbox flap and exposes physical note")
	if DisplayServer.get_name()!="headless":
		await t.shot("courtyard-mail-open")
	await controls.tap(KEY_E)
	t.check(yard.state.received and not yard.postcard.visible,"second E collects the note and removes it from the tray")
	var memory:RefCounted=g.Memory.new()
	memory.restore()
	t.check(bool(memory.data.home.entry.received) and not memory.data.home.entry.has("open"),"isolated real save persists receipt, not the door swing")
	t.check(not g.home.d.house_log.is_empty() and str(g.home.d.house_log[0].entry).contains("明信片"),"mail is recorded in household ledger")
	await controls.tap(KEY_E)
	t.check(not yard.box_open,"E shuts the empty mailbox")
	await t.face(g.player.position,Vector3(20.8,1.3,-1.42))
	await walker.walk_to(t,g,controls,Vector3(17.8,0.,-.77))
	var escaped:bool=await walker.walk_to(t,g,controls,Vector3(20.2,0.,-.77))
	t.check(not escaped and g.player.position.x<19.34,"perimeter collision prevents entering the panorama")
	g.s.hour=3
	g.apply_hour()
	await controls.wait_real(.4)
	t.check(yard.lamp.visible and yard.ground.get_shader_parameter("daylight")<.18,"night uses a sheltered warm fixture and subdued stone")
	if DisplayServer.get_name()!="headless":
		var return_origin: Vector3=g.player.position
		await t.face(Vector3(12.90,0.,-1.44),Vector3(10.58,1.20,-1.42))
		await controls.wait_real(.25)
		await t.shot("courtyard-return-night-rain")
		await t.face(Vector3(11.64,0.,-1.45),Vector3(17.9,.92,-2.30))
		await t.shot("courtyard-rain-path")
		await t.face(return_origin,Vector3(17.3,1.59,-1.42))
	var returned:bool=await walker.along(t,g,controls,[Vector3(17.3,0.,-1.42),Vector3(15.,0.,-1.42),Vector3(12.5,0.,-1.42),yard.YARD_IN,yard.INSIDE_SAFE])
	t.check(returned and g.player.position.x<9.16,"ordinary WASD returns through the same threshold")
	if not returned:return
	await t.face(g.player.position,Vector3(9.58,1.10,-.817))
	await controls.tap(KEY_E)
	await controls.wait_real(.68)
	t.check(not yard.opened and absf(yard.turn)<.03,"the jamb remains usable from inside to close safely")
	t.check(not yard.shower_sound.playing and not yard.rain.visible and not yard.impact.visible,"returning indoors gates courtyard ambience and outside-only particle work")
