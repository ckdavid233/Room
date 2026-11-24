extends RefCounted
const ASSET:=preload("res://boatyard/aoi-launch.glb")
const COMPONENTS:=["Deck","Cabin","Bridge","Canopy","Funnel","Mast"]
const FINISH:=["海松绿","铁锈红","群青蓝"]
const HULL:=[Color("#315f51"),Color("#954633"),Color("#354f78")]
const TOP:=[Color("#587e6d"),Color("#80483b"),Color("#4e6988")]
const PENNANT:=[Color("#dc923b"),Color("#f0bf62"),Color("#d57759")]

static func paint(model:Node3D,i:int) -> void:
	for title in ["Hull","Canopy","Mast","Bridge","Cabin"]:
		var part:=model.find_child(title,true,false) as MeshInstance3D
		if not part:continue
		for j in part.get_surface_override_material_count():
			var original:=part.mesh.surface_get_material(j) as StandardMaterial3D
			if not original:continue
			var tint:Color
			if original.resource_name.begins_with("AoiHullEnamel"):tint=HULL[i]
			elif original.resource_name.begins_with("AoiRoofTrim"):tint=TOP[i]
			elif original.resource_name.begins_with("AoiPennant"):tint=PENNANT[i]
			else:continue
			var mat:=part.get_surface_override_material(j) as StandardMaterial3D
			if not mat:
				mat=original.duplicate()
				part.set_surface_override_material(j,mat)
			mat.albedo_color=tint

static func launch(i:int) -> Node3D:
	var model:Node3D=ASSET.instantiate()
	for part in model.find_children("*","MeshInstance3D",true,false):
		if str(part.name)!="Hull" and str(part.name) not in COMPONENTS:part.hide()
	paint(model,i)
	model.scale=Vector3.ONE*6.06
	model.rotation.y=-PI*.5
	model.position.y=-.156
	return model
