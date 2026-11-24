extends RefCounted
func key(room,k:int) -> void:
	var e:=InputEventKey.new()
	e.physical_keycode=k
	e.pressed=true
	room._unhandled_input(e)

func run(t,room) -> void:
	room.start_play()
	var c=room.clockwork
	await t.face(Vector3(-2.62,.015,-1.72),c.to_global(Vector3(0,.093,.03)))
	await t.settle(15)
	t.check(room.action_id=="clockwork","bedside winding clock can be reached above the real clothbound books")
	key(room,KEY_E)
	await t.settle(12)
	t.check(room.mode=="clockwork","E examines the brass winding clock")
	var before:int=c.alarm_at
	var from:Vector3=c.to_global(Vector3(0,.091+.048,.038))
	var to:Vector3=c.to_global(Vector3(.048,.091,.038))
	var press:=InputEventMouseButton.new()
	press.button_index=MOUSE_BUTTON_LEFT
	press.pressed=true
	press.position=room.camera.unproject_position(from)
	room._unhandled_input(press)
	var motion:=InputEventMouseMotion.new()
	motion.position=room.camera.unproject_position(to)
	room._unhandled_input(motion)
	press.pressed=false
	room._unhandled_input(press)
	t.check(absi(posmod(c.alarm_at-before,1440)-180)<=1 and c.data.armed,"a quarter turn physically advances the alarm hand three hours")
	key(room,KEY_A)
	key(room,KEY_RIGHT)
	await t.shot("41-nagisa-clock")
	key(room,KEY_SPACE)
	while room.in_transition:await t.settle(1)
	t.check(room.mode=="play" and c.ringing>0. and absf(c.minute-float(c.alarm_at))<.5,"sleep wakes at the minute on the actual dial and rings the twin bells")
	await t.face(Vector3(-2.62,.015,-1.72),c.to_global(Vector3(0,.093,.03)))
	key(room,KEY_R)
	t.check(c.ringing==0. and c.snooze_at>room.s.day*1440.+c.minute+4.8,"the stop lever snoozes the actual alarm five minutes")
	c.set_minute(c.minute+4.96)
	c.data.speed=2
	room.command("time_speed")
	await room.get_tree().create_timer(.44).timeout
	t.check(c.ringing>0.,"accelerated room time crosses the snooze deadline and rings again")
	c.silence()
	c.set_minute(1104.)
	room.apply_hour()
	var sun:Vector3=room.sun.position
	c.set_minute(1154.)
	room.apply_hour()
	await t.settle(9)
	t.check(sun.distance_to(room.sun.position)>.18 and c.solar.sky_mix>.12 and c.solar.sky_mix<.96,"during dusk the directional sun and registered panoramas interpolate between both exposures")
	room.player.position=room.START
	room.reset_overview()
	c.data.speed=0
	await t.shot("42-blue-hour")
	var day:int=room.s.day
	c.set_minute(1439.95)
	c.data.speed=3
	await room.get_tree().create_timer(.37).timeout
	t.check(room.s.day==day+1 and c.minute<1. and room.terminal.clock_text==c.stamp,"midnight advances the date and the in-room computer reads the same clock")
	room.save_game()
	var loaded=room.Memory.new()
	loaded.restore()
	t.check(loaded.data.chronometer.alarm==c.alarm_at and absf(float(loaded.data.chronometer.minute)-c.minute)<.12,"alarm and room time survive reload")
