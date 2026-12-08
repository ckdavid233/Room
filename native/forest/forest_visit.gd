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

var entrance:Node3D
var effects_tick:=0.
var burst:=0.

func setup(room) -> void:
	game=room
	if not ResourceLoader.exists(SAMPLE):return
	var hit:Area3D=game.home.hit(ENTRY,Vector3(.20,.30,.44),"forest_trail")
	entrance=preload("res://forest/forest_gateway.gd").new()
	entrance.name="CourtyardTrailLight"
	hit.add_child(entrance)

func comfort_motion() -> bool:
	return int(game.s.get("head_motion",2))>0

func particle_budget() -> int:
	if not comfort_motion() or DisplayServer.get_name()=="headless":return 0
	return 8 if int(game.quality_in_use)==0 or int(game.s.get("head_motion",2))==1 else 24

func _process(dt:float) -> void:
	if not game or not game.ready_for_play or not is_instance_valid(entrance):return
	effects_tick+=dt
	if effects_tick<.083:return
	burst=move_toward(burst,0.,effects_tick*2.5)
	effects_tick=0.
	var options:=particle_budget()
	var node:Node3D=scene.exit_gateway if active and is_instance_valid(scene) else entrance
	if not is_instance_valid(node):return
	var d:float=game.camera.global_position.distance_to(node.global_position)
	var gaze:bool=game.action_id in ["home_forest_trail","forest_exit"]
	var focus:float=(1.-smoothstep(1.55,4.10,d))*(1. if gaze else .24)
	if game.mode!="play":focus=0.
	node.appearance(focus,burst,options)

func fade_to(alpha:float,duration:float) -> void:
	if DisplayServer.get_name()=="headless":
		game.hud.transition_alpha=alpha
		return
	var time:=duration if comfort_motion() else minf(duration,.18)
	var tween:=create_tween()
	tween.tween_property(game.hud,"transition_alpha",alpha,time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tween.finished

func enter() -> void:
	if active or loading or game.mode!="play" or game.props.held:return
	if not ResourceLoader.exists(SAMPLE):return
	loading=true
	game.in_transition=true
	game.player.velocity=Vector3.ZERO
	previous_pose=[game.player.position,game.yaw,game.pitch]
	burst=.95 if comfort_motion() else 0.
	await fade_to(1.,.37)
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
			await fade_to(0.,.31)
			loading=false
			game.in_transition=false
			game.hud.tell("林溪未能加载。住宅没有改动。")
			return
		game.add_child(scene)
		scene.setup()
	previous_env=game.camera.environment
	previous_far=game.camera.far
	previous_sun=game.sun.visible
	active=true
	game.sun.hide()
	game.camera.far=36.
	var sample_view:Variant=scene.get("view_environment")
	if sample_view is Environment:game.camera.environment=sample_view
	scene.set_active(true)
	entrance.appearance(0.,0.,0)
	place(scene.SPAWN,SPAWN_YAW,-.07)
	await fade_to(0.,.46)
	loading=false
	game.in_transition=false
	game.hud.tell("林溪小径  ·  WASD 漫步  /  Esc 返回前院")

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
	if not active or loading:return
	loading=true
	game.in_transition=true
	game.player.velocity=Vector3.ZERO
	burst=.95 if comfort_motion() else 0.
	await fade_to(1.,.31)
	active=false
	scene.set_active(false)
	game.camera.environment=previous_env
	previous_env=null
	game.camera.far=previous_far
	game.sun.visible=previous_sun
	place(previous_pose[0],previous_pose[1],previous_pose[2])
	scene.queue_free()
	scene=null
	await fade_to(0.,.40)
	game.in_transition=false
	loading=false
	game.hud.tell("回到前院。")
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
