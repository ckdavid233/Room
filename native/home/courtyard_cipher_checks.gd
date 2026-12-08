extends RefCounted
const Puzzle=preload("res://home/courtyard_cipher.gd")
const State=preload("res://world_state.gd")
const DIAL_Z:=.312
var t
var room
var tests:=0
var failure:=0

func check(ok:bool,desc:String) -> void:
	tests+=1
	if not ok:
		failure+=1
	t.check(ok,desc)

func settle(frames:=4) -> void:
	for i in frames:await room.get_tree().process_frame

func key(code:int,down:bool) -> void:
	var event:=InputEventKey.new()
	event.physical_keycode=code
	event.pressed=down
	Input.parse_input_event(event)

func tap(code:int) -> void:
	key(code,true)
	await settle(3)
	key(code,false)
	await settle(3)

func face(at:Vector3,toward:Vector3) -> void:
	room.player.position=at
	room.camera.position=at+Vector3.UP*1.59
	room.camera.look_at(toward)
	room.yaw=room.camera.rotation.y
	room.pitch=room.camera.rotation.x
	await room.get_tree().physics_frame
	room.follow_player(.2)
	room.update_target()

func control(at:Vector3,toward:Vector3,action:String,code:=KEY_E) -> bool:
	await face(at,toward)
	var ok:bool=room.action_id==action
	check(ok,"%s found by real ray; got %s"%[action,room.action_id])
	if ok:await tap(code)
	return ok

func shot(name_:String) -> void:
	if DisplayServer.get_name()!="headless":await t.shot(name_)

func run(tester,game) -> void:
	t=tester
	room=game
	room.start_play()
	var cipher=room.home.courtyard_cipher
	var record:Dictionary=cipher.record
	var edition:Dictionary={0:Vector3(.14,0.,-1.91),1:Vector3(8.53,0.,.01),2:Vector3(17.02,0.,-2.33)}
	check(record.dials==[0,0,0] and record.known==0 and not record.solved and not cipher.badge.visible,"fresh save has closed window and clean history")
	for i in [1,0]:
		await control(edition[i],Puzzle.CLUE_AT[i]+Puzzle.CLUE_NORMAL[i]*.04,"home_cipher_clue"+str(i))
	check(record.known==3,"clues can be read out of order")
	var yard=room.home.courtyard
	await control(yard.INSIDE_SAFE,Vector3(9.57,1.17,-1.42),"home_entry_door")
	await room.get_tree().create_timer(.78).timeout
	check(yard.opened and yard.turn>1.25,"existing door still gives access to the puzzle")
	await face(yard.INSIDE_SAFE,Vector3(10.9,1.59,-1.42))
	key(KEY_W,true)
	for i in 83:await room.get_tree().physics_frame
	key(KEY_W,false)
	check(room.player.position.x>10.44 and yard.contains(room.player.position,.07),"WASD reaches the courtyard through the original doorway")
	await control(edition[2],Puzzle.CLUE_AT[2]+Puzzle.CLUE_NORMAL[2]*.044,"home_cipher_clue2")
	check(record.known==7 and cipher.clue_count()==3,"all three physical clues recorded")
	await control(Vector3(Puzzle.BOARD.x,0.,-.60),Vector3(Puzzle.BOARD.x,1.395,DIAL_Z),"home_cipher_guide")
	var latch:=Vector3(Puzzle.BOARD.x,.81,DIAL_Z)
	var front:=Vector3(Puzzle.BOARD.x,0.,-.63)
	await control(front,latch,"home_cipher_latch")
	check(record.dials==[0,0,0] and not record.solved,"wrong test neither solves nor resets")
	await shot("courtyard-window-unsolved")
	for i in 3:
		var at:=Vector3(Puzzle.BOARD.x+(1-i)*.318,Puzzle.BOARD.y-.063,DIAL_Z)
		await control(front,at,"home_cipher_dial"+str(i),KEY_R if i==0 else KEY_E)
		if i==2:await tap(KEY_E)
	check(record.dials==Puzzle.ANSWER and not record.solved,"real E/R moves dials but does not bypass the latch")
	await control(front,latch,"home_cipher_latch")
	check(record.solved and cipher.badge.visible,"right sequence releases physical swallow emblem")
	await room.get_tree().create_timer(.65).timeout
	await shot("courtyard-window-released")
	var saved:=State.new()
	saved.restore()
	check(saved.data.home.courtyard_cipher==record,"state is in the private persisted house save")
	await control(front,latch,"home_cipher_latch")
	check(record.solved and cipher.badge.visible,"reading again preserves the completion")
	print("Courtyard cipher: ",tests-failure,"/",tests)
