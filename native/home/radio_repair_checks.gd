extends RefCounted
func signal_active(radio) -> bool:
	return radio.broadcast.stream!=null and (DisplayServer.get_name()=="headless" or radio.broadcast.playing)

func run(t,g) -> void:
	g.start_play()
	g.s.quality=0;g.configure_quality()
	var h=g.home
	var radio=h.radio_repair
	var keys=preload("res://home/home_checks.gd").new()
	keys.t=t;keys.room=g;keys.home=h
	await t.face(Vector3(5.93,.01,.99),radio.knob.global_position+Vector3.UP*.016)
	await t.settle(5);g.update_target()
	t.check(g.action_id=="home_radio_knob","find the real loose radio dial near the books")
	if g.action_id!="home_radio_knob":return
	await keys.tap(KEY_E)
	t.check(radio.holding() and not radio.fitted.visible,"the player holds the real loose knob before repair")
	for p:Vector3 in [Vector3(5.91,0.,2.42),Vector3(7.59,0.,2.54)]:
		if not await keys.walk_to(p,4.):
			t.check(false,"cross the lounge with the recovered part");return
	t.check(radio.holding(),"carry the found part to the receiver")
	await t.face(g.player.position,radio.cabinet.to_global(Vector3(0.,0.,.10)))
	await keys.tap(KEY_F)
	t.check(bool(radio.data.fitted) and radio.fitted.visible and not radio.knob.visible and not radio.holding(),"F installs the dial without duplicating the loose knob")
	if not bool(radio.data.fitted):return
	await keys.tap(KEY_E)
	t.check(radio.power and radio.station<0,"E powers the installed receiver on the initially empty frequency")
	await keys.tap(KEY_R)
	await g.get_tree().create_timer(.30).timeout
	t.check(radio.station==1 and signal_active(radio) and absf(radio.needle.position.x-.059)<.003,"R finds courtyard audio and moves the physical dial")
	await keys.tap(KEY_R)
	t.check(radio.station<0 and not radio.broadcast.playing,"the empty frequency in between is silent")
	await keys.tap(KEY_R)
	await g.get_tree().create_timer(.30).timeout
	t.check(radio.station==3 and signal_active(radio) and absf(radio.needle.position.x-.099)<.003,"the harbour station locks on a distinct frequency")
	if DisplayServer.get_name()!="headless":await t.shot("house-radio-harbour")
	await keys.tap(KEY_E)
	t.check(not radio.power and not radio.broadcast.playing,"the receiver's power switch stops playback")
	var memory:RefCounted=g.Memory.new()
	g.save_game();memory.restore()
	var saved:Dictionary=memory.data.home.radio_repair
	t.check(saved.fitted and int(saved.band)==3 and int(saved.heard)==3,"the fitting, tuning and both received stations survive save/read")
