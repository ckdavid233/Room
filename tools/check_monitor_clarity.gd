extends SceneTree
## For real comparison: private_render.py engine --path native --script tools/check_monitor_clarity.gd -- --qa --study.
var room
var directory:=""
var failed:=0

func _initialize() -> void: call_deferred("run")

func check(ok:bool,label:String) -> void:
	print("MONITOR ", "PASS " if ok else "FAIL ",label)
	if not ok:failed+=1

func key(code:Key) -> void:
	var ev:=InputEventKey.new()
	ev.physical_keycode=code
	ev.pressed=true
	room._unhandled_input(ev)

func click(point:Vector2) -> void:
	var ev:=InputEventMouseButton.new()
	ev.button_index=MOUSE_BUTTON_LEFT
	ev.position=point
	ev.pressed=true
	room._unhandled_input(ev)

func block_display() -> StaticBody3D:
	var body:=StaticBody3D.new()
	var collision:=CollisionShape3D.new()
	var shape:=BoxShape3D.new()
	shape.size=Vector3(.40,.40,.06)
	collision.shape=shape
	body.add_child(collision)
	room.add_child(body)
	body.global_position=room.camera.global_position.lerp(room.monitor_focus.on_glass(Vector2(.5,.5)),.5)
	return body

func visual(label:String,use_texture:=false) -> void:
	for i in 15:await process_frame
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	var im:Image=room.screen_view.get_texture().get_image() if use_texture else root.get_texture().get_image()
	check(not im.is_empty() and im.save_png(directory.path_join(label+".png"))==OK,label+" captured")

func run() -> void:
	var flags:=OS.get_cmdline_user_args()
	directory=OS.get_environment("AFTERLIGHT_QA_DIR")
	if directory.is_empty() or not flags.has("--qa") or not flags.has("--study") or change_scene_to_file("res://room.tscn")!=OK:
		quit(1)
		return
	while not current_scene or not current_scene.ready_for_play:await process_frame
	room=current_scene
	room.clockwork.data.speed=0
	room.clockwork.set_process(false)
	room.start_play()
	for i in 14:await process_frame
	check(room.screen_view.size==Vector2i(960,540),"idle monitor stays 960×540")
	room.enter_computer()
	check(room.screen_view.size==Vector2i(1600,900) and room.terminal.size==Vector2(1024,576),"physical monitor renders 1600×900 with unchanged logical controls")
	var uv:=Vector2(410.,360.)/Vector2(1024,576)
	var center:Vector3=room.vec(room.meta.screenView.lookAt)
	var point:Vector2=room.camera.unproject_position(center+Vector3((uv.x-.5)*.841,(.5-uv.y)*.4730625,0.))
	check(room.monitor_uv(point).distance_to(uv)<.005,"physical click projection retains normalized coordinates")
	click(point)
	check(room.terminal.page==room.terminal.Page.ARCHIVE,"physical click opens the intended archive tile")
	key(KEY_ESCAPE)
	check(room.mode=="play" and room.screen_view.size==Vector2i(960,540),"Escape exits, idle monitor drops back to 960×540")
	room.enter_computer()
	await create_timer(.24).timeout
	await visual("desk-new")
	check(room.monitor_focus.local_glass_visible,"readable glass layer is active only on the settled desk camera")
	await visual("texture-new",true)
	var blocker:=block_display()
	await create_timer(.32).timeout
	check(not room.monitor_focus.local_glass_visible,"foreground collision hides the readability layer rather than painting over it")
	blocker.queue_free()
	await create_timer(.32).timeout
	check(room.monitor_focus.local_glass_visible,"clear desk restores the bounded glass layer")
	room.monitor_focus.hide()
	room.monitor_focus.assign_pixels(Vector2i(960,540))
	await visual("desk-before")
	await visual("texture-before",true)
	key(KEY_F2)
	check(room.monitor_focus.focused and root.disable_3d and room.screen_view.size==Vector2i(1920,1080),"F2 requests a 1920×1080 feed and disables costly world view")
	await visual("focus-new")
	room.monitor_focus.layout()
	var focus:Rect2=room.monitor_focus.surface
	var focus_point:=focus.position+uv*focus.size
	check(room.monitor_uv(focus_point).distance_to(uv)<.005,"focused click projection retains normalized coordinates")
	click(focus_point)
	check(room.terminal.page==room.terminal.Page.ARCHIVE,"focus click opens the intended archive tile")
	key(KEY_F2)
	check(not room.monitor_focus.focused and not root.disable_3d and room.screen_view.size==Vector2i(1600,900),"second F2 returns to sharp physical screen")
	key(KEY_ESCAPE)
	room.enter_computer()
	key(KEY_F2)
	room.monitor_focus.assign_pixels(Vector2i(960,540))
	await visual("focus-before")
	key(KEY_ESCAPE)
	check(room.mode=="play" and not root.disable_3d and room.screen_view.size==Vector2i(960,540),"Escape also tears down focus and returns to the idle buffer")
	for i in 8:await process_frame
	var redraw_count:=[0]
	room.terminal.draw.connect(func():redraw_count[0]+=1)
	for i in 16:await process_frame
	check(not room.monitor_focus.is_visible_in_tree() and not room.monitor_focus.is_physics_processing(),"ordinary play has no glass overlay or occlusion probes")
	if DisplayServer.get_name()!="headless":
		check(redraw_count[0]==0 and room.screen_view.render_target_update_mode!=SubViewport.UPDATE_ALWAYS,"idle has no persistent dashboard draw")
	print("MONITOR RESULT ", "PASS" if failed==0 else "FAIL")
	quit(0 if failed==0 else 1)
