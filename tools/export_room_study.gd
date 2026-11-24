extends SceneTree
## Export the actual assembled native scene for a static Blender lighting study.
## This utility is run with --headless -- --qa --study and a scratch QA directory.
var room
var stage:=Node3D.new()
var parts:=0
var batches:=0
var mat_cache:Dictionary={}
var parents:Dictionary={}
var fallback:=StandardMaterial3D.new()

func _initialize() -> void:
	build.call_deferred()

func group(n:Node) -> Node3D:
	var parent:=n
	while parent.get_parent()!=room and parent.get_parent()!=null:parent=parent.get_parent()
	var key:=str(parent.name)
	if parent.get_script():key=parent.get_script().resource_path.get_basename().get_file()
	elif parent.scene_file_path!="":key=parent.scene_file_path.get_basename().get_file()
	if key.begins_with("@"):key="Room fittings"
	if not parents.has(key):
		var node:=Node3D.new()
		stage.add_child(node,true)
		node.name=key
		parents[key]=node
	return parents[key]

func matte(m:Material) -> Material:
	if not m:return fallback
	if mat_cache.has(m):return mat_cache[m]
	var mat:StandardMaterial3D
	if m is StandardMaterial3D:
		mat=m.duplicate()
		for k in ["albedo_texture","normal_texture","roughness_texture","metallic_texture","emission_texture","ao_texture"]:
			if mat.get(k) is ViewportTexture:mat.set(k,null)
	else:
		mat=StandardMaterial3D.new()
		mat.albedo_color=Color("#7c867d")
		mat.roughness=.65
	mat_cache[m]=mat
	return mat

func see(n:Node) -> void:
	if n is Viewport or (n is Node3D and not n.is_visible_in_tree()):return
	if n is MeshInstance3D and n.mesh and n.get_world_3d()==room.get_world_3d():
		var candidate:=n as MeshInstance3D
		var obj:=MeshInstance3D.new()
		obj.mesh=candidate.mesh
		obj.name=n.name if not str(n.name).begins_with("@") else "Fitting"
		for i in obj.mesh.get_surface_count():
			var m:=matte(candidate.get_active_material(i))
			if candidate==room.screen:
				m=StandardMaterial3D.new()
				m.albedo_color=Color("#172322")
				m.roughness=.27
			obj.set_surface_override_material(i,m)
		group(n).add_child(obj,true)
		obj.transform=n.global_transform
		if obj.mesh is ArrayMesh:
			for j in obj.mesh.get_blend_shape_count():obj.set_blend_shape_value(j,candidate.get_blend_shape_value(j))
		parts+=1
	elif n is MultiMeshInstance3D and n.multimesh and n.multimesh.mesh:
		var batch:MultiMesh=n.multimesh
		var count:=batch.visible_instance_count if batch.visible_instance_count>=0 else batch.instance_count
		if count<=0:return
		var container:=Node3D.new()
		container.name=n.name if not str(n.name).begins_with("@") else "Instanced detail"
		group(n).add_child(container,true)
		container.transform=n.global_transform
		for i in count:
			var child:=MeshInstance3D.new()
			child.mesh=batch.mesh
			if n.material_override:child.material_override=matte(n.material_override)
			container.add_child(child,true)
			child.transform=batch.get_instance_transform(i)
		batches+=1
	for child in n.get_children():see(child)

func build() -> void:
	room=load("res://room.tscn").instantiate()
	root.add_child(room)
	for i in 6:await process_frame
	root.add_child(stage)
	stage.name="Afterlight Room 07"
	for child in room.get_children():see(child)
	var camera:=Camera3D.new()
	camera.name="Afternoon interior"
	stage.add_child(camera)
	camera.transform=room.camera.global_transform
	camera.fov=room.camera.fov
	var sun:=DirectionalLight3D.new()
	sun.name="Courtyard sun"
	sun.light_color=room.sun.light_color
	sun.light_energy=room.sun.light_energy
	stage.add_child(sun)
	sun.transform=room.sun.global_transform
	var doc:=GLTFDocument.new()
	var state:=GLTFState.new()
	var err:=doc.append_from_scene(stage,state)
	if err==OK:err=doc.write_to_filesystem(state,OS.get_environment("AFTERLIGHT_STUDY_GLB"))
	print("STUDY export ",err," meshes ",parts," instanced groups ",batches," materials ",mat_cache.size())
	quit(0 if err==OK else 1)
