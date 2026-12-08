extends SceneTree

var failed:=0

func check(ok:bool,label:String) -> void:
	print("WILDLIFE ", "PASS " if ok else "FAIL ",label)
	if not ok:failed+=1

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var w=preload("res://home/outside_wildlife.gd").new()
	root.add_child(w)
	w.setup(null)
	preload("res://home/outside_wildlife_checks.gd").new().fixture(self,w)
	w.queue_free()
	await process_frame
	print("WILDLIFE RESULT ", "PASS" if failed==0 else "FAIL")
	quit(0 if failed==0 else 1)
