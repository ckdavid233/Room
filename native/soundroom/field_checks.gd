extends RefCounted

func key(room,code:int) -> void:
	var e:=InputEventKey.new()
	e.physical_keycode=code
	e.pressed=true
	room._unhandled_input(e)
	await room.get_tree().process_frame

func wait_for(room,seconds:float) -> void:
	await room.get_tree().create_timer(seconds).timeout

func run(t,room) -> void:
	room.start_play()
	var tape=room.tape
	var air=room.air
	room.s.vinyl=false
	room.music.stop()
	room.s.quality=1
	room.configure_quality()
	room.s.forecast=2
	room.sleep_to(1)
	await wait_for(room,2.25)
	t.check(room.mode=="play" and room.s.weather==1 and air.rainfall>.75,"rain forecast and wake-up transition")
	await t.face(Vector3(-2.35,.02,.84),Vector3(-3.008,1.49,1.21))
	t.check(room.action_id=="transom","brass window latch is reachable")
	if room.action_id=="transom":await key(room,KEY_E)
	await wait_for(room,1.0)
	t.check(room.s.vent and air.transom.rotation.z<-.36 and air.outside_bus.cutoff_hz>6800,"vent physically opens and changes outdoor low-pass")
	t.check(air.showers.visible and air.glass[0].visible and air.rain_sound.playing,"wet window, rain instances and spatial rain active")
	await t.face(Vector3(-1.94,.02,.63),Vector3(-3.29,1.73,-.14))
	await t.settle(15)
	await t.shot("16-rain-on-glass")
	await t.measure_frames("wet_window")
	await t.face(Vector3(-.82,.02,1.66),tape.AT+Vector3.UP*.02)
	t.check(room.action_id=="recorder" and tape.reels.size()==2,"desk recorder has a hit volume and two independent spools")
	await t.shot("17-field-recorder")
	if room.action_id!="recorder":return
	await key(room,KEY_E)
	t.check(room.s.recorder and not tape.device.visible,"recorder moves from its felt cradle to player's belt")
	await key(room,KEY_V)
	t.check(tape.is_recording and tape.effect.is_recording_active(),"V engages the native record transport")
	room.sfx("linen",room.camera.position+Vector3(-.4,-.2,0))
	await wait_for(room,.8)
	room.sfx("shutter",room.camera.position+Vector3(.24,-.2,-.2))
	await wait_for(room,1.7)
	await key(room,KEY_V)
	t.check(not tape.is_recording and tape.current().size()>0,"stop writes playable capture and indexes the take")
	var row:Dictionary=tape.current()
	if row.is_empty():return
	var path:String=tape.folder.path_join(row.file)
	var wav:=AudioStreamWAV.load_from_file(path)
	var peak:=0.
	for value in row.wave:peak=maxf(peak,value)
	t.check(wav and wav.stereo and wav.get_length()>1.8 and peak>.005,"actual stereo WAV contains recorded energy")
	await t.face(Vector3(1.23,.02,-1.12),room.vec(room.meta.screenView.lookAt))
	await key(room,KEY_E)
	await key(room,KEY_V)
	t.check(room.terminal.page==room.terminal.Page.TAPES,"V opens the computer sound editor from its desktop")
	await key(room,KEY_UP)
	await key(room,KEY_TAB)
	await key(room,KEY_DOWN)
	t.check(is_equal_approx(row["in"],.25) and is_equal_approx(row["out"],row.seconds-.25),"non-destructive frame-accurate trim from PC controls")
	var sample:AudioStreamWAV=tape.trimmed_copy(row)
	t.check(sample and absf(sample.get_length()-(row.seconds-.50))<.002,"exported soundtrack has measured trimmed length")
	await key(room,KEY_SPACE)
	t.check(tape.player.playing and tape.playing==row.file,"actual tape plays through in-room monitor speaker")
	await key(room,KEY_ENTER)
	t.check(room.s.score_file==row.file,"take assigned as edition soundtrack")
	await t.shot("18-sound-edit")
	room.leave_computer()
	await wait_for(room,3.)
	t.check(not tape.player.playing,"tape transport automatically stops at its out point")
	await t.face(Vector3(-.57,.02,1.08),Vector3(.08,.59,2.02))
	t.check(room.action_id=="lounge","lounge chair has reachable seat")
	await key(room,KEY_E)
	await wait_for(room,.52)
	t.check(room.mode=="seat" and room.camera.position.distance_to(room.reading.position)<.015,"sitting moves to lounge cushion")
	await key(room,KEY_TAB)
	t.check(room.reading.quiet,"reading seat quiet mode")
	await key(room,KEY_E)
	t.check(room.mode=="play" and not room.reading.active,"standing restores walking camera")
	var restored=room.Memory.new()
	restored.restore()
	t.check(restored.data.takes.size()>0 and restored.data.score_file==row.file and restored.data.vent,"tapes, selected soundtrack and vent survive loading save")
