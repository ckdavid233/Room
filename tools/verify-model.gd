extends SceneTree

## Copy this script beside an imported Godot project's assets/room.glb. Invoke
## godot --headless --path <project> --script res://verify-model.gd.

func _initialize() -> void:
	call_deferred("verify")


func check(test: bool, message: String) -> bool:
	if not test:
		push_error(message)
		quit(1)
	return test


func verify() -> void:
	var model := load("res://assets/room.glb") as PackedScene
	if not check(model != null, "Room failed to import"): return
	var room := model.instantiate()
	root.add_child(room)
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/room_meta.json"))
	for category in meta.targets:
		for mesh_name in meta.targets[category]:
			if not check(room.find_child(mesh_name, true, false) is MeshInstance3D, "Lost mesh " + mesh_name): return
	var player := room.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	for clip in ["bed", "chair", "blinds"]:
		if not check(player.has_animation(clip), "Lost animation " + clip): return
		if not check(absf(player.get_animation(clip).length - 1.0) < 0.001, "Incorrect clip duration " + clip): return
	var blend_meshes: Array[MeshInstance3D] = []
	for node in room.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.get_blend_shape_count():
			blend_meshes.append(mesh_instance)
	if not check(blend_meshes.size() == 8, "Missing bedding blend shapes"): return
	player.play("bed")
	for t in [0.0, 0.4, 1.0]:
		player.seek(t, true)
		for target in blend_meshes:
			if not check(absf(target.get_blend_shape_value(0) - t) < 0.015, "Invalid fabric weight"): return
	for key in ["chair", "blinds"]:
		player.play(key)
		player.seek(0.0, true)
		var original: Dictionary = {}
		for mesh_name in meta.targets[key]:
			var target := room.find_child(mesh_name, true, false) as MeshInstance3D
			original[mesh_name] = target.global_transform
		player.seek(1.0, true)
		var changed := 0
		for mesh_name in meta.targets[key]:
			var target := room.find_child(mesh_name, true, false) as MeshInstance3D
			if not target.global_transform.is_equal_approx(original[mesh_name]):
				changed += 1
		if not check(changed > 0, "Static actuator " + key): return
	var material_count := 0
	var textured_meshes := 0
	for node in room.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		for surface in mesh_instance.mesh.get_surface_count():
			var mat: Material = mesh_instance.get_active_material(surface)
			if mat != null: material_count += 1
			if mat is BaseMaterial3D and mat.albedo_texture != null: textured_meshes += 1
	if not check(textured_meshes > 15, "Missing base colour textures"): return
	print("Verified room import, ", blend_meshes.size(), " animated cloth surfaces, 2 actuators, ",
		material_count, " material slots and ", textured_meshes, " textured surfaces.")
	quit()
