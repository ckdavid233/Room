extends SceneTree
var room
var out:=""
func _initialize() -> void: run.call_deferred()
func key(code:Key) -> void:
	var e:=InputEventKey.new()
	e.physical_keycode=code
	e.pressed=true
	room._unhandled_input(e)
func settle(n:int) -> void:
	for i in n:await process_frame
func stats(im:Image,roi:Rect2i) -> Vector2:
	im=im.get_region(roi)
	im.resize(48,27,Image.INTERPOLATE_BILINEAR)
	var mean:=0.
	var bright:=0.
	for y in im.get_height():
		for x in im.get_width():
			var l:=im.get_pixel(x,y).get_luminance()
			mean+=l
			if l>.82:bright+=1.
	return Vector2(mean,bright)/(48.*27.)
func workshop(label:String,n:int) -> void:
	var monitor:SubViewport=room.screen_view
	for i in n:
		await process_frame
		await RenderingServer.frame_post_draw
		var im:=monitor.get_texture().get_image()
		var p:=Vector2(im.get_size())/Vector2(1024,576)
		var roi:=Rect2i(Vector2(24,109)*p,Vector2(646,310)*p)
		print("STABILITY ",label," frame=",i," mean/high=",stats(im,roi))
		if i in [0,5,n-1]:im.save_jpg(out.path_join(label+"-"+str(i)+".jpg"),.94)
func run() -> void:
	var flags:=OS.get_cmdline_user_args()
	out=OS.get_environment("AFTERLIGHT_QA_DIR")
	if out.is_empty() or not flags.has("--qa") or not flags.has("--study") or change_scene_to_file("res://room.tscn")!=OK:
		quit(1);return
	while not current_scene or not current_scene.ready_for_play:await process_frame
	room=current_scene
	room.start_play()
	room.clockwork.set_process(false)
	room.player.position=Vector3(1.26,.02,-1.08)
	room.camera.position=room.player.position+Vector3.UP*1.59
	room.camera.look_at(room.vec(room.meta.screenView.lookAt))
	room.yaw=room.camera.rotation.y
	room.pitch=room.camera.rotation.x
	await physics_frame
	room.follow_player(.2)
	room.update_target()
	print("STABILITY E target=",room.action_id)
	key(KEY_E)
	key(KEY_O)
	key(KEY_F2)
	print("STABILITY route mode=",room.mode," workshop=",room.terminal.optics.active)
	if not room.terminal.optics.active:quit(2);return
	var opt=room.terminal.optics
	await workshop("open",38)
	key(KEY_3)
	await workshop("full",38)
	key(KEY_K)
	await workshop("light",38)
	if not opt.preview or opt.preview_busy or opt.view.render_target_update_mode!=SubViewport.UPDATE_DISABLED:
		push_error("The offscreen test did not reach a stable suspended preview.");quit(3);return
	key(KEY_C)
	for frame in 120:
		if not opt.working:break
		await RenderingServer.frame_post_draw
	if opt.working or not opt.reference or int(opt.profile.proof.get("samples",0))!=24:
		push_error("24-frame optical proof did not finish.");quit(4);return
	print("STABILITY proof samples=",opt.profile.proof.samples," readbacks=",opt.usage)
	key(KEY_BACKSPACE)
	key(KEY_ESCAPE)
	var center:Vector3=room.mirror.center()
	room.player.position=Vector3(1.98,.02,1.45)
	room.camera.position=room.player.position+Vector3.UP*1.59
	room.camera.look_at(center)
	room.yaw=room.camera.rotation.y
	room.pitch=room.camera.rotation.x
	await physics_frame
	room.follow_player(.2)
	room.update_target()
	key(KEY_E)
	await create_timer(.40).timeout
	var pose:Transform3D=room.camera.global_transform
	for i in 30:
		room.camera.global_position=pose.origin+pose.basis.x*sin(float(i)*.2)*.065
		room.camera.look_at(center)
		await process_frame
		if i in [1,12,23,29]:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg(out.path_join("mirror-"+str(i)+".jpg"),.94)
	var mask:Rect2=room.finish_resolve.reactive_mirror
	print("STABILITY mirror mode=",room.mode," quality=",room.quality_in_use," full_reference=",room.env.get("rtgi_fpt_reference")," updates=",room.mirror.update_count," region=",mask," warning=",room.finish_resolve.warned)
	if room.mode!="mirror" or room.env.get("rtgi_fpt_reference") or not mask.has_area() or room.finish_resolve.warned:
		push_error("Normal mirror should use scoped temporal mask, never stationary FPT reference.");quit(5);return
	key(KEY_ESCAPE)
	room.camera.look_at(room.camera.global_position+(room.camera.global_position-center).normalized())
	room.yaw=room.camera.rotation.y
	room.pitch=room.camera.rotation.x
	await settle(5)
	if room.finish_resolve.reactive_mirror.has_area():
		push_error("Temporal region should clear outside mirror framing.");quit(6);return
	print("STABILITY DONE")
	quit()
