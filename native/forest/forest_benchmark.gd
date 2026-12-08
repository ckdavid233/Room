extends RefCounted
## A repeatable 60-physics-tick route, rendered by the ordinary world camera.
## The timer contains no readbacks, screenshots or programmatic movement.
const TRAIL_ENTRY:=Vector3(16.78,.02,-.76)
const START_X:=57.40
const START_Z:=8.65
const WALK_TICKS:=150
const WARMUP_UNMEASURED:=24
const MEASURED_PASS_COUNT:=2
var walking:=false
var ticks_left:=0
var walk_error:=false

func key(target,code:int) -> void:
	var event:=InputEventKey.new()
	event.physical_keycode=code
	event.pressed=true
	target._unhandled_input(event)

func w(down:bool) -> void:
	var event:=InputEventKey.new()
	event.physical_keycode=KEY_W
	event.pressed=down
	Input.parse_input_event(event)

func step() -> void:
	ticks_left-=1
	if ticks_left<=0:
		w(false)
		walking=false

func settle(tree:SceneTree,count:int) -> void:
	for i in count:await tree.process_frame

static func quantile(sorted:Array,p:float) -> float:
	return snappedf(float(sorted[clampi(ceili(sorted.size()*p)-1,0,sorted.size()-1)]),.01) if not sorted.is_empty() else -1.

static func describe(data:Array) -> Array:
	data.sort()
	return [quantile(data,.50),quantile(data,.95),quantile(data,1.)]

static func render_values(id:RID) -> Vector4:
	return Vector4(RenderingServer.viewport_get_measured_render_time_gpu(id),
		RenderingServer.viewport_get_measured_render_time_cpu(id),
		RenderingServer.viewport_get_render_info(id,RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE,RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
		RenderingServer.viewport_get_render_info(id,RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE,RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME))

func walk(t,room,id:RID,rows:Array,which:int) -> void:
	var tree:SceneTree=room.get_tree()
	var visit=room.forest_visit
	var start:=Vector3(START_X,visit.scene.terrain_y(START_X-visit.scene.ORIGIN.x,START_Z)+.04,START_Z)
	visit.place(start,0.,-.065)
	await settle(tree,WARMUP_UNMEASURED)
	start=room.player.position
	walking=true
	ticks_left=WALK_TICKS
	tree.physics_frame.connect(step)
	w(true)
	var last:=Time.get_ticks_usec()
	var deadline:=last+10000000
	while walking and Time.get_ticks_usec()<deadline:
		await tree.process_frame
		var now:=Time.get_ticks_usec()
		if which>0 and DisplayServer.get_name()!="headless":
			var counts:=render_values(id)
			rows.append([which,float(now-last)/1000.,counts.x,counts.y,counts.z,counts.w,room.get_viewport().scaling_3d_scale,room.player.position.z])
		last=now
	if tree.physics_frame.is_connected(step):tree.physics_frame.disconnect(step)
	w(false)
	var moved:Vector3=room.player.position-start
	var verified:bool=not walking and moved.z< -3.40 and moved.z> -4.35 and absf(moved.x)<.13 and visit.scene.contains(room.player.position)
	walking=false
	walk_error=walk_error or not verified
	t.check(verified,"forest benchmark walking pass %d crosses the fixed route with ordinary W and world collision"%which)
	print("FOREST BENCH path ",JSON.stringify({"pass":which,"start":str(start),"end":str(room.player.position),"travel":moved.length(),"physics_ticks":WALK_TICKS,"fixed_yaw":0.,"fixed_pitch":-.065}))

func run(t,room) -> void:
	var tree:SceneTree=room.get_tree()
	var visit=room.forest_visit
	room.start_play()
	room.player.position=TRAIL_ENTRY
	room.camera.position=TRAIL_ENTRY+Vector3.UP*1.59
	room.camera.look_at(visit.ENTRY)
	room.yaw=room.camera.rotation.y
	room.pitch=room.camera.rotation.x
	await tree.physics_frame
	room.follow_player(.2)
	room.update_target()
	var entry_at:=Time.get_ticks_usec()
	t.check(room.action_id=="home_forest_trail","forest benchmark enters by ordinary E at the trail light")
	if room.action_id!="home_forest_trail":return
	key(room,KEY_E)
	while visit.loading and Time.get_ticks_usec()-entry_at<25000000:await tree.process_frame
	t.check(visit.active and not visit.loading,"forest benchmark scene loads normally")
	if not visit.active or visit.loading:return
	print("FOREST BENCH load_ms=",float(Time.get_ticks_usec()-entry_at)/1000.)
	var vp:Viewport=room.get_viewport()
	var id:=vp.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(id,true)
	var rows:=[]
	for i in range(MEASURED_PASS_COUNT+1):
		await walk(t,room,id,rows,i)
		if walk_error:return
	if DisplayServer.get_name()=="headless":
		print("FOREST BENCH headless route verified; no performance metrics reported")
		return
	var frame:=[];var gpu:=[];var cpu:=[];var draws:=[];var tris:=[];var scales:=[]
	var dir:=OS.get_environment("AFTERLIGHT_QA_DIR")
	var trace:=FileAccess.open(dir.path_join("forest-frame-timings.csv"),FileAccess.WRITE) if not dir.is_empty() else null
	if trace:trace.store_csv_line(PackedStringArray(["pass","frame_ms","gpu_ms","render_cpu_ms","draw_calls","triangles","scale","world_z"]))
	for row:Array in rows:
		if trace:
			var fields:=PackedStringArray()
			for cell in row:fields.append(str(cell))
			trace.store_csv_line(fields)
		frame.append(row[1])
		if row[2]>.01:gpu.append(row[2])
		if row[3]>.01:cpu.append(row[3])
		draws.append(row[4]);tris.append(row[5]);scales.append(row[6])
	t.check(frame.size()>=24 and not gpu.is_empty(),"Vulkan forest benchmark measures actual frame and GPU timings")
	var camera_env:Environment=room.camera.environment
	var local_rt:bool=camera_env!=null and "rtgi_enabled" in camera_env and bool(camera_env.get("rtgi_enabled"))
	var result:Dictionary={
		"columns":["p50","p95","worst"],
		"quality":room.quality_in_use,"temporal":room.s.temporal,"local_rt":local_rt,
		"output":str(room.get_window().size),"fixed_scale":room.budget.fixed_scale,
		"scale":describe(scales),"samples":frame.size(),
		"frame_ms":describe(frame),"gpu_ms":describe(gpu),"render_cpu_ms":describe(cpu),
		"draw_calls":describe(draws),"triangles":describe(tris),
		"adapter":RenderingServer.get_video_adapter_name()}
	print("FOREST BENCH metrics ",JSON.stringify(result))
