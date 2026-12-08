extends RefCounted

func tap(t,code:Key) -> void:
	var e:=InputEventKey.new()
	e.physical_keycode=code
	e.pressed=true
	Input.parse_input_event(e)
	await t.settle(2)
	e=e.duplicate()
	e.pressed=false
	Input.parse_input_event(e)
	await t.settle(2)

func aim(audit,at:Vector3,target:Vector3) -> void:
	audit.player.position=at
	audit.player.velocity=Vector3.ZERO
	audit.camera.look_at(target)
	audit.yaw=audit.camera.rotation.y
	audit.pitch=audit.camera.rotation.x

func run(t,room) -> void:
	room.start_play()
	room.quiet_walk=false
	room.clockwork.data.speed=0
	var kitchen=room.home.kitchen
	var household=room.home.household
	var breakfast_stage:Dictionary=room.home.d
	breakfast_stage.stage="served"
	breakfast_stage.result="全熟"
	household.dock(Vector3(5.1974,.941,-3.2231))
	kitchen.refresh()
	t.check(room.home.breakfast_board_hit.collision_layer==0,"breakfast no longer targets the board after cooking")
	t.check(household.recover_buried_breakfast(),"legacy served plate inside cutting board is recovered")
	await t.face(Vector3(6.82,.01,-2.78),Vector3(6.03,.98,-3.15))
	await t.settle(5)
	t.check(room.action_id=="home_plate","recovered plate is reachable through the standard ray")
	await tap(t,KEY_E)
	t.check(breakfast_stage.stage=="dish","E eats the recovered meal and advances to washing")
	var corner=room.diy_corner
	await t.face(Vector3(7.65,.02,.25),Vector3(6.64,.46,.90))
	await tap(t,KEY_B)
	await t.settle(4)
	t.check(room.mode=="diy" and corner.active and corner.valid,"B opens a valid physical tabletop preview")
	if corner.active:
		await t.shot("life-diy-preview")
		await tap(t,KEY_ENTER)
		t.check(corner.entries.size()==1 and corner.bodies.size()==1,"Enter adds a solid decor body")
		await tap(t,KEY_ENTER)
		t.check(corner.entries.size()==1 and not corner.valid,"overlap rejects duplicate placement")
		await tap(t,KEY_Z)
		t.check(corner.entries.is_empty(),"Z undoes the last decor body")
		await tap(t,KEY_ESCAPE)
	t.check(room.mode=="play" and not corner.active,"Esc leaves tabletop DIY")
	var bath=room.home.washroom_life
	await t.face(Vector3(2.42,.006,-4.37),bath.BOWL)
	await t.settle(5)
	t.check(room.action_id=="home_toilet","normal player ray sees the toilet")
	await tap(t,KEY_E)
	await room.get_tree().create_timer(.55).timeout
	t.check(room.mode=="home_sofa" and room.home.seat_kind=="toilet","toilet has a seated view")
	await tap(t,KEY_ESCAPE)
	await room.get_tree().create_timer(.62).timeout
	await t.face(Vector3(2.42,.006,-4.48),bath.BUTTON)
	await tap(t,KEY_E)
	t.check(bath.flushes==1,"flush button operates the cistern")
	await t.face(Vector3(1.77,.006,-3.87),bath.TAP)
	await tap(t,KEY_E)
	await room.get_tree().create_timer(.35).timeout
	t.check(bath.washing and bath.flow.visible,"bathroom basin has its independent visible stream")
	await t.shot("life-washroom")
	await room.get_tree().create_timer(3.).timeout
	t.check(not bath.washing and bath.washes==1 and not bath.flow.visible,"finished washing stops the flow")
	await t.face(Vector3(1.65,.01,-1.12),Vector3(1.75,1.17,-2.47))
	await tap(t,KEY_E)
	t.check(room.mode=="computer","normal desk interaction opens the computer")
	if room.mode!="computer":return
	await tap(t,KEY_Y)
	t.check(room.terminal.page==room.terminal.Page.NIGHT_AUDIT and not room.night_audit.active,"computer Y opens an opt-in briefing, not the mode")
	var normal_pose:Transform3D=room.player.transform
	var normal_state:String=var_to_str(room.s)
	await tap(t,KEY_ENTER)
	var audit=room.night_audit
	t.check(room.mode=="night_audit" and audit.active,"Enter launches the green-lit computer's independent night scene")
	if not audit.active:return
	t.check(audit.view.world_3d!=room.get_world_3d() and room.get_viewport().disable_3d,"night session uses its own active world and disables the ordinary 3D pass")
	await t.settle(12)
	await t.shot("life-night-entry")
	var stands:=[Vector3(.37,.033,-1.14),Vector3(5.61,.033,-4.14),Vector3(7.66,.033,1.67)]
	for i in range(2):
		aim(audit,stands[i],audit.CLUES[i].at)
		await t.settle(4)
		await tap(t,KEY_E)
		t.check(audit.found.has(i),"night records clue %d through regular input"%(i+1))
	t.check(audit.threat.visible and not audit.restored,"the kitchen outage releases the live threat")
	await t.shot("life-night-clue")
	aim(audit,Vector3(4.12,.035,-1.65),audit.PANEL)
	await t.settle(4)
	await tap(t,KEY_E)
	t.check(audit.restored,"ordinary E resets the emergency breaker")
	var at_breaker:Vector3=audit.player.position
	aim(audit,at_breaker,audit.IMPRINT_AT+Vector3.UP*1.17)
	await room.get_tree().create_timer(.78).timeout
	t.check(audit.wall_imprint.visible and audit.imprint_ink.albedo_color.a>.26,"the breaker reveals a quiet silhouette without a forced cut")
	await t.shot("life-night-breaker")
	aim(audit,stands[2],audit.CLUES[2].at)
	await t.settle(4)
	await tap(t,KEY_E)
	t.check(audit.found.has(2) and audit.escape_waiting(),"the final living room clue locks the bedroom and starts the escape choice")
	await room.get_tree().create_timer(.73).timeout
	await t.shot("life-night-living")
	aim(audit,Vector3(6.98,.034,-4.30),audit.RELAY)
	await t.settle(4)
	t.check(audit.pick_target()==audit.REMOTE,"the alternate kitchen relay is reachable with a real view ray")
	await tap(t,KEY_E)
	await room.get_tree().create_timer(.72).timeout
	t.check(audit.escape_route=="厨房继电器" and audit.exit_open_fraction>.95,"the detour reopens the physical bedroom door")
	await t.shot("life-night-relay")
	aim(audit,Vector3(1.62,.033,-.95),audit.DESK)
	await t.settle(4)
	await tap(t,KEY_E)
	t.check(not audit.active and room.mode=="computer","three clues permit returning to the same computer")
	t.check(room.player.transform==normal_pose and var_to_str(room.s)==normal_state,"return preserves normal player pose and residential state")
	if audit.active:
		audit.close()
		return
	await tap(t,KEY_ENTER)
	t.check(audit.active,"night audit may be opened again")
	await tap(t,KEY_ESCAPE)
	t.check(not audit.active and room.mode=="computer","Escape exits immediately without completing clues")