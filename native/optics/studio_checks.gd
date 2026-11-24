extends RefCounted
func key(room,k:int) -> void:
	var e:=InputEventKey.new()
	e.pressed=true
	e.physical_keycode=k
	room._unhandled_input(e)

func click(room,t,p:Vector2) -> void:
	var normalized:=p/Vector2(1024,576)
	var focal:Rect2=room.monitor_focus.surface
	var e:=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT
	e.position=focal.position+focal.size*normalized
	e.pressed=true
	room._unhandled_input(e)
	await t.settle(1)
	e.pressed=false
	room._unhandled_input(e)

func wait_capture(t,work) -> bool:
	var timeout:=Time.get_ticks_msec()+24000
	while work.working and Time.get_ticks_msec()<timeout:await t.settle(1)
	return not work.working and work.reference!=null

func difference(a:Image,b:Image) -> float:
	a=a.duplicate()
	b=b.duplicate()
	a.resize(72,40,Image.INTERPOLATE_LANCZOS)
	b.resize(72,40,Image.INTERPOLATE_LANCZOS)
	var total:=0.
	for y in range(5,36):
		for x in range(8,65):
			var ca:=a.get_pixel(x,y)
			var cb:=b.get_pixel(x,y)
			total+=(absf(ca.r-cb.r)+absf(ca.g-cb.g)+absf(ca.b-cb.b))/3.
	return total/(31.*57.)

func run(t,room) -> void:
	room.start_play()
	await t.face(Vector3(1.26,.02,-1.08),room.vec(room.meta.screenView.lookAt))
	key(room,KEY_E)
	key(room,KEY_F2)
	await t.settle(2)
	t.check(room.monitor_focus.focused and room.get_viewport().disable_3d,"focused PC keeps the room off the GPU and maps its live monitor directly")
	await click(room,t,Vector2(244,435))
	var work=room.terminal.optics
	t.check(work.active and work.studio.triangles>1600 and work.studio.bounds_m.length()>.6,"desktop launch loads the Blender specimen and counts its indexed geometry")
	if not work.active:return
	key(room,KEY_1)
	key(room,KEY_C)
	var ok:=await wait_capture(t,work)
	t.check(ok and int(work.profile.proof.get("samples",0))==1 and work.studio.mode==0,"raster proof is a real single rendered frame")
	if not ok:return
	var prior:Image=work.reference.get_image()
	if work.studio.rt_capable:
		key(room,KEY_3)
		key(room,KEY_B)
		await t.settle(20)
		key(room,KEY_C)
		ok=await wait_capture(t,work)
		t.check(ok and work.profile.proof.mode==2 and work.profile.proof.samples==24 and work.studio.env.get("rtgi_enabled"),"path reference runs Vulkan RT with selected bounce depth and 24 temporal samples")
		if not ok:return
		var diff:=difference(prior,work.reference.get_image())
		print("QA STUDIO mode_pair_mean_absolute_srgb=",diff," readbacks=",work.usage," seconds=",work.latency)
		t.check(diff>.002 and work.usage==1,"identical specimen and lights produce distinct measured raster and RT images")
	await click(room,t,Vector2(960,166))
	t.check(work.profile.rough>.84 and absf(work.studio.changed.roughness-work.profile.rough)<.002,"slider updates actual PBR surface roughness")
	await t.settle(14)
	await t.shot("32-shading-workshop")
	var original_count:int=work.studio.triangles
	key(room,KEY_TAB)
	t.check(work.studio.source_mat.resource_name=="Hammered copper" and work.studio.triangles!=original_count,"second specimen uses the original hammered kettle surface")
	key(room,KEY_1)
	key(room,KEY_W)
	key(room,KEY_A)
	await t.settle(10)
	t.check(work.studio.edges.visible and work.studio.edges.mesh.surface_get_array_len(0)>work.studio.triangles,"wire view uses actual de-duplicated mesh edges")
	await t.shot("33-copper-topology")
	key(room,KEY_TAB)
	t.check(work.studio.source_mat.resource_name=="vintage_video_camera","third specimen exposes the photographic camera mesh and its real material")
	key(room,KEY_TAB)
	t.check(work.reference!=null and absf(work.profile.rough-.91)<.04,"switching back restores proof and material experiment")
	key(room,KEY_BACKSPACE)
	await t.settle(3)
	t.check(not work.active and work.view==null,"leaving releases the independent 3D studio")
	key(room,KEY_F2)
	t.check(not room.monitor_focus.focused and not room.get_viewport().disable_3d,"room rendering resumes at the physical monitor")
	key(room,KEY_ESCAPE)
	var save=room.Memory.new()
	save.restore()
	t.check(room.mode=="play" and save.data.optics.profiles[0].proof.has("file"),"workshop proof and recipe survive disk reload")
