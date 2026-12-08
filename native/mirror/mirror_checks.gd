extends RefCounted
func key(room,k:int) -> void:
	var e:=InputEventKey.new()
	e.pressed=true
	e.physical_keycode=k
	room._unhandled_input(e)

func magenta(im:Image,position:Vector2,pad:int) -> bool:
	var at:=Vector2i((Vector2(im.get_size())*position).round())
	for y in range(maxi(at.y-pad,0),mini(at.y+pad+1,im.get_height())):
		for x in range(maxi(at.x-pad,0),mini(at.x+pad+1,im.get_width())):
			var c:=im.get_pixel(x,y)
			if c.r>.28 and c.b>.28 and c.g<minf(c.r,c.b)*.73:return true
	return false

func chart(t,room,mirror) -> void:
	var test:=MeshInstance3D.new()
	var mesh:=SphereMesh.new()
	mesh.radius=.052
	mesh.height=.104
	test.mesh=mesh
	var dye:=StandardMaterial3D.new()
	dye.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	dye.albedo_color=Color("#ff00dd")
	test.material_override=dye
	test.layers=mirror.resident.LAYER
	room.add_child(test)
	test.global_position=mirror.to_global(Vector3(.40,.49,1.62))
	await t.settle(20)
	var front:Vector3=mirror.global_basis.z
	var c:Vector3=mirror.center()
	var physical:Vector3=room.camera.global_position
	var virtual_eye:Vector3=physical-2.*front.dot(physical-c)*front
	var distance:float=front.dot(c-virtual_eye)/front.dot(test.global_position-virtual_eye)
	var crosspoint:=virtual_eye.lerp(test.global_position,distance)
	var p:Vector3=mirror.to_local(crosspoint)
	var uv:=Vector2(.5+p.x/mirror.W,.5-p.y/mirror.H)
	var expected:=Vector2(1.-uv.x,uv.y)
	var predicted:Vector2=mirror.reflected.unproject_position(test.global_position)/Vector2(mirror.gate.size)
	print("QA MIRROR expected=",expected," projected=",predicted," gate=",mirror.gate.size," fit=",mirror.reflected.frustum_offset)
	t.check(predicted.distance_to(expected)<.015,"off-axis projection satisfies the physical law of reflection away from centre")
	var projection:Image=mirror.gate.get_texture().get_image()
	projection.save_jpg(t.target_dir.path_join("mirror-optical-chart.jpg"),.95)
	t.check(magenta(projection,expected,8),"reflected-only marker reaches its optically predicted pixel")
	await RenderingServer.frame_post_draw
	var display:Image=room.get_viewport().get_texture().get_image()
	var display_uv:Vector2=room.camera.unproject_position(crosspoint)/room.get_viewport().get_visible_rect().size
	if not magenta(display,display_uv,12):
		display.save_jpg(t.target_dir.path_join("mirror-display-chart.jpg"),.96)
		print("QA MIRROR display_uv=",display_uv," image=",display.get_size())
	t.check(magenta(display,display_uv,12),"silvered surface shows the correctly oriented marker at its real-world reflection")
	test.queue_free()
	await t.settle(10)

func run(t,room) -> void:
	room.s.quality=1
	room.configure_quality()
	room.start_play()
	var m=room.mirror
	await t.face(Vector3(1.98,.02,1.45),m.center())
	await t.settle(20)
	t.check(room.action_id=="mirror" and m.visible_to_eye and m.gate and m.update_count>0,"framed wall mirror renders a separate perspective only while visible")
	if not m.gate:return
	var actor=m.resident
	t.check(actor.skeleton and actor.ids.has("head") and actor.ids.has("wrist_R") and (room.camera.cull_mask&actor.LAYER)==0 and m.reflected.cull_mask&actor.LAYER,"skinned resident belongs to the reflection without blocking the first-person lens")
	await chart(t,room,m)
	await t.shot("37-arched-mirror")
	await t.measure_frames("visible_planar_mirror")
	var before_motion:int=m.update_count
	var strafe:=InputEventKey.new()
	strafe.physical_keycode=KEY_D
	strafe.pressed=true
	Input.parse_input_event(strafe)
	await room.get_tree().create_timer(.58).timeout
	strafe=strafe.duplicate()
	strafe.pressed=false
	Input.parse_input_event(strafe)
	var draws:int=m.update_count-before_motion
	print("QA MIRROR dynamic draws=",draws," over moving 0.58 s")
	t.check(draws>=8,"mirror updates while the eye moves between physics ticks")
	await t.face(Vector3(1.98,.02,1.45),m.center())
	await t.settle(8)
	key(room,KEY_E)
	await t.settle(18)
	t.check(room.mode=="mirror","E approaches the mirror surface")
	await room.get_tree().create_timer(.32).timeout
	var camera_local:Vector3=m.to_local(room.camera.global_position)
	t.check(absf(camera_local.x)<.145 and absf(camera_local.z-.61)<.035,"close view steps toward the glass centre while keeping physical distance")
	t.check(m.resident_bounce and m.resident_bounce.visible and m.resident_bounce.light_cull_mask==actor.LAYER,"indirect fill uses the private mirror scenario and affects only the resident")
	if actor.rocketbox_shell:
		t.check(actor.rocketbox_shell.visible and actor.rocketbox_blinks.size()==2,"imported skinned shell and both authored blink morphs are present")
	else:
		t.check(actor.groom and actor.groom.visible,"fitted strand groom is enabled in the close reflection")
	t.check(actor.ids.has("eye_R") and actor.ids.has("orbicularis03_R"),"eyes and eyelids have independent weights and bones")
	await room.get_tree().create_timer(.35).timeout
	t.check(actor.gaze_error_degrees("R")<3.0 and actor.gaze_error_degrees("L")<3.0,"both eyes converge on the same close optical point")
	await t.shot("37b-resident-portrait")
	actor.blink_due=actor.idle+.001
	actor.blink_phase=-1.
	var strong:=0.0
	for sample in 13:
		await t.settle(1)
		strong=maxf(strong,actor.blink_amount)
	t.check(strong>.62,"mirrored resident closes and reopens weighted eyelids")
	var clear:Image=room.get_viewport().get_texture().get_image()
	key(room,KEY_R)
	await t.settle(4)
	t.check(m.mist>.8 and m.wipe.get_pixel(50,180).r>.9,"breath deposits a writable condensation layer")
	var uv:=Vector2(.37,.43)
	var point:Vector3=m.to_global(Vector3((uv.x-.5)*m.W,(.5-uv.y)*m.H,m.DEPTH))
	var p:Vector2=room.camera.unproject_position(point)
	var press:=InputEventMouseButton.new()
	press.button_index=MOUSE_BUTTON_LEFT
	press.pressed=true
	press.position=p
	room._unhandled_input(press)
	for i in 28:
		var motion:=InputEventMouseMotion.new()
		motion.position=p+Vector2(i*3.7,23.*sin(i*.25))
		room._unhandled_input(motion)
		await t.settle(1)
	t.check(m.finger is Vector3 and m.wipe.get_pixel(roundi(uv.x*192),roundi(uv.y*410)).r<.12 and m.wipe.get_pixel(152,99).r>.9,"finger clears only the continuous path drawn through the fog")
	await t.settle(6)
	t.check(room.hands.grip_kind=="point" and room.hands.contact_error<.030,"first-person fingertip follows the same contact that wipes the glass")
	t.check(room.hands.mirror_clearance>=.006 and room.hands.mirror_clearance<.025,"the pointing fingertip stays just outside the glass surface")
	t.check((m.reflected.cull_mask & (1<<7))==0,"the reflected player renders one articulated hand without the viewmodel duplicate")
	t.check(actor.ids.has("finger2-3_R"),"reflecting resident has articulated fingers")
	if actor.rocketbox_shell:
		var side:="L" if room.hands.left else "R"
		var wr:Transform3D=actor.skeleton.get_bone_global_pose(actor.ids["wrist_"+side])
		var gap:float=actor.skeleton.to_global(wr.origin).distance_to(room.hands.world_wrist.origin)
		print("QA ROCKETBOX wrist gap m=",gap)
		t.check(gap<.085,"imported reflected wrist reaches within 8.5 cm of the established first-person writing wrist")
	var writing_point:Vector3=m.finger
	t.check(actor.glance_weight>.65 and actor.mirror_focus_target().distance_to(writing_point)<.19,"resident tracks the drawing fingertip rather than staring ahead")
	await t.shot("38-writing-on-glass")
	if OS.get_environment("AFTERLIGHT_HAND_RT")=="1":
		await rt_hand(t,room,p)
	press.pressed=false
	room._unhandled_input(press)
	await room.get_tree().create_timer(.38).timeout
	t.check(actor.glance_weight<.12 and actor.gaze_error_degrees("R")<4.5,"eyes relax back to the natural optical point after release")
	key(room,KEY_G)
	t.check(m.mist==0. and m.wipe.get_pixel(152,99).r<.01,"cloth clears the remaining moisture")
	key(room,KEY_E)
	await t.face(Vector3(1.98,.02,1.45),Vector3(-3.,1.52,-.5))
	await t.settle(12)
	var previous:int=m.update_count
	await t.settle(12)
	t.check(not m.visible_to_eye and previous==m.update_count and m.gate.render_target_update_mode==SubViewport.UPDATE_DISABLED,"turning away stops mirror redraws")

	await washroom(t,room,m)
	if OS.get_environment("AFTERLIGHT_PORTRAIT_COMPARE")=="1":
		await rocketbox_portrait(t,room,m)


func washroom(t,room,m) -> void:
	var original_gate:SubViewport=m.gate
	room.clockwork.set_minute(21.*60.+53.)
	room.s.lamp=false
	room.hud.notice=""
	room.home.d.circuits.Vanity=3
	await t.face(Vector3(1.92,.008,-3.85),Vector3(1.91,1.59,-3.01))
	await room.get_tree().create_timer(.84).timeout
	await t.settle(16)
	t.check(m.vanity_active and m.vanity.visible and not m.surface.visible and m.gate==original_gate,"21:53 bathroom cabinet uses the single planar mirror viewport")
	t.check(room.home.lighting.level.Vanity>2.8 and m.resident.visible and m.resident_bounce.visible,"vanity practical lights the resident after dark")
	t.check(room.mirror.resident.gaze_error_degrees("R")<5. and room.mirror.resident.gaze_error_degrees("L")<5.,"both eyes focus through the actual washroom optical plane")
	await t.shot("39-bathroom-mirror-2153")
	await t.measure_frames("visible_bathroom_mirror")
	var feed:Image=m.gate.get_texture().get_image()
	feed.save_jpg(t.target_dir.path_join("39-bathroom-mirror-2153-detail.jpg"),.94)
	var test:=MeshInstance3D.new()
	var marker:=SphereMesh.new()
	marker.radius=.055
	marker.height=.11
	test.mesh=marker
	var dye:=StandardMaterial3D.new()
	dye.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	dye.albedo_color=Color("#ff00dd")
	test.material_override=dye
	test.layers=m.resident.LAYER
	room.add_child(test)
	test.global_position=Vector3(2.19,1.73,-4.19)
	await t.settle(14)
	var c:Vector3=m.VANITY_CENTER
	var veye:Vector3=m.reflected.global_position
	var crosspoint:=veye.lerp(test.global_position,(c.z-veye.z)/(test.global_position.z-veye.z))
	var uv:Vector2=room.camera.unproject_position(crosspoint)/room.get_viewport().get_visible_rect().size
	await RenderingServer.frame_post_draw
	t.check(magenta(room.get_viewport().get_texture().get_image(),uv,12),"bathroom mirror includes correctly placed in-world reflected objects, not a dark material or painted picture")
	test.queue_free()
	room.clockwork.set_minute(15.*60.+35.)
	room.home.d.circuits.Vanity=0
	await room.get_tree().create_timer(.84).timeout
	await t.settle(12)
	t.check(m.vanity_active and m.vanity.visible and room.home.lighting.level.Vanity<.2,"bathroom mirror still draws with daytime light and the fixture switched off")
	await t.shot("40-bathroom-mirror-day")
	await t.face(Vector3(1.92,.008,-3.85),Vector3(1.91,1.59,-5.16))
	await t.settle(15)
	t.check(not m.visible_to_eye and m.gate.render_target_update_mode==SubViewport.UPDATE_DISABLED,"turning away from the bathroom cabinet stops reflection draws")
	await t.face(Vector3(1.98,.02,1.45),m.center())
	await t.settle(18)
	t.check(m.gate==original_gate and m.surface.visible and not m.vanity.visible and not m.previous_vanity,"returning to the bedroom switches the same viewport back to the arched glass")

## Opt-in native RT before/after; normal QA and ordinary sessions stay on Q1.
func rt_hand(t,room,p:Vector2) -> void:
	room.s.quality=3
	room.configure_quality()
	await t.settle(4)
	var overrides:Array=[]
	for mesh in room.hands.model.find_children("*","MeshInstance3D",true,false):
		for i in mesh.mesh.get_surface_count():
			var material:Material=mesh.get_surface_override_material(i)
			if material:
				overrides.append([mesh,i,material])
				mesh.set_surface_override_material(i,null)
	await t.settle(12)
	print("QA HAND RT mode=",room.quality_in_use," enabled=",room.env.get("rtgi_enabled"))
	await t.shot("38a-native-path-hand-before")
	for state in overrides:state[0].set_surface_override_material(state[1],state[2])
	await t.settle(12)
	await t.shot("38b-native-path-hand-after")
	for i in 13:
		var motion:=InputEventMouseMotion.new()
		motion.position=p+Vector2(i*8.,25.*sin(i*.4))
		room._unhandled_input(motion)
		await t.settle(1)
	await t.shot("38c-native-path-hand-moving")
	room.s.quality=1
	room.configure_quality()

func rocketbox_portrait(t,room,m) -> void:
	var actor=m.resident
	var expected:bool=OS.get_environment("AFTERLIGHT_ROCKETBOX_PORTRAIT_BEFORE")!="1"
	t.check(actor.uses_rocketbox() and actor.portrait_enabled()==expected and actor.rocketbox_blinks.size()==2,"portrait selects the expected Rocketbox asset without changing either authored blink")
	room.clockwork.set_process(false)
	room.s.lamp=false
	room.clockwork.set_minute(1313.)
	room.apply_hour()
	room.home.d.circuits.Bedroom=3
	await t.face(Vector3(1.98,.02,1.45),m.center())
	await t.settle(10)
	key(room,KEY_E)
	await room.get_tree().create_timer(.86).timeout
	await t.settle(10)
	t.check(room.home.lighting.level.Bedroom>2.8 and room.mode=="mirror","exact mirror pose with bedroom ceiling light on and desk lamp off")
	var tag:="after" if expected else "before"
	var light_on:float=m.resident_bounce.light_energy
	await t.shot("rocketbox-portrait-"+tag+"-2153")
	room.home.d.circuits.Bedroom=0
	await room.get_tree().create_timer(.86).timeout
	await t.settle(9)
	if expected:t.check(light_on>.52 and m.resident_bounce.light_energy<.08,"private face bounce follows the actual bedroom circuit and stays dark when it is off")
	room.clockwork.set_minute(946.)
	room.apply_hour()
	await t.settle(18)
	await t.shot("rocketbox-portrait-"+tag+"-day")
	key(room,KEY_E)
