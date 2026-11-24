extends SceneTree

# Extract the actual runtime triangle soup. Keep animated furniture and portable
# props out of the static accessibility bake so their shadows remain movable.
func _initialize() -> void:call_deferred("run")

func run() -> void:
	var room=load("res://room.tscn").instantiate()
	root.add_child(room)
	while not room.ready_for_play:await process_frame
	var output:=FileAccess.open(OS.get_environment("AFTERLIGHT_OCCLUDERS"),FileAccess.WRITE)
	var triangles:=0
	var seat=room.room_model.find_child("TuftedLeatherChair",true,false)
	for n in room.find_children("*","MeshInstance3D",true,false):
		if not n.is_visible_in_tree() or not n.mesh:continue
		if seat and (n==seat or seat.is_ancestor_of(n)):continue
		if n.name in room.meta.targets.chair or n.name in room.meta.targets.blinds:continue
		var body=n.get_parent()
		if body is RigidBody3D:continue
		var vertices:PackedVector3Array=n.global_transform*n.mesh.get_faces()
		output.store_buffer(vertices.to_byte_array())
		triangles+=vertices.size()/3
	output.close()
	print("Static room triangles: ",triangles)
	quit()

