extends SceneTree
## Common wrapper for source tree and verified extracted comparisons. Exported
## EXEs should use their built-in --qa --forest-benchmark flag instead.
var failed:=0
func _initialize() -> void:run.call_deferred()
func check(ok:bool,label:String) -> void:
	print("CHECK ","PASS " if ok else "FAIL ",label)
	if not ok:failed+=1
func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if not args.has("--qa") or not args.has("--study") or OS.get_environment("AFTERLIGHT_QA_DIR").is_empty():
		quit(1)
		return
	var module:Script
	for arg in args:
		if arg.begins_with("--forest-module="):module=load(arg.trim_prefix("--forest-module="))
	if not module:module=load("res://forest/forest_benchmark.gd")
	if not module or change_scene_to_file("res://room.tscn")!=OK:
		quit(1)
		return
	var ready:=Time.get_ticks_msec()+30000
	while (not current_scene or not current_scene.ready_for_play) and Time.get_ticks_msec()<ready:await process_frame
	if not current_scene or not current_scene.ready_for_play:
		quit(1)
		return
	await module.new().run(self,current_scene)
	print("QA RESULT ", "PASS" if failed==0 else "FAIL")
	quit(0 if failed==0 else 1)
