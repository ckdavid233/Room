extends SceneTree
## tools/check_creek_wade.gd -- run with --path native --script absolute-file
## and -- --qa. Always point AFTERLIGHT_QA_DIR at an empty scratch directory.
const ENTRY:=Vector3(16.78,.02,-.76)
func _initialize() -> void:call_deferred("go")
func key(room,code:int) -> void:
	var e:=InputEventKey.new()
	e.physical_keycode=code
	e.pressed=true
	room._unhandled_input(e)
func hold(on:bool) -> void:
	var e:=InputEventKey.new()
	e.physical_keycode=KEY_W
	e.pressed=on
	Input.parse_input_event(e)
func go() -> void:
	if OS.get_environment("AFTERLIGHT_QA_DIR").is_empty() or not "--qa" in OS.get_cmdline_user_args():
		quit(4);return
	var g=load("res://room.tscn").instantiate()
	root.add_child(g)
	for i in 1300:
		if g.ready_for_play:break
		await process_frame
	if not g.ready_for_play:quit(2);return
	var t=load("res://diagnostics.gd").new()
	g.add_child(t)
	t.room=g
	t.target_dir=OS.get_environment("AFTERLIGHT_QA_DIR")
	await load("res://forest/creek_wade_checks.gd").new().run(t,g)
	print("WADE RESULT ", "PASS" if t.failed.is_empty() else t.failed)
	var status:=0 if t.failed.is_empty() else 1
	g.queue_free()
	for i in 8:await process_frame
	quit(status)
