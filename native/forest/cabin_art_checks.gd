extends RefCounted
## Repeatable from rush path and shoulder-height near the door, using the actual player camera.
func capture(t,room,visit) -> void:
	var before:=OS.get_cmdline_user_args().has("--cabin-art-before") or OS.get_environment("AFTERLIGHT_CABIN_BEFORE")=="1"
	var tag:="before" if before else "after"
	if not before:
		var architecture:Node3D=visit.scene.get_node_or_null("CabinArchitecture")
		t.check(is_instance_valid(architecture) and architecture.get_child_count()==4,"cabin draws four batched materials: timber, stone, roof and glass")
		t.check(is_instance_valid(architecture) and is_instance_valid(architecture.get_node_or_null("WindowGlass")) and architecture.get_node("WindowGlass").material_override.shader!=null,"thin glazing has a real open view rather than opaque painted windows")
		if is_instance_valid(architecture):
			var timber:MeshInstance3D=architecture.get_node_or_null("TimberShell")
			t.check(timber!=null and timber.material_override.albedo_texture!=null and timber.material_override.normal_enabled,"modelled metre-scale timber uses the existing CC0 photographic colour and normal")
			if timber!=null:
				var faces:PackedVector3Array=timber.mesh.get_faces()
				t.check(not solid_front(faces,Vector3(6.32,1.52,-1.25)) and not solid_front(faces,Vector3(4.49,1.87,-1.25)),"architectural mesh has actual door and window apertures")
				t.check(solid_front(faces,Vector3(5.41,1.94,-1.25)) and solid_front(faces,Vector3(6.32,2.69,-1.25)),"solid siding and lintel are retained beyond cutouts")
	if DisplayServer.get_name()=="headless":
		return
	for sample in [
		["approach",Vector3(57.06,0.,2.25),Vector3(60.77,2.35,-2.44)],
		["porch",Vector3(62.47,0.,1.23),Vector3(61.04,2.16,-2.03)],
		["west",Vector3(55.33,0.,-.38),Vector3(60.33,2.29,-3.22)]
	]:
		var from:Vector3=sample[1]
		from.y=visit.scene.terrain_y(from.x-visit.scene.ORIGIN.x,from.z)+.037
		await t.face(from,sample[2])
		await t.settle(16)
		await t.shot("forest-cabin-%s-%s"%[tag,sample[0]])
func solid_front(faces:PackedVector3Array,start:Vector3) -> bool:
	for i in range(0,faces.size(),3):
		var hit:Variant=Geometry3D.ray_intersects_triangle(start,Vector3.FORWARD,faces[i],faces[i+1],faces[i+2])
		if hit!=null and hit.z>-1.90:
			return true
	return false