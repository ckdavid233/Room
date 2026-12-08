extends RefCounted

func shot(t,name_:String) -> void:
	if DisplayServer.get_name()!="headless":await t.shot(name_)

func key(room,code:int) -> void:
	var e:=InputEventKey.new()
	e.physical_keycode=code
	e.pressed=true
	room._unhandled_input(e)
	await room.get_tree().process_frame

func sail(nav,waypoint:Vector2,finish_leg:=false) -> bool:
	var limit:=10800
	for frame in limit:
		var delta:Vector2=waypoint-nav.pos
		var length:=delta.length()
		if not finish_leg and length<.71:return true
		var desired:=atan2(delta.x,-delta.y)
		var difference:=angle_difference(nav.heading,desired)
		var wheel:=clampf(difference*2.0-nav.yaw_rate*.77,-1.,1.)
		var setting:=3 if length>4. else (2 if length>2.5 else 1)
		if absf(difference)>1.3:setting=0
		elif absf(difference)>.77:setting=mini(setting,1)
		var brake:=false
		if finish_leg and length<1.46:
			setting=0
			brake=true
			var quay:=deg_to_rad(float(nav.berths[nav.destination()].heading))
			if absf(angle_difference(nav.heading,quay+PI))<absf(angle_difference(nav.heading,quay)):quay+=PI
			wheel=clampf(angle_difference(nav.heading,quay)*3.-nav.yaw_rate*.35,-1.,1.)
			if nav.velocity.length()<.82 and nav.align_error()<.74:
				nav.dock()
				if nav.docking>0:return true
		if nav.throttle!=setting:nav.adjust(signi(setting-nav.throttle))
		nav.step(1./60.,wheel,brake)
	return false

func run(t,room) -> void:
	room.start_play()
	await t.face(Vector3(1.27,.02,-1.14),room.vec(room.meta.screenView.lookAt))
	await key(room,KEY_E)
	await key(room,KEY_N)
	var app=room.terminal.harbour
	t.check(room.mode=="computer" and app.active and app.view.world_3d!=room.get_world_3d(),"desktop launches a separate native 3D harbour on the monitor")
	if not app.active:return
	await t.settle(12)
	await shot(t,"24-harbour-timetable")
	await key(room,KEY_ENTER)
	var nav=app.nav
	t.check(app.stage=="sailing" and nav.destination()==1,"first scheduled ferry departs from the yard")
	await key(room,KEY_W)
	await room.get_tree().create_timer(.82).timeout
	t.check(nav.throttle==1 and nav.velocity.length()>.26 and app.motor.playing,"helm and spatial diesel move the hull through water")
	await key(room,KEY_C)
	await key(room,KEY_F2)
	await t.settle(10)
	t.check(app.scene.helm_station.visible and app.scene.camera.projection==Camera3D.PROJECTION_PERSPECTIVE and app.view.size.x>=1024,"flying bridge takes the helm in a higher-resolution computer view")
	t.check(absf(app.scene.lever.rotation.x+.36)<.01,"physical engine telegraph follows the running engine")
	var scene=app.scene
	t.check(scene.bearing_label.text.ends_with("°") and scene.range_guides.visible and scene.marked_berth==nav.destination(),"actual bridge shows live bearing and two physical lights at the next berth")
	t.check(scene.range_posts[0].position.distance_to(scene.range_posts[1].position)>1.4 and scene.water.get_shader_parameter("ranges_visible"),"the twin guides remain distinguishable with water glimmers")
	var clear:=true
	for pair in scene.BERTH_LIGHTS:
		for point:Vector2 in pair:
			for bank:Rect2 in nav.banks:
				if bank.grow(.15).has_point(point):clear=false
	t.check(clear,"guides stand in water, not inside any navigational bank")
	t.check(scene.bridge_lamp.visible and scene.bridge_lamp.get_world_3d()==app.view.world_3d,"amber lamp is local to the isolated bridge")
	await key(room,KEY_L)
	t.check(not scene.lamp_on and not scene.bridge_lamp.visible and not app.data.lamp,"L dims the instrument without cancelling the voyage")
	await shot(t,"59b-bridge-lamp-off")
	await key(room,KEY_L)
	t.check(scene.lamp_on and scene.bridge_lamp.visible and app.data.lamp and nav.throttle==1,"L relights on deck with the same helm and saved preference")
	await shot(t,"59-flying-bridge")
	await key(room,KEY_F2)
	await key(room,KEY_C)
	await key(room,KEY_M)
	t.check(app.chart,"full chart view can be toggled underway")
	await t.settle(10)
	t.check(not scene.bridge_lamp.visible and not scene.range_guides.visible,"chart hides the local lamp, leaving the original unobstructed map")
	await key(room,KEY_H)
	await key(room,KEY_P)
	var saved:Vector2=nav.pos
	await key(room,KEY_BACKSPACE)
	t.check(not app.active and not app.motor.playing and app.view.render_target_update_mode==SubViewport.UPDATE_DISABLED,"leaving the ferry stops nested rendering and sound")
	await key(room,KEY_N)
	await key(room,KEY_ENTER)
	t.check(nav.pos.distance_to(saved)<.14 and nav.throttle==1,"returning to the desktop game restores the moving ship")
	await shot(t,"25-night-crossing")
	# Follow the actual helm equations at a fixed 60 Hz, then hold station and
	# hand over mail with the same dock action used by the Space key.
	var nav_ok:=sail(nav,Vector2(-6.37,5.57)) and sail(nav,Vector2(-8.58,-1.18)) and sail(nav,nav.berth(1),true)
	if not nav_ok:print("QA NAV missed west pier ",nav.pos," heading=",nav.heading," speed=",nav.velocity)
	t.check(nav_ok,"complete an uninterrupted approach to West Gate using rudder and telegraph")
	if not nav_ok:return
	for i in 103:nav.step(1./60.,0,false)
	app.event()
	t.check(nav.delivered==1 and nav.destination()==2,"mooring hands off first mailbag and changes destination")
	await t.settle(8)
	t.check(scene.marked_berth==2 and scene.water.get_shader_parameter("range_a")==scene.BERTH_LIGHTS[2][0],"physical next-stop lights follow the same delivered route")
	nav_ok=sail(nav,Vector2(-5.1,-5.17)) and sail(nav,nav.berth(2),true)
	if not nav_ok:print("QA NAV missed glass pier ",nav.pos," heading=",nav.heading," speed=",nav.velocity)
	t.check(nav_ok,"navigate from West Gate to Glass Hall without teleporting")
	if not nav_ok:return
	for i in 103:nav.step(1./60.,0,false)
	app.event()
	t.check(app.stage=="manifest" and app.data.best[0].get("stars",0)>0 and app.data.resume.is_empty(),"completed service earns a graded persistent manifest")
	await t.settle(7)
	await shot(t,"26-ferry-receipt")
	room.leave_computer()
	# Dummy display can't produce the actual SubViewport receipt image/body.
	if DisplayServer.get_name()!="headless":
		t.check(app.ticket.tex!=null and app.ticket.body.collision_layer==1,"completed receipt becomes an inspectable physical desk ticket")
		await t.face(Vector3(2.51,.02,-1.42),app.ticket.global_position)
		t.check(room.action_id=="harbour_ticket","room ray reaches newly issued ticket")
		if room.action_id=="harbour_ticket":room.interact()
		t.check(room.mode=="harbour_ticket" and app.ticket.overlay.visible,"physical ticket opens the original printed receipt")
		app.ticket.close()
	var progress=room.Memory.new()
	progress.restore()
	t.check(progress.data.harbour.best[0].get("stars",0)>0 and progress.data.harbour.post.get("route",-1)==0,"voyage and ticket survive disk reload")
	for route in [1,2]:
		var replay=preload("res://harbour/navigation.gd").new()
		replay.setup()
		replay.reset(route)
		var success:=finish_service(replay)
		print("QA SERVICE route=",route," delivered=",replay.delivered," position=",replay.pos," hull contacts=",replay.bumps," elapsed=",replay.time)
		t.check(success and replay.finish and replay.delivered==replay.STOPS[route].size(),"all scheduled berths can be served on route "+str(route+1)+" through the normal hull simulation")


	# A readable night bridge is the most demanding visual case.
	if DisplayServer.get_name()!="headless":
		await t.face(Vector3(1.27,.02,-1.14),room.vec(room.meta.screenView.lookAt))
		await key(room,KEY_E)
		await key(room,KEY_N)
		if app.selected!=2:await key(room,KEY_UP if app.selected==0 else KEY_DOWN)
		await key(room,KEY_ENTER)
		if not app.scene.aboard:await key(room,KEY_C)
		await key(room,KEY_F2)
		await room.get_tree().create_timer(.28).timeout
		t.check(app.nav.route==2 and app.scene.bridge_lamp.visible,"last crossing renders actual night weather with the bridge light")
		await shot(t,"59c-last-crossing-bridge")
		room.leave_computer()

func finish_service(nav) -> bool:
	for stop in nav.STOPS[nav.route]:
		var points:Array
		match int(stop):
			1:points=[Vector2(-6.37,5.57),Vector2(-8.58,-1.18)]
			2:
				if nav.pos.x< -6.:points=[Vector2(-5.1,-5.17)]
				elif nav.pos.x>6.:points=[Vector2(7.,-2.30),Vector2(4.28,-1.85),Vector2(1.71,-4.94)]
				else:points=[Vector2(.3,3.20),Vector2(1.70,-2.20),Vector2(1.70,-4.94)]
			3:points=[Vector2(-4.05,-3.77),Vector2(.2,-2.91),Vector2(4.14,-1.93),Vector2(8.84,-3.42)]
			_:points=[Vector2(3.20,1.88),Vector2(3.01,6.47)]
		for pt in points:
			if not sail(nav,pt):return false
		if not sail(nav,nav.berth(stop),true):return false
		for i in 103:nav.step(1./60.,0,false)
	return nav.finish
