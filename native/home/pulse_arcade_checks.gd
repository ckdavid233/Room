extends SceneTree
## Play from the normal Room scene in an isolated QA save.
const RoomScene=preload("res://room.tscn")
const Desktop=preload("res://terminal.gd")
const Pulse=preload("res://home/pulse_arcade.gd")
var failures:=PackedStringArray()
var checks:=0

func _initialize() -> void:
	call_deferred("run")

func test(ok:bool,reason:String) -> void:
	checks+=1
	if not ok:failures.append(reason)

func key(room,code:Key) -> void:
	var e:=InputEventKey.new()
	e.physical_keycode=code
	e.pressed=true
	room._unhandled_input(e)

func strike(game) -> bool:
	if game.enemies.is_empty():return false
	var first:Dictionary=game.enemies[0]
	for bot in game.enemies:bot.wait=9.
	first.wait=0.
	first.p=game.position+Vector2(48,0)
	first.speed=0.
	first.tempo=false
	var previous:int=game.enemies.size()
	var hp:int=first.hp
	for _hit in hp:
		game.cooldown=0.
		game.fire(Vector2.RIGHT)
		game.step(.04)
		game.step(.04)
	return game.enemies.size()==previous-1

func proof_picture(name:String) -> void:
	if not OS.get_cmdline_user_args().has("--pulse-shots"):return
	for i in 8:await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	if image==null or image.is_empty():
		test(false,"received visual screenshot "+name)
		return
	var file:=OS.get_environment("AFTERLIGHT_QA_DIR").path_join(name+".jpg")
	test(image.save_jpg(file,.92)==OK,"captured visual proof "+name)

func run() -> void:
	if OS.get_environment("AFTERLIGHT_QA_DIR").is_empty() or not OS.get_cmdline_user_args().has("--qa") or not OS.get_cmdline_user_args().has("--study"):
		push_error("Arcade proof requires --qa --study and a new QA path.")
		quit(2)
		return
	var room=RoomScene.instantiate()
	root.add_child(room)
	for i in 1200:
		if room.ready_for_play or room.load_failed:break
		await create_timer(.02).timeout
	if not room.ready_for_play:
		push_error("Room not ready")
		quit(1)
		return
	room.start_play()
	room.clockwork.data.speed=0
	room.enter_computer()
	var terminal=room.terminal
	var game=terminal.arcade
	var save_before:=var_to_str(room.s)
	key(room,KEY_M)
	test(terminal.page==terminal.Page.ARCADE and game.state==Pulse.State.ATTRACT,"M opens the arcade from the usual bedroom computer")
	if OS.get_cmdline_user_args().has("--pulse-shots"):
		key(room,KEY_F2)
		await proof_picture("pulse-arcade-attract")
	key(room,KEY_ENTER)
	test(game.state==Pulse.State.RUNNING and game.shield==3,"Enter starts from attract screen")
	var initial:Vector2=game.position
	game.step(.04,Vector2.RIGHT)
	test(game.position.x>initial.x,"player movement changes position in arena")
	var old_dash:Vector2=game.position
	key(room,KEY_SHIFT)
	game.step(.04)
	test(game.dash_wait>0. and game.position.distance_to(old_dash)>20. and game.immune>0.,"Shift activates dash and temporary protection")
	key(room,KEY_P)
	var paused_clock:float=game.clock
	game.step(.04)
	test(game.state==Pulse.State.PAUSED and game.clock==paused_clock,"P pauses simulation")
	key(room,KEY_P)
	game.position=Pulse.ARENA.get_center()
	game.dash_remaining=0.
	for i in 23:game.step(.045)
	test(game.wave==1 and game.enemies.size()==4,"first of five waves spawns actual geometric bots")
	await proof_picture("pulse-arcade-first-wave")
	terminal.pointer((game.position+Vector2(60,0))/Desktop.CANVAS)
	test(not game.pulses.is_empty() and game.face.x>.95,"normal mouse coordinates fire a visible pulse")
	var playable:=true
	for expected in range(1,6):
		test(game.wave==expected and game.enemies.size()==3+expected,"expected enemies on wave "+str(expected))
		var count:int=game.enemies.size()
		for j in count:
			var hit:=strike(game)
			playable=playable and hit
		for i in 23:game.step(.045)
	test(playable and game.state==Pulse.State.WON and game.score>3000,"pulse collisions award points, clear waves and reach summary")
	terminal._process(.016)
	var record:=ConfigFile.new()
	var read_result:=record.load(terminal.store_path)
	test(read_result==OK and int(record.get_value("arcade","pulse_best",0))==int(game.score),"completed score persists to isolated terminal data")
	key(room,KEY_ENTER)
	test(game.state==Pulse.State.RUNNING and game.score==0 and game.shield==3,"Enter starts a clean rematch")
	game.intermission=0.
	game.step(.016)
	game.immune=0.
	game.shield=1
	game.enemies[0].p=game.position
	game.enemies[0].wait=0.
	game.step(.016)
	test(game.state==Pulse.State.LOST,"untouched robot contact can end the game when shield runs out")
	key(room,KEY_BACKSPACE)
	test(terminal.page==terminal.Page.DESKTOP and not terminal.is_processing() and game.enemies.is_empty(),"Backspace returns and stops arena processing")
	terminal.pointer(Vector2(790,493)/Desktop.CANVAS)
	test(terminal.page==terminal.Page.ARCADE,"desktop card opens the game by pointer")
	key(room,KEY_ESCAPE)
	test(room.mode=="play" and not terminal.active and not terminal.is_processing(),"Esc cleanly returns to apartment")
	test(var_to_str(room.s)==save_before,"arcade actions don't modify apartment save")
	for outcome in failures:push_error(outcome)
	print("Pulse Arcade: ",checks-failures.size(),"/",checks," passed")
	room.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)
