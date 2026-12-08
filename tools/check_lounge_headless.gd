extends SceneTree

class StubHouse extends RefCounted:
	var nodes:Dictionary={}
	func item(key:String) -> MeshInstance3D:return nodes[key]

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var model=preload("res://home/house.glb").instantiate()
	root.add_child(model)
	var home=StubHouse.new()
	for m:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):home.nodes[str(m.name)]=m
	var finishes=preload("res://home/finishes.gd").new()
	finishes.setup(model)
	var txt=preload("res://home/settee-textiles.glb").instantiate()
	root.add_child(txt)
	var sofa=preload("res://home/scans/settee.glb").instantiate()
	root.add_child(sofa)
	var bay=preload("res://home/living_window_finish.gd").new()
	root.add_child(bay)
	bay.setup(home,txt,sofa)
	var errors:Array[String]=[]
	if not bay.floor_finish or bay.floor_finish.roughness_texture!=bay.MATTE:errors.append("matte floor bound")
	if not finishes.materials.has("Oak") or finishes.materials.Oak.roughness_texture==bay.MATTE:errors.append("stock shared Oak unchanged")
	if not bay.timber_finish or not bay.stone_finish:errors.append("furniture-local surfaces")
	if bay.textile_count<3:errors.append("linen surfaces")
	if not bay.leather_finish or bay.leather_finish.metallic!=0. or not bay.leather_finish.normal_texture:errors.append("dielectric scan finish retains its normal")
	if not bay.hems or bay.hems.mesh.get_surface_count()!=1 or absf(bay.hems.get_aabb().size.x-2.99)>.04:errors.append("one existing rug envelope")
	print("LOUNGE HEADLESS ", "PASS" if errors.is_empty() else errors," linen=",bay.textile_count)
	root.remove_child(model);model.free()
	root.remove_child(txt);txt.free()
	root.remove_child(sofa);sofa.free()
	root.remove_child(bay);bay.free()
	quit(0 if errors.is_empty() else 1)
