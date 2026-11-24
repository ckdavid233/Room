extends RefCounted

func key(room,k:int) -> void:
	var e:=InputEventKey.new()
	e.physical_keycode=k
	e.pressed=true
	room._unhandled_input(e)

func run(t,room,returning:bool) -> void:
	room.start_play()
	var m=room.rolls
	if not returning:
		room.command("quality_0")
		await t.face(Vector3(.69,.015,1.75),m.to_global(Vector3(0,.088,0)))
		key(room,KEY_E)
		key(room,KEY_3)
		key(room,KEY_E)
		key(room,KEY_P)
		await t.face(Vector3(-.68,.015,.99),Vector3(-3.12,1.63,-.27))
		key(room,KEY_F)
		while room.saving_photo:await t.settle(1)
		key(room,KEY_P)
		room.clockwork.shift_alarm(31)
		room.save_game()
		room.save_game()
		t.check(m.current.stock==2 and m.current.frames.size()==1 and not m.current.ready,"first session leaves one undeveloped 800-speed frame and winds the alarm")
		return
	t.check(m.armed() and m.current.stock==2 and m.current.frames.size()==1 and not m.current.ready,"a second process restores the latched shutter and ISO from the backup save")
	if not m.armed():return
	t.check(FileAccess.file_exists(m.progress_dir(m.current,m.current.frames[0].files[0])) and room.state.photo_files().is_empty(),"latent image survives while the instant album remains empty")
	t.check(room.player.position.distance_to(Vector3(-.68,.015,.99))<.13,"the player returns to the saved position")
	await t.face(Vector3(.69,.015,1.75),m.to_global(Vector3(0,.088,0)))
	key(room,KEY_E)
	key(room,KEY_U)
	key(room,KEY_E)
	await t.get_tree().create_timer(4.6).timeout
	key(room,KEY_E)
	var deadline:=Time.get_ticks_msec()+14000
	while m.data.library.is_empty() and Time.get_ticks_msec()<deadline:await t.settle(1)
	t.check(m.data.library.size()==1 and room.state.photo_files().size()==1,"the reopened cartridge develops its original frame and regenerates a healthy primary save")
