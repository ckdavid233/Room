extends Node
## Optional playable visual sample. No exploration state or cabin geometry touches the home save.
const SAMPLE:="res://forest/forest.gd"
const ENTRY:=Vector3(18.28,1.11,-.72)
const SPAWN_YAW:=0.
var game
var scene
var active:=false
var loading:=false
var previous_pose:Array=[]
var previous_env:Environment
var previous_far:=80.
var previous_sun:=true

func setup(room) -> void:
	game=room
	if not ResourceLoader.exists(SAMPLE):return
	var marker:Area3D=game.home.hit(ENTRY,Vector3(.20,.30,.44),"forest_trail")
	var timber:StandardMaterial3D=game.props.material("5c4832",.81)
	var raw:=BoxMesh.new()
	raw.size=Vector3(.07,.30,.47)
	game.props.visual(marker,raw,timber,Vector3(.015,0.,0.))
	var stake:=BoxMesh.new()
	stake.size=Vector3(.052,1.02,.053)
	game.props.visual(marker,stake,timber,Vector3(.06,-.60,0.))
	var label:=Label3D.new()
	label.text="林溪小径  →"
	label.font_size=40
	label.pixel_size=.002
	label.outline_size=1
	label.modulate=Color("#efe4c0")
	label.position.x=-.028
	label.rotation.y=-PI*.5
	marker.add_child(label)

func enter() -> void:
	if active or loading or game.mode!="play" or game.props.held:return
	if not ResourceLoader.exists(SAMPLE):return
	loading=true
	game.in_transition=true
	game.hud.tell("沿小径走向林溪，正在准备场景…")
	await game.get_tree().process_frame
	if not scene:
		var error:=ResourceLoader.load_threaded_request(SAMPLE)
		if error==OK:
			var at:=Time.get_ticks_msec()
			while ResourceLoader.load_threaded_get_status(SAMPLE)==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				if Time.get_ticks_msec()-at>18000:break
				await game.get_tree().process_frame
			if ResourceLoader.load_threaded_get_status(SAMPLE)==ResourceLoader.THREAD_LOAD_LOADED:
				var loaded:Variant=ResourceLoader.load_threaded_get(SAMPLE)
				if loaded is Script:scene=loaded.new()
		if not scene:
			loading=false
			game.in_transition=false
			game.hud.tell("林溪未能加载。住宅没有改动。")
			return
		game.add_child(scene)
		scene.setup()
	previous_pose=[game.player.position,game.yaw,game.pitch]
	previous_env=game.camera.environment
	previous_far=game.camera.far
	previous_sun=game.sun.visible
	active=true
	loading=false
	game.sun.hide()
	game.camera.far=36.
	var sample_view:Variant=scene.get("view_environment")
	if sample_view is Environment:game.camera.environment=sample_view
	scene.set_active(true)
	place(scene.SPAWN,SPAWN_YAW,-.07)
	game.in_transition=false
	game.hud.tell("林溪小径   ·   WASD 漫步   /   Esc 返回前院")

func place(at:Vector3,yaw_:float,pitch_:float) -> void:
	game.player.position=at
	game.player.velocity=Vector3.ZERO
	game.yaw=yaw_
	game.pitch=pitch_
	game.camera.position=at+Vector3.UP*game.head_height
	game.camera.rotation=Vector3(pitch_,yaw_,0.)
	game.player.reset_physics_interpolation()
	game.camera.reset_physics_interpolation()
	game.view_motion.reset()
	game.finish_resolve.invalidate()
	game.follow_player(.15)
	game.prompt=""

func leave() -> void:
	if not active:return
	active=false
	scene.set_active(false)
	game.camera.environment=previous_env
	previous_env=null
	game.camera.far=previous_far
	game.sun.visible=previous_sun
	place(previous_pose[0],previous_pose[1],previous_pose[2])
	game.hud.tell("回到前院。")
	scene.queue_free()
	scene=null
	game.update_target()

func after_move() -> void:
	if not active:return
	if game.player.position.y< -1.5 or not scene.contains(game.player.position,-.18):
		place(scene.SPAWN,SPAWN_YAW,-.07)

func pose() -> Array:
	return previous_pose.duplicate() if active else [game.player.position,game.yaw,game.pitch]

func control(event:InputEvent) -> bool:
	if not active:return false
	if event is InputEventMouseMotion:
		var sensitivity:float=[.00125,.0020,.0031][int(game.s.sensitivity)]
		game.yaw-=event.relative.x*sensitivity
		game.pitch=clampf(game.pitch-event.relative.y*sensitivity,-1.39,1.39)
		game.camera.rotation=Vector3(game.pitch,game.yaw,0.)
	if event is InputEventKey and event.pressed and not event.echo:
		var key:int=event.physical_keycode if event.physical_keycode else event.keycode
		match key:
			KEY_ESCAPE:leave()
			KEY_E:
				game.update_target()
				if game.action_id=="forest_exit":leave()
			KEY_F6:
				game.hud.interaction_guide_open=not game.hud.interaction_guide_open
			KEY_F11:game.command("fullscreen")
			KEY_F3:return false
	return true
