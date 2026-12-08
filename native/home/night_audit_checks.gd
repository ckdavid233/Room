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
	audit.set_physics_process(true)
	await aim(audit,positions[2],Audit.CLUES[2].at)
	trigger(audit,KEY_E)
	check(not audit.found.has(2),"the dark living room cannot be checked until the breaker is restored")
	await aim(audit,Vector3(4.12,.035,-1.65),Audit.PANEL)
	check(audit.pick_target()==4,"the physical breaker is aimable beside the bedroom door")
	trigger(audit,KEY_E)
	await create_timer(.43).timeout
	check(audit.restored and audit.emergency.light_energy>.16 and audit.goal_index()==2,"flipping the breaker restores limited light and unlocks the living room")
	await aim(audit,positions[2],Audit.CLUES[2].at)
	trigger(audit,KEY_E)
	check(audit.found.size()==3 and audit.targets[-1].visible,"living room after recovery unlocks the computer")
	await aim(audit,Vector3(1.62,.033,-.95),Audit.DESK)
	check(audit.pick_target()==3,"computer can be reached and aimed")
	trigger(audit,KEY_E)
	check(not audit.active and room.mode=="computer","E returns to original computer after all clues")
	check(room.process_mode==old_mode and root.disable_3d==old_render and room.player.transform==old_pose,"restores original viewport, transforms and processing")
	check(var_to_str(room.s)==old_save,"night session did not alter the normal save dictionary")
	await process_frame
	audit.open()
	await physics_frame
	audit._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(audit.focus_paused,"focus loss pauses control")
	trigger(audit,KEY_ESCAPE)
	check(not audit.active and room.mode=="computer","Escape is available even after losing focus")
	for label in fail:push_error(label)
	print("Night Audit: ",tests-fail.size(),"/",tests," passed")
	room.queue_free()
	await process_frame
	quit(0 if fail.is_empty() else 1)
