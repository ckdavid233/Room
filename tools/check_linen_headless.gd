extends SceneTree
## Headless control/regression runner; use -- --qa --study to isolate saves and
## leave the ordinary diagnostic runner idle.
var room
var passed:=true

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	if not OS.get_cmdline_user_args().has("--qa") or not OS.get_cmdline_user_args().has("--study") or OS.get_environment("AFTERLIGHT_QA_DIR").is_empty():
		push_error("Set AFTERLIGHT_QA_DIR to a dedicated test path and use -- --qa --study")
		quit(2)
		return
	room=load("res://room.tscn").instantiate()
	root.add_child(room)
	for i in 900:
		if room.ready_for_play:break
		await process_frame
	if not room.ready_for_play:
		push_error("Room did not complete startup")
		quit(2)
		return
	room.start_play()
	await settle(10)
	if not room.linen.ready_rig:
		push_error("No bedding rig")
		quit(2)
		return
	var checks=load("res://living_checks.gd").new()
	if OS.get_cmdline_user_args().has("--linen-full"):
		await checks.run(self,room)
	else:
		await checks.make_by_hand(self,room)
	print("LINEN HEADLESS ", "PASS" if passed else "FAIL")
	quit(0 if passed else 1)

func settle(n:int) -> void:
	for i in n:await physics_frame

func face(at:Vector3, look:Vector3) -> void:
	room.player.position=at
	room.camera.position=at+Vector3.UP*1.59
	room.camera.look_at(look)
	room.yaw=room.camera.rotation.y
	room.pitch=room.camera.rotation.x
	await physics_frame
	room.follow_player(.2)
	room.update_target()

func check(ok:bool,label:String) -> void:
	passed=passed and ok
	print("CHECK ", "PASS " if ok else "FAIL ",label)

func shot(_label:String) -> void:
	await process_frame
