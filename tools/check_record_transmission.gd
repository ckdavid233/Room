extends SceneTree
## Prefer the identical packaged QA runner: --headless -- --qa --record-transmission-check.
## This standalone script is retained for local callers of the original smoke.
const Checks=preload("res://audio/record_transmission_checks.gd")
var failed:=0
func _initialize() -> void:call_deferred("run")
func check(ok:bool,label:String) -> void:
	print("RECORD AUDIO ", "PASS " if ok else "FAIL ",label)
	if not ok:failed+=1
func run() -> void:
	var flags:=OS.get_cmdline_user_args()
	if not flags.has("--qa") or not flags.has("--study") or OS.get_environment("AFTERLIGHT_QA_DIR").is_empty():
		print("Provide -- --qa --study and isolated AFTERLIGHT_QA_DIR.")
		quit(1)
		return
	if change_scene_to_file("res://room.tscn")!=OK:
		quit(1)
		return
	while not current_scene or not current_scene.ready_for_play:await process_frame
	await Checks.new().run(self,current_scene)
	print("RECORD AUDIO RESULT ", "PASS" if failed==0 else "FAIL")
	quit(0 if failed==0 else 1)
