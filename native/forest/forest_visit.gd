extends Node
## Optional playable visual sample. No exploration state or cabin geometry touches the home save.
const SAMPLE:="res://forest/forest.gd"
const EARLY_ASSETS:=[SAMPLE,"res://forest/deep_forest_sky.hdr","res://forest/moss_litter_normal.webp",
	"res://forest/moss_litter.webp","res://forest/cc0-creek-rocks.glb","res://forest/wild_fern.glb",
	"res://forest/fallen_pine.glb","res://forest/rooted_stump.glb","res://forest/forest_fauna_frog.glb"]
const PREFETCH_LIMIT:=2
var prefetch_waiting:Dictionary={}
var prefetch_warm:Dictionary={}
var prefetch_at:=0
var prefetch_near:=false
const ENTRY:=Vector3(18.28,1.11,-.72)
const SPAWN_YAW:=0.
const Cabin=preload("res://forest/field_station.gd")
var station:Node3D
var wade=preload("res://forest/wade.gd").new()
var ledger_seen:=false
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
	add_child(wade)
	wade.setup(game)
	if not ResourceLoader.exists(SAMPLE):return
	# The interactive object is the whole actual stone beacon, not just its lens.
	var at:=Vector3(ENTRY.x,.83,ENTRY.z)
	var hit:Area3D=game.home.hit(at,Vector3(.39,1.44,.66),"forest_trail")
	entrance=preload("res://forest/forest_gateway.gd").new()
	entrance.name="CourtyardTrailLight"
	hit.add_child(entrance)
	entrance.position=ENTRY-at
	var sign_:=Label3D.new()
	sign_.text="林溪小径"
	sign_.font=preload("res://guide/fonts/MaShanZheng-Regular.ttf")
	sign_.font_size=52
	sign_.pixel_size=.00144
	sign_.outline_size=8
	sign_.modulate=Color("#ead4a6")
	sign_.outline_modulate=Color("#3b3328")
	sign_.rotation.y=-PI*.50
	hit.add_child(sign_)
	sign_.position=Vector3(-.205,.61,0.)

func entry_with_held() -> bool:
	if active or loading or not is_instance_valid(entrance):return false
	if game.player.position.distance_to(Vector3(ENTRY.x,game.player.position.y,ENTRY.z))>2.65:return false
	if not game.props.held:return false
	var eye:Vector3=game.camera.global_position
	var q:=PhysicsRayQueryParameters3D.create(eye,eye-game.camera.global_basis.z*2.50)
	q.collide_with_areas=true
	q.exclude=[game.player.get_rid(),game.props.held.get_rid()]
	var hit:Dictionary=game.get_world_3d().direct_space_state.intersect_ray(q)
	return not hit.is_empty() and hit.collider.get_meta("action","")=="home_forest_trail"

func prompt(action:String) -> String:
	if action=="forest_exit":return "E   沿石径返回前院"
	if station:return station.prompt(action)
	return ""

func comfort_motion() -> bool:
	return int(game.s.get("head_motion",2))>0

func particle_budget() -> int:
	if not comfort_motion() or DisplayServer.get_name()=="headless":return 0
	return 8 if int(game.quality_in_use)==0 or int(game.s.get("head_motion",2))==1 else 24

func start_prefetch(path:String) -> bool:
	if prefetch_warm.has(path) or prefetch_waiting.has(path):return true
	if prefetch_waiting.size()>=PREFETCH_LIMIT:return false
	var status:=ResourceLoader.load_threaded_get_status(path)
	if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS or status==ResourceLoader.THREAD_LOAD_LOADED:
		prefetch_waiting[path]=true
	elif ResourceLoader.exists(path) and ResourceLoader.load_threaded_request(path,"",false)==OK:
		prefetch_waiting[path]=true
	return prefetch_waiting.has(path)

func prefetch(near:bool,launch:=true) -> void:
	# Godot has no cancellation for work already submitted. Drain only the
	# existing bounded requests, and release our references when out of range.
	for path:String in prefetch_waiting.keys():
		var status:=ResourceLoader.load_threaded_get_status(path)
		if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS:continue
		if status==ResourceLoader.THREAD_LOAD_LOADED:
			var ready:=ResourceLoader.load_threaded_get(path)
			if near and ready:prefetch_warm[path]=ready
		prefetch_waiting.erase(path)
	if not near:
		prefetch_warm.clear()
		prefetch_at=0
		return
	if not launch:return
	while prefetch_at<EARLY_ASSETS.size() and prefetch_waiting.size()<PREFETCH_LIMIT:
		var path:String=EARLY_ASSETS[prefetch_at]
		prefetch_at+=1
		start_prefetch(path)

func _process(dt:float) -> void:
	if not game or not game.ready_for_play or not is_instance_valid(entrance):return
	effects_tick+=dt
	if effects_tick<.083:return
	burst=move_toward(burst,0.,effects_tick*2.5)
	effects_tick=0.
	if not active and not loading:
		var feet:Vector3=game.player.global_position
		var in_range:=Vector2(feet.x-ENTRY.x,feet.z-ENTRY.z).length_squared()<(56.25 if prefetch_near else 25.)
		prefetch_near=game.mode=="play" and not game.in_transition and feet.x>11.6 and in_range
		if OS.get_cmdline_user_args().has("--qa") and OS.get_cmdline_user_args().has("--forest-prefetch-off"):prefetch_near=false
		if prefetch_near or not prefetch_warm.is_empty() or not prefetch_waiting.is_empty():prefetch(prefetch_near)
	elif not prefetch_waiting.is_empty():prefetch(true,false)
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
	start_prefetch(SAMPLE)
	await fade_to(1.,.37)
	if not scene:
		var wait_start:=Time.get_ticks_msec()
		prefetch(true,false)
		while not prefetch_warm.has(SAMPLE) and Time.get_ticks_msec()-wait_start<18000:
			if not prefetch_waiting.has(SAMPLE) and prefetch_waiting.size()<PREFETCH_LIMIT and not start_prefetch(SAMPLE):break
			await game.get_tree().process_frame
			prefetch(true,false)
		var loaded:Variant=prefetch_warm.get(SAMPLE)
		if loaded is Script and loaded.can_instantiate():scene=loaded.new()
		var wait_ms:=Time.get_ticks_msec()-wait_start
		if not scene:
			await fade_to(0.,.31)
			loading=false
			game.in_transition=false
			game.hud.tell("林溪未能加载。住宅没有改动。")
			return
		var setup_start:=Time.get_ticks_msec()
		game.add_child(scene)
		scene.setup()
		if OS.get_cmdline_user_args().has("--qa"):
			print("FOREST ENTRY script_wait_ms=",wait_ms," setup_ms=",Time.get_ticks_msec()-setup_start," warm=",prefetch_warm.size())
		if not (OS.get_cmdline_user_args().has("--qa") and (OS.get_cmdline_user_args().has("--cabin-art-before") or OS.get_environment("AFTERLIGHT_CABIN_BEFORE")=="1")):
			station=Cabin.new()
			# Register the cabin in world coordinates even though the forest chunk is offset.
			scene.add_child(station)
			station.position=-scene.ORIGIN
			station.setup(self)
			station.message.connect(game.hud.tell)
	previous_env=game.camera.environment
	previous_far=game.camera.far
	previous_sun=game.sun.visible
	active=true
	game.sun.hide()
	game.camera.far=36.
	var sample_view:Variant=scene.get("view_environment")
	if sample_view is Environment:game.camera.environment=sample_view
	scene.set_active(true)
	wade.attach(scene)
	entrance.appearance(0.,0.,0)
	place(scene.SPAWN,SPAWN_YAW,-.07)
	await fade_to(0.,.46)
	loading=false
	game.in_transition=false
	game.hud.tell("林溪小径。沿溪岸往前看，木屋的门可以推开。Esc 返回前院。")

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
	ledger_seen=ledger_seen or (station and station.ledger_seen)
	station=null
	wade.detach()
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
	game.hud.tell("回到前院。巡溪簿说得对，回程的灯还亮着。" if ledger_seen else "回到前院。")
	game.update_target()

func after_move() -> void:
	if not active:return
	if game.player.position.y< -1.5 or not scene.contains(game.player.position,-.18):
		place(scene.SPAWN,SPAWN_YAW,-.07)

func pose() -> Array:
	return previous_pose.duplicate() if active else [game.player.position,game.yaw,game.pitch]

func notebook_open() -> bool:
	return active and is_instance_valid(station) and station.notebook

func control(event:InputEvent) -> bool:
	if not active:return false
	if is_instance_valid(station) and station.notebook:
		if event is InputEventKey and event.pressed and not event.echo:
			var book_key:int=event.physical_keycode if event.physical_keycode else event.keycode
			if book_key in [KEY_E,KEY_ESCAPE]:station.close_book()
		return true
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
				elif game.action_id.begins_with("forest_cabin_") and station:station.use(game.action_id)
				elif game.get("traversal"):game.traversal.queue_mantle()
			KEY_F6:
				game.hud.interaction_guide_open=not game.hud.interaction_guide_open
			KEY_F11:game.command("fullscreen")
			KEY_F3:return false
	return true
