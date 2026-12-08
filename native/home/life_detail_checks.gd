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
	await preload("res://home/night_echo_checks.gd").new().run(t,room)
