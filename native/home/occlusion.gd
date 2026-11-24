extends Node3D
## Conservative inner hulls: leave the reveals, windows and gaps under furniture open.
func slab(at:Vector3,dims:Vector3) -> void:
	var hull:=BoxOccluder3D.new()
	hull.size=dims
	var obj:=OccluderInstance3D.new()
	obj.occluder=hull
	add_child(obj)
	obj.position=at
func setup() -> void:
	for span in [Vector2(-5.54,-4.24),Vector2(-3.20,-1.76),Vector2(-.53,3.13)]:
		slab(Vector3(3.26,1.49,(span.x+span.y)*.5),Vector3(.07,2.98,span.y-span.x))
	slab(Vector3(3.26,2.66,-1.14),Vector3(.066,.73,1.14))
	slab(Vector3(3.26,2.64,-3.72),Vector3(.066,.78,.97))
	slab(Vector3(0,1.49,-2.86),Vector3(6.35,2.98,.069))
	slab(Vector3(0,1.49,2.86),Vector3(6.35,2.98,.069))
	slab(Vector3(-3.26,.38,0),Vector3(.065,.74,5.56))
	slab(Vector3(6.42,3.06,-1.20),Vector3(6.20,.06,8.60))
	slab(Vector3(5.62,.50,-3.23),Vector3(2.06,.70,.72))
	slab(Vector3(5.24,.52,-5.26),Vector3(3.60,.63,.40))
	slab(Vector3(6.42,-.045,-1.18),Vector3(6.18,.044,8.61))
