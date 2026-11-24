extends RefCounted
## Replaces the workstation's display meshes without replacing its animated
## chair anchor, desk collider, monitor material or screen input plane.

const CHAIR := preload("res://desk_details/dining_chair_02.glb")
const CINE_CAMERA := preload("res://desk_details/vintage_video_camera.glb")
const OPEN_NOTEBOOK := preload("res://desk_details/binder_notebook.glb")
const PRINT := preload("res://desk_details/park_contact_sheet.jpg")
const TIMBER := preload("res://desk_details/table_albedo.jpg")
const TIMBER_NORMAL := preload("res://desk_details/table_normal.jpg")
const TIMBER_ROUGHNESS := preload("res://desk_details/table_roughness.jpg")
const PAD_LEATHER := preload("res://desk_details/desk_pad.jpg")
const PAD_GRAIN := preload("res://desk_details/desk_pad_normal.jpg")


func setup(room_model: Node3D, meta: Dictionary) -> void:
	var desk := _labeled(room_model, meta, "工作区")
	var chair_anchor := _labeled(room_model, meta, "层压木工作椅")
	if not desk or not chair_anchor or desk.has_node("ScannedDeskDetails"):
		return

	# Existing AnimationPlayer tracks address this parent, and gameplay moves
	# its matching body. Only hide the old renderables underneath that parent.
	for node_id: String in meta.targets.chair:
		var old_chair_piece := room_model.find_child(node_id, true, false) as MeshInstance3D
		if old_chair_piece:
			old_chair_piece.hide()
	_place(chair_anchor, CHAIR, "TuftedLeatherChair", Vector3(0, -0.0011, -0.037),
		PI - 0.17, Vector3(1.02, 0.92, 0.90))

	for label: String in ["珐琅阅读灯", "THE FIELD", "Light Studies"]:
		var old_prop := _labeled(room_model, meta, label)
		if old_prop:
			old_prop.hide()
	var details := Node3D.new()
	details.name = "ScannedDeskDetails"
	desk.add_child(details)
	# The source lamp's y=0 plane sits between the jaws of its desk clamp.
	# Its elbow now extends into the free space beside the right desk edge.
	var mount:=Node3D.new()
	mount.name="BalancedTaskLamp"
	details.add_child(mount)
	mount.position=Vector3(0.946,0.771,-0.207)
	mount.rotation.y=PI*.5+.12
	mount.scale=Vector3.ONE*.86
	_place(details, CINE_CAMERA, "CineCamera", Vector3(-0.682, 0.7772, -0.115),
		0.76, Vector3.ONE * 1.14)
	_place(details, OPEN_NOTEBOOK, "FieldNotebook", Vector3(-0.674, 0.777, 0.10),
		0.10, Vector3.ONE)
	_contact_print(details)

	var wood := StandardMaterial3D.new()
	wood.albedo_texture = TIMBER
	wood.normal_enabled = true
	wood.normal_texture = TIMBER_NORMAL
	wood.normal_scale = 0.35
	wood.roughness_texture = TIMBER_ROUGHNESS
	wood.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	wood.roughness = 0.83
	wood.clearcoat_enabled = true
	wood.clearcoat = 0.14
	wood.clearcoat_roughness = 0.62
	# Meter-space UVs carry the same timber grain from the top over the front
	# edge without stretching an entire board across its 58 mm thickness.
	wood.uv1_triplanar = true
	wood.uv1_triplanar_sharpness = 24.0
	wood.uv1_scale = Vector3(0.52, 0.52, 0.57)
	wood.uv1_offset = Vector3(0.48, 0.23, 0.51)
	for label: String in ["实木桌面", "屉面"]:
		var panel := _labeled(room_model, meta, label) as MeshInstance3D
		if panel:
			panel.material_override = wood
	var pad := _labeled(room_model, meta, "皮革桌垫") as MeshInstance3D
	if pad:
		var leather := StandardMaterial3D.new()
		leather.albedo_texture = PAD_LEATHER
		leather.normal_enabled = true
		leather.normal_texture = PAD_GRAIN
		leather.normal_scale = 0.32
		leather.roughness = 0.79
		pad.material_override = leather


func _labeled(model: Node3D, meta: Dictionary, label: String) -> Node3D:
	for node_id: String in meta.labels:
		if meta.labels[node_id] == label:
			return model.find_child(node_id, true, false) as Node3D
	return null


func _place(parent: Node3D, source: PackedScene, title: String, at: Vector3,
		yaw: float, proportions: Vector3) -> Node3D:
	var prop := source.instantiate() as Node3D
	prop.name = title
	parent.add_child(prop)
	prop.position = at
	prop.rotation.y = yaw
	prop.scale = proportions
	return prop


func _contact_print(parent: Node3D) -> void:
	var paper := MeshInstance3D.new()
	paper.name = "ParkWalkContactProof"
	parent.add_child(paper)
	# The proof lies just under the corner of the open notebook. Bend its
	# exposed lower corner up a few millimeters as a handled fiber print would.
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(0.201, 0.139)
	mesh.subdivide_width = 10
	mesh.subdivide_depth = 8
	var arrays := mesh.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in range(vertices.size()):
		var vertex := vertices[i]
		var corner := smoothstep(0.043, 0.102, vertex.x) * smoothstep(0.012, 0.070, vertex.z)
		vertex.y += corner * corner * 0.004
		vertices[i] = vertex
	arrays[Mesh.ARRAY_VERTEX] = vertices
	var bent := ArrayMesh.new()
	bent.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var stock := StandardMaterial3D.new()
	stock.albedo_texture = PRINT
	stock.roughness = 0.56
	stock.cull_mode = BaseMaterial3D.CULL_DISABLED
	paper.mesh = bent
	paper.material_override = stock
	paper.position = Vector3(-0.566, 0.7758, 0.291)
	paper.rotation.y = -0.13
