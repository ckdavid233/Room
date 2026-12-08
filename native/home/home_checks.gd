extends RefCounted
var t
var room
var home
func press(code:int,on:=true) -> void:
	var key:=InputEventKey.new()
	key.physical_keycode=code
	key.pressed=on
	Input.parse_input_event(key)
func tap(code:int) -> void:
	press(code)
	await t.settle(2)
	press(code,false)
	await t.settle(2)
func approach(pos:Vector3,point:Vector3,expected:String,use:=true) -> void:
	await t.face(pos,point)
	await t.settle(3)
	room.camera.look_at(point)
	room.yaw=room.camera.rotation.y
	room.pitch=room.camera.rotation.x
	room.update_target()
	if room.action_id!="home_"+expected:
		print("QA AIM ",expected," from=",room.camera.position," toward=",point," hit=",room.ray(room.camera.position,room.camera.position-room.camera.global_basis.z*2.5,true).get("position")," door=",home.frac)
	t.check(room.action_id=="home_"+expected,expected+" reachable by crosshair ("+room.action_id+")")
	if use and room.action_id=="home_"+expected:await tap(KEY_E)
func wait_real(seconds:float) -> void:
	await room.get_tree().create_timer(seconds).timeout
func walk_to(pos:Vector3,timeout:float) -> bool:
	var delta:Vector3=pos-room.player.position
	room.yaw=atan2(-delta.x,-delta.z)
	room.pitch=0.
	var limit:=Time.get_ticks_msec()+roundi(timeout*1000.)
	press(KEY_W)
	while Time.get_ticks_msec()<limit and Vector2(room.player.position.x-pos.x,room.player.position.z-pos.z).length()>.16:
		await room.get_tree().physics_frame
	press(KEY_W,false)
	await t.settle(4)
	return Vector2(room.player.position.x-pos.x,room.player.position.z-pos.z).length()<.32
func luminance(area:Rect2) -> float:
	await RenderingServer.frame_post_draw
	var img:Image=room.get_viewport().get_texture().get_image()
	var values:Array[float]=[]
	for j in 20:
		for i in 32:
			var u:=area.position+area.size*Vector2((i+.5)/32.,(j+.5)/20.)
			var c:Color=img.get_pixel(roundi(u.x*(img.get_width()-1)),roundi(u.y*(img.get_height()-1))).srgb_to_linear()
			values.append(c.get_luminance())
	values.sort()
	var total:=0.
	for i in range(32,608):total+=values[i]
	return total/576.
func scene(pos:Vector3,point:Vector3,stamp:String) -> void:
	await t.face(pos,point)
	room.quiet_walk=true
	room.hud.notice=""
	await t.settle(28)
	await t.shot(stamp)
func benchmark_walk(q:int,label:String) -> void:
	room.s.quality=q;room.configure_quality()
	await t.face(Vector3(4.04,.012,-1.15),Vector3(9.22,1.51,-1.15))
	await wait_real(8.4)
	var before:Vector3=room.player.position
	var times:Array[float]=[]
	press(KEY_W)
	var origin:=Time.get_ticks_usec()
	var leg:=0
	while Time.get_ticks_usec()-origin<6300000:
		var seconds:float=(Time.get_ticks_usec()-origin)/1000000.
		if seconds>2.48 and leg==0:
			press(KEY_W,false);press(KEY_S);leg=1
		elif seconds>4.92 and leg==1:
			press(KEY_S,false);press(KEY_W);leg=2
		var ts:=Time.get_ticks_usec()
		await room.get_tree().process_frame
		times.append((Time.get_ticks_usec()-ts)/1000.)
	press(KEY_W,false)
	await t.settle(4)
	times.sort()
	t.check(room.player.position.distance_to(before)>1.,"real moving camera in "+label)
	print("QA FRAME ",label," median_ms=",snappedf(times[times.size()/2],.1)," p95_ms=",snappedf(times[floori(times.size()*.95)],.1)," samples=",times.size()," output=",room.get_window().size," scale=",room.get_viewport().scaling_3d_scale," gpu_ms=",room.budget.gpu," cpu_ms=",room.budget.cpu," vram_MiB=",roundi(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)/1048576.))
func run(tester,g) -> void:
	t=tester;room=g;home=g.home
	room.start_play()
	print("QA ADAPTER ",room.gpu_name)
	t.check(home.finishes.materials.has("Saddle") and home.finishes.materials.has("Marble") and home.finishes.materials.has("LitStrip"),"PBR material bindings")
	room.clockwork.data.speed=0
	room.clockwork.set_minute(946)
	room.apply_hour()
	await scene(Vector3(8.66,.008,-1.45),Vector3(4.95,1.20,1.7),"house-afternoon-lounge")
	await scene(Vector3(7.52,.008,-1.58),Vector3(5.8,1.31,-4.64),"house-afternoon-kitchen")
	await scene(Vector3(2.95,.008,-3.66),Vector3(1.29,1.41,-4.84),"house-washroom")
	room.quiet_walk=false
	await tap(KEY_F7)
	await tap(KEY_N)
	t.check(room.hud.ritual_open and room.hud.ritual_state().active,"F7 and N open a voluntary notebook page in the real game")
	room.quiet_walk=true
	await t.face(Vector3(2.51,.01,-1.145),Vector3(4.,1.59,-1.145))
	t.check(await walk_to(Vector3(4.05,0,-1.145),2.),"walk bedroom to kitchen through mesh reveal")
	t.check(await walk_to(Vector3(4.04,0,-3.73),3.),"walk alongside island")
	t.check(await walk_to(Vector3(2.80,0,-3.73),2.),"walk kitchen to washroom")
	await approach(Vector3(1.02,.01,-4.43),Vector3(.55,1.06,-5.11),"shower")
	await wait_real(.75)
	t.check(home.d.shower and home.water.emitting and home.wetness>.01,"running shower wets bathroom")
	await tap(KEY_E)
	await approach(Vector3(4.03,.01,-1.13),Vector3(3.28,1.04,-.53),"door")
	await wait_real(.83)
	await t.face(Vector3(3.88,.01,-1.145),Vector3(2.4,1.59,-1.145))
	t.check(not await walk_to(Vector3(2.77,0,-1.145),1.),"closed pocket door stops player capsule")
	await approach(Vector3(3.93,.01,-1.15),Vector3(3.26,1.1,-1.15),"door")
	await wait_real(.8)
	await approach(Vector3(8.78,.012,-3.67),Vector3(8.68,1.26,-4.69),"fridge")
	await wait_real(.81)
	await approach(Vector3(8.84,.012,-3.90),Vector3(8.91,1.19,-4.97),"eggs")
	await approach(Vector3(5.27,.01,-4.30),Vector3(5.24,1.01,-3.23),"board",false)
	var egg_hud_was_quiet:=bool(room.quiet_walk)
	room.quiet_walk=false
	await t.settle(2)
	await t.shot("house-breakfast-raw-guide")
	room.quiet_walk=egg_hud_was_quiet
	await tap(KEY_E)
	await approach(Vector3(7.44,.01,-4.1),Vector3(7.425,.99,-5.08),"hob")
	t.check(home.d.stage=="frying" and home.item("PanEgg").visible,"meal begins at functioning hob")
	await tap(KEY_R)
	await wait_real(5.55)
	await tap(KEY_E)
	t.check(home.d.flipped,"player flips cooked egg")
	await tap(KEY_E)
	t.check(home.d.stage=="served" and home.d.heat==0,"hob switched off and egg plated")
	await approach(Vector3(6.82,.01,-2.78),Vector3(6.03,.98,-3.15),"plate")
	await tap(KEY_E)
	t.check(home.household.holding_plate(),"physically carry used breakfast plate")
	await t.face(Vector3(6.10,.01,-4.03),home.household.BASIN)
	await t.settle(4);await tap(KEY_F)
	t.check(home.d.stage=="sink" and not home.household.holding_plate(),"carry and place plate in basin")
	await approach(Vector3(6.10,.01,-4.03),Vector3(6.05,1.02,-5.21),"tap")
	t.check(home.kitchen.water_fx.visible and not home.item("RunningWater").visible,"tap draws the new stream instead of the static mesh")
	await wait_real(.30)
	t.check(home.kitchen.water_fx.impact.visible and absf(home.kitchen.water_fx.impact.position.y-home.kitchen.water_fx.PLATE_Y)<.004,"stream reaches the dish and enables impact detail")
	var hud_was_quiet:=bool(room.quiet_walk)
	room.quiet_walk=false
	await t.settle(2)
	await t.shot("house-faucet-running")
	room.quiet_walk=hud_was_quiet
	await tap(KEY_E)
	t.check(home.d.stage=="empty" and home.d.meals==1 and not home.d.tap,"eat, clean and return the plate")
	t.check(not home.kitchen.water_fx.visible and not home.kitchen.water_fx.running,"closed tap stops all water rendering")
	var page:Dictionary=room.hud.ritual_state()
	t.check(page.done.has("meal") and page.done.has("wash") and not page.done.has("drink"),"real breakfast and washing progress the notebook to two of three")
	var saved=room.Memory.new()
	saved.restore()
	t.check(saved.data.ritual.get("done",{}).size()==2,"notebook progress is saved through the real game")
	room.quiet_walk=false
	room.hud.notice=""
	await t.settle(3)
	await t.shot("house-ritual-progress")
	room.quiet_walk=true
	await approach(Vector3(5.73,.01,.70),Vector3(4.80,.46,.74),"sofa")
	await wait_real(.43)
	t.check(room.mode=="home_sofa","enter sofa with E")
	await tap(KEY_SPACE);await tap(KEY_R)
	t.check(home.d.tv==2 and home.tv.gate.get_texture()!=null,"operate gallery channel from sofa")
	await wait_real(.4)
	await t.shot("house-sofa-tv")
	await tap(KEY_E)
	room.clockwork.set_minute(1268);room.apply_hour();home.lighting.sample_day()
	for k in home.lighting.CIRCUITS:
		if home.d.circuits[k]>0:home.lighting.change(k,false)
	await scene(Vector3(7.39,.012,-2.55),Vector3(6.84,1.12,-5.18),"house-kitchen-off")
	var dark:=await luminance(Rect2(.29,.30,.46,.40))
	await approach(Vector3(7.06,.01,-4.0),Vector3(7.028,1.23,-5.45),"light_Strip")
	await scene(Vector3(7.39,.012,-2.55),Vector3(6.84,1.12,-5.18),"house-kitchen-on")
	var lit:=await luminance(Rect2(.29,.30,.46,.40))
	print("QA HOUSE kitchen_luminance OFF=",dark," ON=",lit," EV=",log(maxf(lit,.00001)/maxf(dark,.00001))/log(2.))
	t.check(lit>dark*1.13,"same-angle measured task light response")
	await approach(Vector3(7.06,.01,-4.0),Vector3(7.028,1.23,-5.45),"light_Strip",false)
	await tap(KEY_R)
	t.check(home.d.circuits.Strip==1,"wall dimmer advances from level three to one")
	await approach(Vector3(3.99,.01,-.15),Vector3(3.36,1.23,-.34),"light_Floor")
	await scene(Vector3(8.54,.01,-.85),Vector3(4.8,1.1,1.73),"house-night-lounge")
	for key in home.lighting.CIRCUITS:
		if home.d.circuits[key]==0:home.lighting.change(key,false)
	room.clockwork.set_minute(946);room.apply_hour()
	await benchmark_walk(3,"house_fine_RT_walking")
	await benchmark_walk(1,"house_balanced_RT_walking")
	var mem:RefCounted=room.Memory.new()
	room.save_game();mem.restore()
	t.check(mem.data.home.meals==1 and mem.data.home.circuits.Strip==1 and mem.data.pose[0].x>3.32,"save household and cross-room pose")
	room.s.quality=3;room.configure_quality()
	room.guide.select(13);room.guide.open()
	await t.settle(5)
	await t.shot("house-handbook")
	room.guide.close()

func compare(tester,g) -> void:
	t=tester;room=g;home=g.home
	room.start_play();room.quiet_walk=true
	var mats:Dictionary=home.finishes.materials
	t.check(mats.Kilim.roughness>.95 and mats.Kilim.specular_mode==BaseMaterial3D.SPECULAR_DISABLED,"woven rug does not behave like gloss varnish")
	t.check(mats.Brushed.normal_enabled and mats.Brushed.anisotropy_enabled,"brushed sink and hood use directional highlights")
	t.check(mats.Glaze0.normal_enabled and mats.Glaze4.roughness>mats.Glaze0.roughness,"kitchen glaze has both microrelief and varied roughness")
	t.check(mats.Ceiling.normal_enabled and mats.Oak.ao_on_uv2,"ceiling relief and floor contact shadows survive scene import")
	room.clockwork.set_minute(890);room.apply_hour();room.clockwork.set_process(false)
	room.canopy.set_process(false);home.lighting.sample_day()
	for q:int in [0,3,2]:
		room.s.quality=q;room.configure_quality()
		if q==3 and room.quality_in_use==3:
			t.check(room.get_viewport().scaling_3d_mode!=Viewport.SCALING_3D_MODE_FSR2,"fine path tracing never uses the noisy FSR2 pairing")
		await scene(Vector3(8.32,.01,-1.02),Vector3(4.65,1.16,1.59),"look-living-%d"%q)
		await scene(Vector3(7.78,.01,-1.85),Vector3(5.82,1.17,-4.60),"look-kitchen-%d"%q)
		print("QA LOOK ",q," rtmode=",room.env.get("rtgi_mode")," GPU=",room.budget.gpu)
	room.s.quality=3;room.configure_quality()
	room.env.set("rtgi_mode",1)
	room.env.set("rtgi_fpt_reference",false)
	await scene(Vector3(8.32,.01,-1.02),Vector3(4.65,1.16,1.59),"look-living-fastpath")
	await scene(Vector3(7.78,.01,-1.85),Vector3(5.82,1.17,-4.60),"look-kitchen-fastpath")
	# Photograph sheltered vs rain-exposed deck without changing the profile.
	room.s.quality=0;room.configure_quality()
	var porch=home.loggia
	room.air.set_process(false)
	room.s.weather=0;room.air.rainfall=0.;room.air.update_appearance()
	porch.tick(.2)
	t.check(not porch.impacts.visible,"dry weather skips the deck rain draw")
	room.s.weather=1;room.air.rainfall=1.;room.air.update_appearance();room.apply_hour()
	porch.tick(.2)
	t.check(porch.impacts.visible and porch.impacts.multimesh.instance_count==34,"rain splashes are one instanced draw in wet weather")
	t.check(porch.impacts.multimesh.mesh.material.get_shader_parameter("wetness")>.95,"rain strength drives deck impacts")
	await scene(Vector3(6.32,.008,3.73),Vector3(6.76,.15,4.51),"look-wet-loggia")
