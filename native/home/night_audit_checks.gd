extends SceneTree
const RoomScene=preload("res://room.tscn")
const Checks=preload("res://home/night_echo_checks.gd")
var room
var fail:=PackedStringArray()
var tests:=0
var target_dir:=""

func _initialize() -> void:
	call_deferred("run")

func check(ok:bool,label:String) -> void:
	tests+=1
	if ok:print("CHECK PASS ",label)
	else:
		fail.append(label)
		push_error(label)

func settle(frames:=4) -> void:
	for i in frames:await process_frame

func face(at:Vector3,look:Vector3) -> void:
	room.player.position=at
	room.camera.position=at+Vector3.UP*1.59
	room.camera.look_at(look)
	room.yaw=room.camera.rotation.y
	room.pitch=room.camera.rotation.x
	await physics_frame
	room.follow_player(.2)
	room.update_target()

func shot(name_:String) -> void:
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	check(image.save_jpg(target_dir.path_join(name_+".jpg"),.93)==OK,"capture "+name_)

func run() -> void:
	target_dir=OS.get_environment("AFTERLIGHT_QA_DIR")
	if not OS.get_cmdline_user_args().has("--qa") or not OS.get_cmdline_user_args().has("--study") or target_dir.is_empty():
		push_error("Requires --qa --study and a fresh QA path")
		quit(2)
		return
	room=RoomScene.instantiate()
	root.add_child(room)
	for i in 1800:
		if room.ready_for_play or room.load_failed:break
		await create_timer(.02).timeout
	if not room.ready_for_play:
		push_error("Real Room failed to bootstrap")
		quit(1)
		return
	room.start_play()
	await Checks.new().run(self,room)
	print("Night Audit: ",tests-fail.size(),"/",tests," passed")
	room.queue_free()
	await settle(4)
	quit(0 if fail.is_empty() else 1)
