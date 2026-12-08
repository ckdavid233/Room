extends Node
## Camera motion and the GPU's measured main-view time govern two independent
## budgets. Neither changes the resolution or sampling of a photographic gate.
var room
var port:Viewport
var handle:RID
var display:=false
var path_moving:=false
var tier:=1
var fps_target_ms:=16.0
var still:=1.
var age:=0.
var interval:=0.
var over_budget_for:=0.
var under_budget_for:=0.
var fixed_scale:=0.
var gpu:=0.
var cpu:=0.
var avg_gpu:=0.
var viewport_scale:=1.
var last_cam:=Transform3D.IDENTITY
var history:=PackedFloat32Array()
var slot:=0
var entries:=0
var refresh:=0.
var median:=0.
var p95:=0.
var draws:=0
var triangles:=0
var device_mb:=0.

func setup(game) -> void:
	room=game
	port=room.get_viewport()
	handle=port.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(handle,true)
	history.resize(120)
	last_cam=room.camera.global_transform
	fixed_scale=qa_fixed_scale(OS.get_cmdline_user_args())
	configure()

## Fixed QA scale is intentionally unavailable in ordinary player sessions.
## It makes two passes of the same walk comparable without altering saves.
static func qa_fixed_scale(args:PackedStringArray) -> float:
	if not args.has("--qa"):return 0.
	for arg in args:
		if arg.begins_with("--fixed-scale="):
			var value:=arg.trim_prefix("--fixed-scale=")
			if value.is_valid_float():return clampf(value.to_float(),.25,1.)
	return 0.

func configure() -> void:
	if not room:return
	var q:int=room.quality_in_use
	tier=q
	port.use_taa=false
	# Faster-Godot 4.6.4 FSR2 is stable with hybrid RT, but its history
	# amplifies stochastic noise in full-path primary. Keep spatial scaling there.
	var hybrid_temporal:bool=q==1 and room.s.temporal
	port.scaling_3d_mode=(Viewport.SCALING_3D_MODE_FSR2 if hybrid_temporal else Viewport.SCALING_3D_MODE_FSR) if q>0 else Viewport.SCALING_3D_MODE_BILINEAR
	port.use_taa=q==0 or (q in [2,3] and room.s.temporal) or (q==1 and not room.s.temporal)
	port.fsr_sharpness=.28 if room.s.temporal else .44
	viewport_scale=room.resolution_ceiling
	if q==1:viewport_scale=minf(viewport_scale,maxf(.6,viewport_scale*.88))
	if fixed_scale>0.:viewport_scale=fixed_scale
	port.scaling_3d_scale=viewport_scale
	age=0.
	interval=0.
	avg_gpu=0.
	over_budget_for=0.
	under_budget_for=0.
	path_moving=false
	still=0.
	last_cam=room.camera.global_transform
	if q==2:apply_movement(true)

func toggle() -> void:
	display=not display
	entries=0
	slot=0
	refresh=0.
	room.hud.queue_redraw()

func apply_movement(moving:bool) -> void:
	if moving==path_moving:return
	path_moving=moving
	room.env.set("rtgi_max_bounces",2 if moving else 4)
	room.env.set("rtgi_resolution_scale",.76 if moving else 1.)
	room.env.set("rtgi_fpt_reference",not moving)
	# Keep the main presentation buffers: reallocating them on each short
	# walk/stop loses history and is often worse than the saved GPU work.

func _process(dt:float) -> void:
	if not room or not room.ready_for_play or dt<=0.:return
	var view:Transform3D=room.camera.global_transform
	var moved:=view.origin.distance_squared_to(last_cam.origin)>.000032 or view.basis.z.dot(last_cam.basis.z)<.999984
	last_cam=view
	var navigating:bool=room.mode in ["play","photo"] and not room.in_transition and not room.saving_photo
	if room.quality_in_use==2:
		# Exhaustive still reference is an intentional photo-mode feature,
		# never something that starts when a walking player briefly stops.
		var composing:bool=navigating and room.mode=="photo"
		still=minf(3.,still+dt) if composing and not moved else 0.
		apply_movement(still<1.15)
	var adapt:bool=room.quality_in_use in [0,1,3] and not room.in_transition and not room.saving_photo
	if port.disable_3d or (not display and not adapt):return
	gpu=RenderingServer.viewport_get_measured_render_time_gpu(handle)
	cpu=RenderingServer.viewport_get_measured_render_time_cpu(handle)
	if display:
		history[slot]=dt*1000.
		slot=(slot+1)%history.size()
		entries=mini(entries+1,history.size())
		refresh+=dt
		if refresh>=.22:
			refresh=0.
			var sorted:=history.slice(0,entries)
			sorted.sort()
			median=sorted[entries/2]
			p95=sorted[mini(entries-1,floori(.95*entries))]
			draws=RenderingServer.viewport_get_render_info(handle,RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE,RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
			triangles=RenderingServer.viewport_get_render_info(handle,RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE,RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
			device_mb=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)/1048576.
			room.hud.queue_redraw()
	if not adapt or fixed_scale>0.:return
	select_scale(dt,gpu,room.quality_in_use==3,float(room.resolution_ceiling))

func select_scale(dt:float,gpu_ms:float,fine:bool,ceiling:float) -> void:
	# Frame delta includes loading, CPU spikes and presentation waits. It cannot
	# replace a real GPU sample: reducing render scale won't fix those stalls.
	if dt<=0. or dt>.14 or not is_finite(gpu_ms) or gpu_ms<=.2:
		over_budget_for=0.
		under_budget_for=0.
		return
	age+=dt
	if age<.8:return
	var measured:=clampf(gpu_ms,3.,60.)
	avg_gpu=measured if avg_gpu<.01 else lerpf(avg_gpu,measured,1.-exp(-dt*2.2))
	interval+=dt
	var target_ms:=26.5 if fine else fps_target_ms
	over_budget_for=over_budget_for+dt if avg_gpu>target_ms*1.09 else 0.
	under_budget_for=under_budget_for+dt if avg_gpu<target_ms*.84 else 0.
	# Respond to sustained load earlier, not to individual frames. Require a
	# longer stretch of spare headroom before raising resolution again.
	var lower:=minf(ceiling,.65 if fine else (.68 if tier==0 else .51))
	var proposal:=viewport_scale
	# Reallocating the 3D targets discards GPU history and can spike frame time.
	# Downshift only for sustained load, with a much more patient recovery.
	if interval>=1.45 and over_budget_for>=.55:
		proposal=maxf(viewport_scale-.13,viewport_scale*sqrt(target_ms/avg_gpu))
	elif interval>=4.5 and under_budget_for>=2.9:
		proposal=minf(viewport_scale+.064,viewport_scale*sqrt(target_ms*.95/avg_gpu))
	else:
		return
	var scale_:=clampf(snappedf(proposal,1./16.),lower,ceiling)
	if absf(scale_-viewport_scale)>.021:
		viewport_scale=scale_
		port.scaling_3d_scale=scale_
	interval=0.
	over_budget_for=0.
	under_budget_for=0.

func reconstruction_label() -> String:
	if port.scaling_3d_mode==Viewport.SCALING_3D_MODE_FSR2:return "FSR 2"
	if room.quality_in_use==0:return "TAA" if viewport_scale>=.999 else "TAA + Scale"
	return "TAA + FSR 1" if port.use_taa else "FSR 1"

func draw(ui) -> void:
	if not display:return
	var p:=Vector2(ui.size.x-335,94)
	ui.draw_rect(Rect2(p,Vector2(301,179)),Color("#12241eea"))
	ui.line_text(p+Vector2(15,28),room.render_label(),15,ui.IVORY)
	var size_px:=Vector2i(Vector2(room.get_window().size)*viewport_scale)
	var aa:=reconstruction_label()
	ui.line_text(p+Vector2(15,52),"%d × %d   /   %s"%[size_px.x,size_px.y,aa],14,ui.PALE,ui.mono)
	ui.line_text(p+Vector2(15,76),"P50 %.1f ms   P95 %.1f ms"%[median,p95],14,ui.IVORY,ui.mono)
	ui.line_text(p+Vector2(15,98),"主视口 GPU %.1f  CPU %.1f ms"%[gpu,cpu],13,ui.PALE,ui.mono)
	ui.line_text(p+Vector2(15,120),"%d draw   %.0fk tri   %.0f MiB"%[draws,triangles/1000.,device_mb],13,ui.PALE,ui.mono)
	var start:=p+Vector2(16,161)
	ui.draw_line(start-Vector2(0,16.67*.65),start+Vector2(264,-16.67*.65),Color("#8a986a"),1)
	for j in range(1,entries):
		var a:=posmod(slot-entries+j-1,history.size())
		var b:=posmod(a+1,history.size())
		ui.draw_line(start+Vector2((j-1)*2.2,-minf(history[a],45.)*.65),start+Vector2(j*2.2,-minf(history[b],45.)*.65),Color("#c6d69c"),1.3,true)
