extends RefCounted

func run(t, room) -> void:
	room.start_play()
	var model: Node3D = room.canopy.courtyard
	print("QA EXTERIOR tris=",model.triangle_count)
	t.check(model.get_child_count() == 3 and model.triangle_count < 3000,"three bounded static courtyard batches")
	for batch in model.get_children():
		t.check(batch.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and batch.gi_mode == GeometryInstance3D.GI_MODE_DISABLED and batch.mesh.get_surface_count() == 1 and batch.mesh.get_aabb().size.length() > 2.,"one architecture surface per sector, no shadow/RTGI: "+str(batch.name))
		var leaves: MeshInstance3D = batch.get_node("Foliage")
		t.check(leaves.mesh.get_surface_count()==1 and leaves.material_override.get_shader_parameter("atlas")!=null and leaves.material_override.get_shader_parameter("foliage") and leaves.gi_mode==GeometryInstance3D.GI_MODE_DISABLED,"one cutout foliage surface per sector: "+str(batch.name))
	if DisplayServer.get_name()=="headless":
		return
	room.quiet_walk=true
	room.s.hour=2
	room.apply_hour()
	await t.settle(24)
	var poses := [
		["bedroom",Vector3(-2.11,0.,-.19),Vector3(-8.7,.50,-.36)],
		["lounge",Vector3(4.93,0.,2.63),Vector3(5.69,-.91,9.83)],
		["loggia",Vector3(6.94,0.,4.17),Vector3(7.73,-1.30,10.23)],
		["kitchen",Vector3(6.03,0.,-4.45),Vector3(6.11,.98,-9.6)]
	]
	for p in poses:
		if p[0]=="loggia":
			var input_walk=preload("res://home/home_checks.gd").new()
			input_walk.t=t;input_walk.room=room;input_walk.home=room.home
			await t.face(Vector3(6.33,0.,2.47),Vector3(6.33,1.14,3.166))
			await input_walk.tap(KEY_E)
			await input_walk.wait_real(.8)
			var herb_walk=preload("res://home/herb_care_checks.gd").new()
			t.check(room.home.d.balcony and await herb_walk.walk_to(t,room,input_walk,Vector3(6.34,0.,3.91)),"ordinary E and WASD reach the new outdoor framing")
		await t.face(p[1],p[2])
		model.hide()
		await t.settle(15)
		await t.shot("exterior-"+p[0]+"-before")
		model.show()
		await t.settle(15)
		await t.shot("exterior-"+p[0]+"-after")
		if p[0]=="loggia":
			for scene_on in [false,true,true,false]:
				model.visible=scene_on
				await t.measure_frames("courtyard_geometry_on" if scene_on else "courtyard_geometry_off")
			model.show()

	room.s.hour=3
	room.apply_hour()
	await t.face(poses[2][1],poses[2][2])
	await t.settle(24)
	await t.shot("exterior-loggia-after-dark")
