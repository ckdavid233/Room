extends RefCounted

func key(room,code:int) -> void:
	var e:=InputEventKey.new()
	e.pressed=true
	e.physical_keycode=code
	room._unhandled_input(e)

func run(t,room) -> void:
	room.start_play()
	await t.face(Vector3(2.10,.02,.36),Vector3(2.92,.84,.19))
	t.check(room.action_id=="record","standing listener can reach turntable controls")
	if room.action_id!="record":return
	key(room,KEY_T)
	var d=room.deck
	t.check(room.mode=="turntable" and d.lp.visible and not room.record_pivot.visible,"detail view uses the playable pressing and arm")
	await t.settle(15)
	await t.shot("30-turntable")
	var location:Vector3=d.to_global(Vector3(d.SPINDLE.x-.099,.089,d.SPINDLE.y))
	var position:Vector2=room.camera.unproject_position(location)
	var click:=InputEventMouseButton.new()
	click.position=position
	click.pressed=true
	click.button_index=MOUSE_BUTTON_LEFT
	room._unhandled_input(click)
	await room.get_tree().create_timer(.47).timeout
	t.check(room.music.playing and absf(d.progress()-.5227)<.045 and not d.lifted,"clicking a measured groove seeks the real audio stream")
	var tip:Vector3=d.arm.to_global(Vector3(0,-.0245,.213))
	var center:Vector3=d.lp.global_position
	var radius:=Vector2(tip.x-center.x,tip.z-center.z).length()
	print("QA GROOVE actual=",radius," target=",d.radius_for(d.progress())," tipY=",tip.y-center.y)
	t.check(absf(radius-d.radius_for(d.progress()))<.008,"physical stylus follows the groove that is heard")
	key(room,KEY_Q)
	await room.get_tree().create_timer(.48).timeout
	t.check(absf(room.music.pitch_scale-1.35)<.003 and d.rpm>44.5,"45 rpm changes both pitch and measured platter rotation")
	key(room,KEY_SPACE)
	var mark:float=d.playhead
	await room.get_tree().create_timer(.30).timeout
	t.check(d.lifted and not room.music.playing and absf(d.playhead-mark)<.025,"cue lever raises the needle and keeps the current groove")
	key(room,KEY_R)
	await room.get_tree().create_timer(.40).timeout
	t.check(d.lp.position.y>d.disc_height+.11 and d.flipping>0.,"record clears the spindle while turning over")
	await room.get_tree().create_timer(.84).timeout
	t.check(room.s.record_side==1 and absf(d.face_angle-PI)<.001 and d.playhead==0 and d.lifted,"B pressing faces up and the previous playhead resets")
	key(room,KEY_SPACE)
	await room.get_tree().create_timer(.58).timeout
	t.check(room.music.playing and room.music.stream==room.sounds.ferry_side_b,"lowering on side B starts its own recording")
	key(room,KEY_Q)
	await t.shot("31-playing-side-b")
	key(room,KEY_E)
	var disk=room.Memory.new()
	disk.restore()
	t.check(room.mode=="play" and disk.data.record_side==1 and disk.data.deck.time>0 and not disk.data.deck.cue,"leaving the deck saves side, speed, cue state and playhead")
