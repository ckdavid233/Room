extends SceneTree
## Fast deterministic physics checks; no GPU, scene export or user save changes.
const DIY=preload("res://home/diy_corner.gd")
class SaveStub extends RefCounted:
	var saves:=0
	func store() -> bool:
		saves+=1
		return true
class GameStub extends Node3D:
	var s:Dictionary={"home":{}}
	var state=SaveStub.new()
	var mode:="play"
var failures:=0
func _initialize() -> void:run.call_deferred()
func check(value:bool,message:String) -> void:
	print(("PASS " if value else "FAIL ")+message)
	if not value:failures+=1
func solid(parent:Node3D,at:Vector3,size:Vector3) -> StaticBody3D:
	var body:=StaticBody3D.new()
	parent.add_child(body)
	body.position=at
	var col:=CollisionShape3D.new()
	var shape:=BoxShape3D.new()
	shape.size=size
	col.shape=shape
	body.add_child(col)
	return body
func run() -> void:
	var game:=GameStub.new()
	root.add_child(game)
	var table:=solid(game,Vector3(6.75,.344,1.20),Vector3(.83,.079,1.27))
	var diy:=DIY.new()
	game.add_child(diy)
	diy.setup(game)
	await physics_frame
	await physics_frame
	check(diy.placement_reason(0,Vector2(6.54,.73),0)=="","table supports volume without false collision")
	check(diy.placement_reason(0,Vector2(6.38,.90),0)!="","full footprint prevents edge overhang")
	check(diy.placement_reason(1,Vector2(6.1,2.9),0)!="","floor and doorway placements rejected")
	check(DIY.footprint(2,Vector2.ZERO,1).size.is_equal_approx(Vector2(.20,.30)),"90 degree rotation swaps occupied dimensions")
	check(diy.placement_reason(0,Vector2(6.68,1.45),0)!="","authored books remain occupied volume")
	var obstacle:=solid(game,Vector3(6.54,.55,.73),Vector3(.1,.3,.1))
	await physics_frame
	await physics_frame
	check(diy.placement_reason(0,Vector2(6.54,.73),0)!="","3D shape query detects existing solid furniture")
	obstacle.free()
	await physics_frame
	check(diy.confirm(),"valid placement commits")
	check(diy.bodies.size()==1 and diy.bodies[0].get_child(0) is CollisionShape3D,"placed object has actual solid collision")
	check(not diy.confirm(),"overlapping second item rejected before physics sync")
	check(game.s.home.diy_corner.size()==1 and game.state.saves==1,"commit persists bounded records")
	var saved:Array=game.s.home.diy_corner.duplicate(true)
	check(diy.undo() and diy.entries.is_empty(),"undo removes created geometry and record")
	check(game.s.home.diy_corner.is_empty(),"undo persisted")
	check(is_instance_valid(table) and table.collision_layer!=0,"original house collision untouched")
	diy.free()
	game.s.home.diy_corner=saved+[{"kind":99,"x":6.6,"z":.9,"turn":0},{"kind":0,"x":999,"z":999,"turn":0}]
	var restored:=DIY.new()
	game.add_child(restored)
	restored.setup(game)
	await physics_frame
	await physics_frame
	check(restored.entries.size()==1 and restored.bodies.size()==1,"reload restores valid placement and rejects invalid/outside records")
	check(not DIY._record_ok({"kind":"run code"}),"untrusted save data never executed")
	print("DIY CHECKS COMPLETE failures=",failures)
	quit(1 if failures else 0)
