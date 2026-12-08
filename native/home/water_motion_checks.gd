extends RefCounted
## Focused water profile through ordinary E in the real house.
func _sleep(g,seconds:float) -> void:
	await g.get_tree().create_timer(seconds).timeout

func _shot(t,tag:String) -> void:
	if DisplayServer.get_name()!="headless":await t.shot(tag)

func _use(g) -> void:
	var e:=InputEventKey.new()
	e.physical_keycode=KEY_E
	e.pressed=true
	g._unhandled_input(e)

func run(t,g) -> void:
	g.start_play()
	g.quiet_walk=true
	g.clockwork.data.speed=0
	t.check(g.s.water_splash,"fresh settings enable lightweight simulated plate splash")
	var effect=g.home.kitchen.water_fx
	var at:=Vector3(6.10,.01,-4.03)
	var handle:=Vector3(6.05,1.02,-5.21)
	var outflow:=Vector3(6.045,.947,-5.235)
	await t.face(at,handle)
	t.check(g.action_id=="home_tap","kitchen faucet is resolved by the ordinary ray")
	_use(g)
	t.check(effect.running and effect.visible and not effect.impact.visible,"the jet starts before any splash is drawn")
	effect._set_progress(.055)
	var early:float=effect.column.get_shader_parameter("progress")
	effect._set_progress(.110)
	var later:float=effect.column.get_shader_parameter("progress")
	t.check(early>0. and later>early*2. and later<.8,"double the time yields more than double the early fall distance")
	await _sleep(g,.38)
	t.check(effect.impact.visible and is_equal_approx(float(effect.column.get_shader_parameter("progress")),1.) and effect.splash_material.get_shader_parameter("plate_contact")<.1,"the stream reaches the empty basin and then activates spray")
	t.check(not effect.baked_plate and effect.baked_texture==null,"empty sink allocates no baked trajectory texture")
	await t.face(at,outflow)
	await _shot(t,"water-kitchen-basin")
	g.home.household.dock(g.home.household.BASIN)
	g.home.d.stage="sink"
	g.home.kitchen.refresh()
	await t.settle(6)
	t.check(is_equal_approx(effect.impact.position.y,effect.PLATE_Y+.0018) and is_equal_approx(float(effect.splash_material.get_shader_parameter("plate_contact")),1.),"the plate raises the contact plane and selects its shallower impact")
	if g.s.water_splash:
		var path_image:Image=effect.splash_material.get_shader_parameter("sph_paths").get_image()
		t.check(effect.baked_plate and effect.splash_material.get_shader_parameter("baked_plate") and path_image.get_size()==Vector2i(22,21),"plate uses the compact SPlisHSPlasH paths only on contact")
		var rim_hits:=0
		for track in path_image.get_width():
			for frame in path_image.get_height():
				var sample:=path_image.get_pixel(track,frame)
				if sample.a>0.0 and Vector2(sample.r*.73,sample.b*.73-.039).length()>.138:
					rim_hits+=1
					break
		t.check(rim_hits>=15,"at least 15 valid baked particle paths reach beyond the ceramic rim")
	var active_avatar:String=g.mirror.resident.body_scene
	g.open_panel("settings")
	await t.settle(2)
	if DisplayServer.get_name()!="headless":
		var compact:Array=g.hud.buttons.map(func(entry):return entry[0])
		t.check("quality_0" in compact and "sound" in compact and "fullscreen" in compact and "settings_group_world" in compact and "water_splash" not in compact and "mirror_detail" not in compact,"default settings surface common controls and hide detailed switches")
		await _shot(t,"settings-compact")
	g.command("settings_group_controls")
	g.command("settings_group_controls")
	t.check(g.hud.settings_group=="","clicking the open category again folds it")
	g.command("settings_group_display")
	await t.settle(2)
	if DisplayServer.get_name()!="headless":
		var display:Array=g.hud.buttons.map(func(entry):return entry[0])
		t.check("mirror_detail" in display and "water_splash" not in display,"opening one category doesn't expose unrelated detail switches")
	g.command("settings_group_world")
	await t.settle(2)
	var visible_options:Array=g.hud.buttons.map(func(entry):return entry[0])
	if DisplayServer.get_name()!="headless":t.check("water_splash" in visible_options and "rocketbox_avatar" in visible_options,"both effects are discoverable in the in-game settings")
	await _shot(t,"new-effects-in-settings")
	g.command("water_splash")
	t.check(not effect.baked_plate and not effect.splash_material.get_shader_parameter("baked_plate") and effect.running,"settings switches to classic spray live without interrupting the faucet")
	g.command("rocketbox_avatar")
	var reread:=preload("res://world_state.gd").new()
	reread.restore()
	t.check(reread.data.rocketbox_avatar and not reread.data.water_splash and g.mirror.resident.body_scene==active_avatar,"character choice and water setting persist without swapping the living rig mid-frame")
	g.command("rocketbox_avatar")
	g.command("water_splash")
	g.command("back")
	t.check(effect.running and effect.baked_plate,"resuming play retains the simulated plate spray")
	await _shot(t,"water-kitchen-plate")
	await t.face(at,handle)
	_use(g)
	t.check(not effect.running and not effect.visible and g.home.d.stage=="empty","closing the tap still completes washing and removes the draw")
	var shower_at:=Vector3(1.02,.01,-4.43)
	await t.face(shower_at,Vector3(.55,1.06,-5.11))
	t.check(g.action_id=="home_shower","ordinary aim resolves the shower controls")
	_use(g)
	await _sleep(g,.78)
	var spray=g.home.water
	t.check(spray.emitting and spray.visible and g.home.wetness>.015,"shower runs and continues to wet the bathroom")
	t.check(spray.get_child_count()==1 and spray.water.multimesh.instance_count==spray.FALL_COUNT+2*spray.SPLASH_COUNT,"all fall and contact particles share a single bounded multimesh")
	t.check(is_equal_approx(spray.position.y-float(spray.material.get_shader_parameter("height")),spray.STONE_SURFACE),"shader hit plane matches the wet stone floor")
	await t.face(Vector3(.97,.01,-4.09),Vector3(.875,1.04,-5.11))
	await _shot(t,"water-shower-fall")
	await t.face(Vector3(.97,.01,-4.10),Vector3(.87,.125,-5.13))
	await _shot(t,"water-shower-contact")
	await t.face(shower_at,Vector3(.55,1.06,-5.11))
	_use(g)
	t.check(not spray.emitting and not spray.visible,"closing stops the shower batch while preserving the room's wetness")
