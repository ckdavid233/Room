extends RefCounted

# All three scans use meters. The foliage outline is baked into its topology,
# so camera rays, shadow rays and the raster pass see the same leaf silhouettes.
const PLANT := preload("res://dressing/plant/plant.gltf")
const CHAIR := preload("res://dressing/chair/chair.gltf")
const BASKET := preload("res://dressing/basket/basket.gltf")

func place(room_model: Node3D, resource: PackedScene, label: String, at: Vector3, yaw: float, size: float) -> void:
	var item := resource.instantiate() as Node3D
	item.name = label
	room_model.add_child(item)
	item.position = at
	item.rotation.y = deg_to_rad(yaw)
	item.scale = Vector3.ONE * size

func setup(room_model: Node3D) -> Array[Dictionary]:
	place(room_model, PLANT, "WindowPlant", Vector3(-2.66, .001, .28), 17.0, 1.17)
	place(room_model, CHAIR, "ReadingChair", Vector3(.02, .004, 2.05), -145.0, .91)
	place(room_model, BASKET, "BedsideBasket", Vector3(.33, .002, -2.22), -23.0, 1.24)

	# Tire-sized pottery and the basket have rigid sides. The plant's flexible
	# blades remain passable. Individual backrest and seat boxes preserve the
	# sloping profile when placing objects on the reading chair.
	return [
		{"x": -2.66, "z": .28, "w": .535, "d": .535, "bottom": .002, "top": .398},
		{"x": .022, "z": 2.011, "w": .74, "d": .72, "bottom": .005, "top": .275,"action":"lounge"},
		{"x": -.021, "z": 1.991, "w": 1.00, "d": .91, "bottom": .275, "top": .66,"action":"lounge"},
		{"x": .21, "z": 2.341, "w": .65, "d": .55, "bottom": .66, "top": 1.068,"action":"lounge"},
		{"x": .328, "z": -2.223, "w": .258, "d": .258, "bottom": .002, "top": .249},
		{"x": .528, "z": -2.176, "w": .175, "d": .259, "bottom": .002, "top": .236},
	]
