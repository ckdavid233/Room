extends RefCounted

func run(t,room) -> void:
	room.start_play()
	room.clockwork.data.speed=0
	var drive=preload("res://home/home_checks.gd").new()
	drive.t=t
	drive.room=room
	drive.home=room.home
	await t.face(Vector3(1.65,.01,-1.12),Vector3(1.75,1.17,-2.47))
	await drive.tap(KEY_E)
	t.check(room.mode=="computer","bedroom desk opens the same computer")
	if room.mode!="computer":return
	var session:=var_to_str(room.s)
	var panel=room.terminal
	var game=panel.arcade
	await drive.tap(KEY_M)
	t.check(panel.page==panel.Page.ARCADE,"desktop M opens Pulse Arcade")
	await drive.tap(KEY_F2)
	await t.settle(8)
	if DisplayServer.get_name()!="headless":await t.shot("arcade-attract")
	await drive.tap(KEY_ENTER)
	await drive.wait_real(1.25)
	t.check(game.wave==1 and game.enemies.size()==4,"Enter starts the first wave")
	if DisplayServer.get_name()!="headless":await t.shot("arcade-first-wave")
	await drive.tap(KEY_RIGHT)
	t.check(game.pulses.size()>0 or game.score>0,"arrow key fires a live pulse")
	await drive.tap(KEY_SHIFT)
	t.check(game.dash_wait>0.,"Shift activates dash")
	await drive.tap(KEY_P)
	var stopped:float=game.clock
	await t.settle(12)
	t.check(game.clock==stopped,"P pauses live simulation")
	await drive.tap(KEY_BACKSPACE)
	t.check(panel.page==panel.Page.DESKTOP and not panel.is_processing(),"Backspace exits arcade and stops processing")
	await drive.tap(KEY_ESCAPE)
	t.check(room.mode=="play" and var_to_str(room.s)==session,"Esc returns to identical apartment save")
