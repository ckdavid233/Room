extends SceneTree
var room
var failures:=0
const TRAIL:=Vector3(16.78,.02,-.76)
func _initialize() -> void: run.call_deferred()
func check(ok:bool,label:String) -> void:
	print("FOREST PREFETCH ","PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func pass_time(seconds:float) -> void:
	await create_timer(seconds).timeout
func key(code:Key) -> void:
	var ev:=InputEventKey.new()
	ev.physical_keycode=code
	ev.pressed=true
	room._unhandled_input(ev)
func near_gate() -> void:
	var visit=room.forest_visit
	room.player.position=TRAIL
	room.player.velocity=Vector3.ZERO
	room.camera.position=TRAIL+Vector3.UP*1.59
	room.camera.look_at(visit.ENTRY)
	room.yaw=room.camera.rotation.y
	room.pitch=room.camera.rotation.x
	await physics_frame
	room.follow_player(.2)
	room.update_target()
func await_trail() -> void:
	var until:=Time.get_ticks_msec()+12000
	while room.forest_visit.loading and Time.get_ticks_msec()<until:await process_frame
func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if not args.has("--qa") or not args.has("--study") or OS.get_environment("AFTERLIGHT_QA_DIR").is_empty() or change_scene_to_file("res://room.tscn")!=OK:
		quit(1);return
	var until:=Time.get_ticks_msec()+10000
	while (not current_scene or not current_scene.ready_for_play) and Time.get_ticks_msec()<until:await process_frame
	if not current_scene or not current_scene.ready_for_play:
		quit(1);return
	room=current_scene
	room.start_play()
	var visit=room.forest_visit
	await near_gate()
	await pass_time(.32)
	check(visit.prefetch_near and visit.prefetch_waiting.size()<=2 and visit.scene==null and visit.station==null,"proximity starts bounded asset I/O without building forest")
	room.player.position=Vector3.ZERO
	await pass_time(.55)
	check(not visit.prefetch_near and visit.prefetch_at==0 and visit.prefetch_warm.is_empty() and visit.scene==null,"retreat stops new work and drops held references")
	await near_gate()
	await pass_time(.9)
	check(visit.prefetch_near and visit.prefetch_warm.has(visit.SAMPLE) and visit.scene==null,"approach again safely reuses the loader")
	key(KEY_E)
	await await_trail()
	check(visit.active and visit.scene!=null,"ordinary E enters with prefetched script")
	key(KEY_ESCAPE)
	await await_trail()
	check(not visit.active and visit.scene==null,"leaving frees all forest scene nodes")
	await near_gate()
	await pass_time(.22)
	key(KEY_E)
	await await_trail()
	check(visit.active and visit.scene!=null,"ordinary re-entry still succeeds")
	print("FOREST PREFETCH RESULT ", "PASS" if failures==0 else "FAIL")
	quit(0 if failures==0 else 1)
