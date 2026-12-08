extends Node
## A private raster scenario reuses the room's mesh, material, light and skin
## RIDs. It never mixes raster and RT render buffers within the primary world.
var main
var source_world:World3D
var target_world:World3D
var omit:=0
var rows:Dictionary={}

func setup(game,scenario:World3D,excluded:int) -> void:
	main=game
	source_world=game.get_world_3d()
	target_world=scenario
	omit=excluded
	for node in game.find_children("*","VisualInstance3D",true,false):register(node)
	get_tree().node_added.connect(watch)
	get_tree().node_removed.connect(unwatch)

func watch(n:Node) -> void:
	if n is VisualInstance3D:register.call_deferred(n.get_instance_id())

func register(value:Variant) -> void:
	var n:Node=instance_from_id(value) if value is int else value
	if not is_instance_valid(n) or not n.is_inside_tree() or not n is VisualInstance3D:return
	var source:=n as VisualInstance3D
	if source.get_world_3d()!=source_world or not main.is_ancestor_of(source) or source.layers&omit:return
	if not (source is MeshInstance3D or source is MultiMeshInstance3D or source is Light3D):return
	var id:=n.get_instance_id()
	if rows.has(id) or not source.get_base().is_valid():return
	var handle:=RenderingServer.instance_create2(source.get_base(),target_world.scenario)
	var row:={"node":source,"rid":handle,"base":source.get_base(),"pose":source.global_transform,"visible":source.is_visible_in_tree(),"material":null,"skin":RID(),"blends":PackedFloat32Array()}
	RenderingServer.instance_set_transform(handle,source.global_transform)
	RenderingServer.instance_set_visible(handle,row.visible)
	RenderingServer.instance_set_layer_mask(handle,source.layers)
	if source is GeometryInstance3D:
		var geo:=source as GeometryInstance3D
		RenderingServer.instance_geometry_set_cast_shadows_setting(handle,geo.cast_shadow as int)
		if geo.material_override:
			row.material=geo.material_override
			RenderingServer.instance_geometry_set_material_override(handle,geo.material_override.get_rid())
	if source is MeshInstance3D:
		var mesh:=source as MeshInstance3D
		for i in mesh.get_surface_override_material_count():
			var mat:=mesh.get_surface_override_material(i)
			if mat:RenderingServer.instance_set_surface_override_material(handle,i,mat.get_rid())
		row.blends.resize(mesh.get_blend_shape_count())
		row.blends.fill(-8.)
	rows[id]=row

func sync() -> void:
	for id in rows:
		var row:Dictionary=rows[id]
		var n:VisualInstance3D=row.node
		var handle:RID=row.rid
		var show_:bool=n.is_visible_in_tree()
		if show_!=row.visible:
			row.visible=show_
			RenderingServer.instance_set_visible(handle,show_)
		if not show_:continue
		var pose:=n.global_transform
		if pose!=row.pose:
			row.pose=pose
			RenderingServer.instance_set_transform(handle,pose)
		if n is GeometryInstance3D:
			var mat:Material=n.material_override
			if mat!=row.material:
				row.material=mat
				RenderingServer.instance_geometry_set_material_override(handle,mat.get_rid() if mat else RID())
		if n is MeshInstance3D:
			var mesh:=n as MeshInstance3D
			if mesh.get_base()!=row.base:
				row.base=mesh.get_base()
				RenderingServer.instance_set_base(handle,row.base)
				row.blends.resize(mesh.get_blend_shape_count())
				row.blends.fill(-8.)
			var ref:=mesh.get_skin_reference()
			var skin:=ref.get_skeleton() if ref else RID()
			if skin!=row.skin:
				row.skin=skin
				RenderingServer.instance_attach_skeleton(handle,skin)
			for i in row.blends.size():
				var weight:=mesh.get_blend_shape_value(i)
				if absf(weight-float(row.blends[i]))>.001:
					row.blends[i]=weight
					RenderingServer.instance_set_blend_shape_weight(handle,i,weight)

func unwatch(n:Node) -> void:
	var id:=n.get_instance_id()
	if not rows.has(id):return
	RenderingServer.free_rid(rows[id].rid)
	rows.erase(id)

func _exit_tree() -> void:
	for row:Dictionary in rows.values():RenderingServer.free_rid(row.rid)
	rows.clear()
