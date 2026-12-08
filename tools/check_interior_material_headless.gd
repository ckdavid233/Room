extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var errors:Array[String]=[]
	var seen:=[]
	for baseline in [true,false]:
		OS.set_environment("AFTERLIGHT_INTERIOR_MATERIAL_BEFORE","1" if baseline else "0")
		var model=preload("res://home/house.glb").instantiate()
		root.add_child(model)
		var h=preload("res://home/finishes.gd").new()
		h.setup(model)
		var room_model=preload("res://assets/room.glb").instantiate()
		root.add_child(room_model)
		var bed=preload("res://interior_finish.gd").new()
		root.add_child(bed)
		var meta_=JSON.parse_string(FileAccess.get_file_as_string("res://assets/room_meta.json"))
		bed.setup(room_model,meta_)
		var oak:StandardMaterial3D=bed.bedroom_oak
		if not oak or not oak.ao_texture or not oak.ao_on_uv2:errors.append("bedroom AO")
		if (baseline and h.kitchen_overrides!=0) or (not baseline and h.kitchen_overrides<10):
			errors.append("kitchen locality")
		if not baseline:
			var k:Dictionary=h.kitchen_finishes
			if not k.has("Marble") or not k.has("Terrazzo") or not k.has("Brushed") or not k.has("Glaze0"):
				errors.append("kitchen material separation")
			if h.materials.Terrazzo.roughness==k.Terrazzo.roughness or h.materials.Marble.roughness_texture==null:
				errors.append("source surfaces not cloned")
			if absf(oak.normal_scale-.24)>.01 or bed.walnut.clearcoat>.08:errors.append("bedroom varnish response")
		seen.append({"baseline":baseline,"overrides":h.kitchen_overrides,"roughness":oak.roughness_texture.resource_path})
		for n in [bed,room_model,model]:
			root.remove_child(n)
			n.free()
	OS.unset_environment("AFTERLIGHT_INTERIOR_MATERIAL_BEFORE")
	print("INDOOR MATERIAL HEADLESS ", "PASS" if errors.is_empty() else errors, " ",seen)
	quit(0 if errors.is_empty() else 1)
