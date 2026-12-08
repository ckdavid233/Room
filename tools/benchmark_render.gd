extends SceneTree
## Launch an installed export or Faster-Godot --path native with --script and -- --qa --study.
## Keep AFTERLIGHT_QA_DIR isolated. Take source and baseline on the same Vulkan driver/window.
var room
var view: Viewport
var handle: RID
var samples := []
var started: int
var scale_changes := 0
var seen_scale := -1.0
var previous_autosave := 0.
var previous_probe := 0.
var events := []
var mirror_handle := RID()
var csv:FileAccess
var measure_mirror:=true
var prior_pipelines := PackedInt32Array([0,0,0,0,0])

func _initialize() -> void:
	started=Time.get_ticks_usec()
	run.call_deferred()

func _disabled() -> bool:
	return DisplayServer.get_name()=="headless" or not OS.get_cmdline_user_args().has("--qa") or not OS.get_cmdline_user_args().has("--study") or OS.get_environment("AFTERLIGHT_QA_DIR").is_empty()

func run() -> void:
	if _disabled():
		quit(0)
		return
	csv=FileAccess.open(OS.get_environment("AFTERLIGHT_QA_DIR").path_join("frame-timings.csv"),FileAccess.WRITE)
	if csv:csv.store_csv_line(PackedStringArray(["segment","frame_ms","main_gpu_ms","main_render_cpu_ms","mirror_gpu_ms","mirror_render_cpu_ms","mirror_updates","scale"]))
	view=root
	handle=view.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(handle,true)
	var initial_draw:=Time.get_ticks_usec()
	RenderingServer.frame_post_draw.connect(func(): print("PERF first_present_ms=",ms(Time.get_ticks_usec()-initial_draw)),CONNECT_ONE_SHOT)
	if change_scene_to_file("res://room.tscn")!=OK:
		quit(1)
		return
	var last := Time.get_ticks_usec()
	while not current_scene or not current_scene.ready_for_play:
		await process_frame
		var now:=Time.get_ticks_usec()
		collect(now-last)
		last=now
	room=current_scene
	report("startup",{"ready_ms": ms(Time.get_ticks_usec()-started)})
	var args:=OS.get_cmdline_user_args()
	measure_mirror=not args.has("--bench-main-only")
	var quality:=1
	for arg in args:
		if arg.begins_with("--bench-quality="):quality=clampi(arg.get_slice("=",1).to_int(),0,3)
	room.s.quality=quality
	room.s.mirror_detail=2
	room.configure_quality()
	room.start_play()
	var center := Vector3(-.6,.03,.35)
	var target := Vector3(1.2,1.16,-.56)
	point(center,target)
	await measure("first_play",24,0.,center,target,false)
	await measure("clear_route",0,5.0,center,target,true)
	# Centre the mirror at identical distances and sweep the viewpoint without
	# relying on input event delivery on a non-interactive Windows desktop.
	var mirror:Vector3=room.mirror.center()
	var normal:Vector3=room.mirror.global_basis.z
	var mirror_spot:=mirror+normal*1.24
	mirror_spot.y=.025
	point(mirror_spot,mirror)
	await measure("mirror_first",24,0.,mirror_spot,mirror,false)
	await measure("mirror_motion",0,4.,mirror_spot,mirror,true)
	room.s.forecast=2
	room.s.weather=1
	room.apply_hour()
	var rain_spot:=Vector3(-1.53,.03,-.04)
	var rain_target:=Vector3(-3.19,1.65,-.03)
	point(rain_spot,rain_target)
	await measure("rain_first",24,0.,rain_spot,rain_target,false)
	await create_timer(2.).timeout
	await measure("rain_steady",0,4.,rain_spot,rain_target,true)
	if csv:csv.flush()
	if args.has("--bench-long"):
		point(center,target)
		await measure("long_idle_walk",0,21.,center,target,true)
	print("PERF DONE")
	quit(0)

func point(at:Vector3,target:Vector3) -> void:
	room.player.position=at
	room.camera.position=at+Vector3.UP*1.59
	room.camera.look_at(target+Vector3(.001,0.,0.))
	room.yaw=room.camera.rotation.y
	room.pitch=room.camera.rotation.x
	room.follow_player(.2)

func measure(label:String,count:int,seconds:float,at:Vector3,target:Vector3,moving:bool) -> void:
	var start:=Time.get_ticks_usec()
	var previous:=start
	var mirror_start:int=room.mirror.update_count
	while (count>0 and samples.size()<count) or (seconds>0. and Time.get_ticks_usec()-start<seconds*1000000.):
		if moving:
			var t:=float(Time.get_ticks_usec()-start)/1000000.
			point(at+Vector3(sin(t*2.7)*.37,0.,cos(t*2.1)*.15),target+Vector3(cos(t*2.)*.34,0.,0.))
		await process_frame
		var now:=Time.get_ticks_usec()
		collect(now-previous)
		previous=now
	report(label,{"mirror_updates":room.mirror.update_count-mirror_start,"rain":room.s.weather})

func collect(frame_us:int) -> void:
	var scale_:float=view.scaling_3d_scale
	if seen_scale>0. and absf(seen_scale-scale_)>.001:scale_changes+=1
	seen_scale=scale_
	var frame:=ms(frame_us)
	var gpu:=RenderingServer.viewport_get_measured_render_time_gpu(handle)
	var cpu:=RenderingServer.viewport_get_measured_render_time_cpu(handle)
	if room:
		if float(room.autosave)<previous_autosave-.5:
			events.append({"type":"autosave_reset","sample":samples.size(),"frame_ms":frame,"gpu_ms":gpu,"cpu_ms":cpu})
		if float(room.reflection_due)<0. and previous_probe>=0.:
			events.append({"type":"probe_invalidate","sample":samples.size(),"frame_ms":frame,"gpu_ms":gpu,"cpu_ms":cpu})
		previous_autosave=room.autosave
		previous_probe=room.reflection_due
	var mirror_gpu:=0.
	var mirror_cpu:=0.
	var mirror_updates:=0
	if room and room.mirror and room.mirror.gate:
		mirror_updates=room.mirror.update_count
		if measure_mirror and not mirror_handle.is_valid():
			mirror_handle=room.mirror.gate.get_viewport_rid()
			RenderingServer.viewport_set_measure_render_time(mirror_handle,true)
		if measure_mirror and room.mirror.visible_to_eye:
			mirror_gpu=RenderingServer.viewport_get_measured_render_time_gpu(mirror_handle)
			mirror_cpu=RenderingServer.viewport_get_measured_render_time_cpu(mirror_handle)
	samples.append([frame,gpu,cpu,mirror_gpu,mirror_cpu,mirror_updates,scale_])

func ms(value:int) -> float:return float(value)/1000.

func summarize(values:Array) -> Array:
	if values.is_empty():return []
	values.sort()
	return [snappedf(values[floori((values.size()-1)*.50)],.1),
		snappedf(values[ceili(values.size()*.95)-1],.1),snappedf(values.back(),.1)]

func report(label:String, extra:Dictionary) -> void:
	var counts:=PackedInt32Array([
		Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_CANVAS),
		Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_MESH),
		Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE),
		Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW),
		Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION)])
	var pipeline_delta:={}
	var group:=[ "canvas","mesh","surface","draw","specialization" ]
	for i in counts.size():pipeline_delta[group[i]]=counts[i]-prior_pipelines[i]
	prior_pipelines=counts
	var frame:=[];var gpu:=[];var cpu:=[];var mirror_gpu:=[];var mirror_cpu:=[]
	var hitch_count:=0
	for row in events:
		var k:int=row.sample
		row["nearby_frame_ms"]=samples.slice(maxi(0,k-1),mini(samples.size(),k+7)).map(func(t):return snappedf(t[0],.1))
	for sample in samples:
		frame.append(sample[0])
		if csv:
			var row:=PackedStringArray([label])
			for value in sample:row.append(str(value))
			csv.store_csv_line(row)
		if sample[0]>=33.34:hitch_count+=1
		if sample[1]>.01:gpu.append(sample[1])
		if sample[2]>.01:cpu.append(sample[2])
		if sample[3]>.01:mirror_gpu.append(sample[3])
		if sample[4]>.01:mirror_cpu.append(sample[4])
	print("PERF ",label," ",JSON.stringify({
		"quality": room.quality_in_use if room else -1,"size":str(root.size),
		"frame_ms":summarize(frame),"gpu_ms":summarize(gpu),"cpu_ms":summarize(cpu),
		"mirror_gpu_ms":summarize(mirror_gpu),"mirror_cpu_ms":summarize(mirror_cpu),
		"scale":seen_scale,"scale_changes":scale_changes,"samples":samples.size(),
		"frames_over_33ms":hitch_count,"context":extra,"events":events,"pipelines":pipeline_delta}))
	samples.clear()
	events.clear()
	scale_changes=0
