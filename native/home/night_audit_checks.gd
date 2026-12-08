extends SceneTree
## Actual room and separate-world interaction proof; requires isolated QA save.
const RoomScene=preload("res://room.tscn")
const Audit=preload("res://home/night_audit.gd")
var fail:=PackedStringArray()
var tests:=0

func _initialize() -> void:
	call_deferred("run")

func check(ok:bool,label:String) -> void:
	tests+=1
	if not ok:fail.append(label)

func trigger(audit,key:int) -> void:
	var e:=InputEventKey.new()
	e.pressed=true
	e.physical_keycode=key
	audit.handle(e)

func aim(audit,at:Vector3,look:Vector3) -> void:
	audit.player.position=at
	audit.player.velocity=Vector3.ZERO
	audit.camera.look_at(look)
	audit.yaw=audit.camera.rotation.y
	audit.pitch=audit.camera.rotation.x
	await physics_frame

func run() -> void:
	if not OS.get_cmdline_user_args().has("--qa") or not OS.get_cmdline_user_args().has("--study") or OS.get_environment("AFTERLIGHT_QA_DIR").is_empty():
		push_error("Requires --qa --study and a fresh QA path")
		quit(2)
		return
	var room=RoomScene.instantiate()
	root.add_child(room)
	for i in 1800:
		if room.ready_for_play or room.load_failed:break
		await create_timer(.02).timeout
	if not room.ready_for_play:
		push_error("Real Room failed to bootstrap")
		quit(1)
		return
	room.start_play()
	var old_pose:Transform3D=room.player.transform
	var old_save:String=var_to_str(room.s)
	var old_mode:Node.ProcessMode=room.process_mode
	var old_render:bool=root.disable_3d
	var audit:Node=room.get("night_audit")
	if audit==null:
		audit=Audit.new()
		room.add_child(audit)
		audit.setup(room)
	room.enter_computer()
	audit.open()
	await physics_frame
	check(audit.active and room.mode=="night_audit","launch enters night audit")
	check(root.disable_3d and room.process_mode==Node.PROCESS_MODE_DISABLED and audit.can_process(),"original room is frozen and its 3D pass disabled")
	check(audit.view.world_3d!=room.get_world_3d() and audit.geometry.size()>100,"separate rendering and more than one hundred real shell instances")
	check(audit.player.get_world_3d()==audit.view.world_3d,"walking body lives inside private physics world")
	check(audit.found.is_empty() and not audit.targets[-1].visible,"completion is locked before clues")
	trigger(audit,KEY_F)
	check(not audit.lamp.visible,"F toggles flashlight")
	trigger(audit,KEY_F)
	check(audit.lamp.visible,"F toggles flashlight back")
	await aim(audit,Vector3(2.68,.035,-1.18),Vector3(4.15,1.0,-1.18))
	audit.focus_paused=true
	for i in 62:
		audit.advance_movement(Vector3(0.,0.,-1.),1./60.)
		await physics_frame
	audit.focus_paused=false
	check(audit.player.position.x>3.55,"bedroom doorway opens and is physically traversable")
	var positions:=[Vector3(.37,.033,-1.14),Vector3(5.61,.033,-4.14),Vector3(7.66,.033,1.67)]
	for i in range(2):
		await aim(audit,positions[i],Audit.CLUES[i].at)
		check(audit.pick_target()==i,"record is readable from a walkable stand "+str(i))
		trigger(audit,KEY_E)
		check(audit.found.has(i),"E records clue "+str(i))
	check(audit.threat.visible and not audit.restored and audit.goal_index()==4,"the kitchen event cuts the power and opens a new breaker route")
	await create_timer(.65).timeout
	check(audit.room_lights[0].light_energy<.27 and audit.emergency.light_energy<.01,"the isolated scene really changes lighting during the outage")
	var launched:Vector3=audit.threat.position
	await create_timer(1.45).timeout
	check(audit.threat.position.distance_to(launched)>.25,"the silhouette begins moving from its distant start under live physics")
	# Put both actors on a clear section of the east aisle to test a
	# reproducible encounter; protection and retreat use the gameplay tick.
	audit.set_physics_process(false)
	audit.threat.position=Vector3(8.33,.04,.13)
	await aim(audit,Vector3(7.52,.035,.13),Vector3(8.33,1.41,.13))
	check(audit.echo_status.visible,"echo counterplay has an on-screen cue without audio")
	audit.advance_echo(3.0,true,false)
	check(audit.echo>Audit.ECHO_WARN and audit.echo_armed,"walking telegraphs the echo before the hunt")
	audit.advance_echo(2.0,true,false)
	check(audit.echo_hunt>4. and audit.echo_origin==audit.player.position,"ignored echo attracts the watcher to the actual last-known spot")
	audit.advance_echo(2.0,true,true)
	check(audit.echo<.25 and audit.echo_armed,"Shift walking cools echo before it can trigger again")
	audit.advance_echo(1.0,false,false)
	check(is_zero_approx(audit.echo),"stationary counterplay clears echo")
	var entry:=int(audit.entry_index)
	for i in Audit.ENTRY_POINTS.size():
		audit.entry_index=i
		audit.stage_break()
		var from_:Vector3=audit.threat.position
		var goal:=Vector3(4.16,.04,-1.18)
		check(from_==Audit.ENTRY_POINTS[i] and audit.route_to(goal).distance_to(from_)>.1,"each possible entry has a reachable first navigation leg: "+str(i))
	audit.entry_index=entry
	audit.threat.position=Vector3(8.33,.04,.13)
	var before:Vector3=audit.threat.position
	audit.threat_delay=0.
	audit.advance_watcher(.18)
	check(audit.stalled_by_light and audit.charge<1. and audit.threat.position==before,"aimed flashlight stalls a close threat and uses charge")
	trigger(audit,KEY_F)
	for i in 11:
		audit.advance_watcher(.10)
		if audit.fallbacks==1:break
	check(audit.fallbacks==1 and audit.player.position.distance_to(Audit.RETREAT)<.045 and audit.found.size()==2,"unguarded contact returns to the bedroom checkpoint without losing earlier records")
	check(var_to_str(room.s)==old_save,"a failed audit does not change normal house state")
	check(is_zero_approx(audit.echo) and is_zero_approx(audit.echo_hunt),"checkpoint clears transient echo and leaves the bedroom safe")
	audit.set_physics_process(true)
	await aim(audit,positions[2],Audit.CLUES[2].at)
	trigger(audit,KEY_E)
	check(not audit.found.has(2),"the dark living room cannot be checked until the breaker is restored")
	await aim(audit,Vector3(4.12,.035,-1.65),Audit.PANEL)
	check(audit.pick_target()==4,"the physical breaker is aimable beside the bedroom door")
	trigger(audit,KEY_E)
	await create_timer(.43).timeout
	check(audit.restored and audit.emergency.light_energy>.16 and audit.goal_index()==2,"flipping the breaker restores limited light and unlocks the living room")
	check(audit.wall_imprint.visible and audit.imprint_ink.albedo_color.a>.10 and "表针声" in audit.report.text,"breaker reveals the authored shadow gradually with a textual sound cue")
	if OS.get_cmdline_user_args().has("--echo-shots") and DisplayServer.get_name()!="headless":
		await create_timer(.55).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(OS.get_environment("AFTERLIGHT_QA_DIR").path_join("night-breaker-imprint.jpg"),.92)
	await aim(audit,positions[2],Audit.CLUES[2].at)
	trigger(audit,KEY_E)
	check(audit.found.size()==3 and not audit.targets[-1].visible and audit.goal_index()==Audit.ESCAPE_CHOICE,"the living-room event starts a second act instead of unlocking the computer")
	await create_timer(.79).timeout
	print("NIGHT ESCAPE closed=",audit.exit_open_fraction," body=",is_instance_valid(audit.exit_door_actor)," mesh=",audit.exit_door_mesh.is_valid()," goal=",audit.goal_index()," setbacks=",audit.fallbacks)
	check(audit.exit_open_fraction<.08 and is_instance_valid(audit.exit_door_actor) and audit.exit_door_mesh.is_valid(),"the bedroom pocket door closes with both private collision and artwork")
	await aim(audit,Vector3(4.17,.035,-1.18),Vector3(2.2,1.02,-1.18))
	audit.focus_paused=true
	for i in 49:
		audit.advance_movement(Vector3(0.,0.,-1.),1./60.)
		await physics_frame
	audit.focus_paused=false
	check(audit.player.position.x>3.40,"the shut door physically blocks the original route")
	await aim(audit,Vector3(4.16,.035,-.87),Audit.LATCH)
	print("NIGHT LATCH target=",audit.pick_target()," reach=",audit.can_hold_latch()," goal=",audit.goal_index()," setbacks=",audit.fallbacks)
	check(audit.pick_target()==Audit.MANUAL,"the nearby manual release can be aimed")
	trigger(audit,KEY_E)
	await create_timer(.36).timeout
	var release_key:=InputEventKey.new()
	release_key.physical_keycode=KEY_E
	release_key.pressed=false
	audit.handle(release_key)
	await create_timer(.32).timeout
	check(audit.escape_waiting() and not audit.manual_pressed and audit.manual_time<.07,"letting go early does not bypass the manual latch")
	trigger(audit,KEY_E)
	await create_timer(2.12).timeout
	check(audit.escape_route=="手动门闩" and audit.exit_open_fraction>.16,"holding E at the latch releases and opens the real obstruction")
	await create_timer(.64).timeout
	check(audit.exit_open_fraction>.95 and audit.targets[-1].visible,"the reopened door permits returning to the computer")
	await aim(audit,Vector3(1.62,.033,-.95),Audit.DESK)
	check(audit.pick_target()==3,"computer can be reached and aimed")
	trigger(audit,KEY_E)
	check(not audit.active and room.mode=="computer","E returns to original computer after all clues")
	check(room.process_mode==old_mode and root.disable_3d==old_render and room.player.transform==old_pose,"restores original viewport, transforms and processing")
	check(var_to_str(room.s)==old_save,"night session did not alter the normal save dictionary")
	await process_frame
	audit.open()
	await physics_frame
	check(audit.entry_index!=entry,"sequential playthroughs enter the aisle from different points")
	# Aim at the real remote relay and trigger the same E interaction as a player.
	audit.set_physics_process(false)
	audit.found={0:true,1:true,2:true}
	audit.restored=true
	audit.second_watch()
	for i in 60:audit.advance_escape(1./60.)
	await aim(audit,Vector3(6.98,.035,-4.13),Audit.RELAY)
	check(audit.pick_target()==Audit.REMOTE,"alternate kitchen relay can be physically aimed")
	trigger(audit,KEY_E)
	for i in 60:audit.advance_escape(1./60.)
	check(audit.escape_route=="厨房继电器" and audit.exit_open_fraction>.95,"remote route reopens the same door with no manual hold")
	audit._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(audit.focus_paused,"focus loss pauses control")
	trigger(audit,KEY_ESCAPE)
	check(not audit.active and room.mode=="computer","Escape is available even after losing focus")
	for label in fail:push_error(label)
	print("Night Audit: ",tests-fail.size(),"/",tests," passed")
	room.queue_free()
	await process_frame
	quit(0 if fail.is_empty() else 1)
