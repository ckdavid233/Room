extends SceneTree
# Render actual in-engine photography of the four periods without touching player saves.
var room
var destination:String

func _initialize() -> void:
	call_deferred("run")

func settle(frames:int) -> void:
	for i in frames:await process_frame

func snap(label:String,frames:int=1) -> void:
	await settle(24)
	var image:Image=await room.film.expose(root,frames)
	image.save_jpg(destination.path_join(label+".jpg"),.95)

func run() -> void:
	destination=OS.get_environment("AFTERLIGHT_QA_DIR")
	if destination=="":destination=OS.get_cache_dir().path_join("afterlight-study")
	DirAccess.make_dir_recursive_absolute(destination)
	root.mode=Window.MODE_WINDOWED
	root.size=Vector2i(1600,1000)
	room=load("res://room.tscn").instantiate()
	root.add_child(room)
	while not room.ready_for_play:await process_frame
	room.hud.hide()
	if OS.get_cmdline_user_args().has("--skies"):
		for angle in [-150,-105,-60,-15,30,75,120,165]:
			room.env.sky_rotation.y=deg_to_rad(angle)
			await snap("angle"+str(angle))
	else:
		room.s.quality=2
		room.configure_quality()
		root.scaling_3d_mode=Viewport.SCALING_3D_MODE_BILINEAR
		root.scaling_3d_scale=1.0
		room.camera.position=Vector3(1.26,1.33,1.54)
		room.camera.look_at(Vector3(-1.03,1.06,-1.46))
		room.camera.fov=52
		var night_only:=OS.get_cmdline_user_args().has("--night")
		var hours:Array=[3] if night_only else [0,1,2,3]
		for h in hours:
			room.s.hour=h
			room.s.lamp=h>=2
			room.set_lamp()
			room.apply_hour()
			await snap(["morning","afternoon","sunset","night"][h],48)
		if not night_only:
			room.s.hour=2
			room.apply_hour()
			room.camera.position=Vector3(.62,1.40,-.70)
			room.camera.look_at(Vector3(1.61,1.05,-2.37))
			room.camera.fov=42
			await snap("desk",40)
	quit()

