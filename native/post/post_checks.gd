extends RefCounted
func key(room,k:int,down:=true) -> void:
	var e:=InputEventKey.new()
	e.physical_keycode=k
	e.pressed=down
	room._unhandled_input(e)

func visit(t,room) -> bool:
	await t.face(Vector3(-1.59,.02,1.91),room.post.to_global(Vector3(0,.002,.058)))
	room.update_target()
	t.check(room.action_id=="postbox","ray reaches the cast letter slot on the original door")
	if room.action_id!="postbox":return false
	key(room,KEY_E)
	await t.settle(3)
	return true

func send(t,room,id:int) -> bool:
	var box=room.post
	if room.mode!="post_read" or box.reader.options.is_empty():return false
	box.reader.edit.text=["午后这扇窗留给你。","唱针刚刚落在 B 面。","第二泡我们一起喝。"][id]
	box.reader.activate("seal")
	t.check(room.mode=="post_insert" and not box.packet.is_empty(),"reply becomes the physical air-mail envelope")
	if room.mode!="post_insert":return false
	key(room,KEY_E)
	await room.get_tree().create_timer(.35).timeout
	if id==0:
		t.check(box.insertion>.12 and box.flap.rotation.x<-.03,"letter pushes the brass flap about its hinge")
		await t.shot("35-letter-slot")
	await room.get_tree().create_timer(1.08).timeout
	key(room,KEY_E,false)
	t.check(room.mode=="play" and box.d.sent.size()==id+1 and box.pending(),"one delivery is committed only after envelope passes the slot")
	return box.d.sent.size()==id+1

func wake(t,room,next:int) -> void:
	room.sleep_to(next)
	await room.get_tree().create_timer(2.23).timeout
	t.check(not room.post.pending() and room.post.d.received==room.post.d.sent.size(),"sleep advances the island correspondence one delivery")

func run(t,room) -> void:
	room.start_play()
	var post=room.post
	if not await visit(t,room):return
	t.check(room.mode=="post_read" and post.reader.options.is_empty(),"first letter can be read before taking a photo")
	post.reader.close()
	await t.face(Vector3(-1.59,.02,.74),Vector3(-3.23,1.63,-.02))
	key(room,KEY_P)
	await room.take_photo()
	key(room,KEY_P)
	t.check(post.candidates(0).size()==1,"photograph retains visible window cells and exposure-time weather")
	if not await visit(t,room):return
	await t.shot("34-letter-and-window")
	post.reader.activate("seal")
	key(room,KEY_E)
	await room.get_tree().create_timer(.21).timeout
	key(room,KEY_ESCAPE)
	t.check(post.d.sent.is_empty() and not post.pending() and room.mode=="play","withdrawing a half-posted envelope keeps the attachment and original")
	if not await visit(t,room):return
	if not await send(t,room,0):return
	t.check(FileAccess.file_exists(post.folder.path_join("window-07.jpg")),"delivered window print is preserved independently")
	await wake(t,room,2)
	await t.face(Vector3(-.82,.02,1.66),room.tape.AT+Vector3.UP*.02)
	key(room,KEY_E)
	key(room,KEY_V)
	await t.face(Vector3(2.06,.02,.33),Vector3(2.92,.84,.19))
	key(room,KEY_E)
	await room.get_tree().create_timer(3.76).timeout
	key(room,KEY_V)
	t.check(post.candidates(1).size()==1,"actual recorded turntable performance can be enclosed")
	if not await visit(t,room):return
	if not await send(t,room,1):return
	var wav:=AudioStreamWAV.load_from_file(post.folder.path_join("room-tone.wav"))
	t.check(wav and wav.stereo and wav.get_length()>=3.,"sealed audio is a standalone stereo copy")
	await wake(t,room,0)
	await preload("res://tea/tea_checks.gd").new().run(t,room)
	t.check(not post.candidates(2).is_empty(),"letter accepts the temperature and extraction of the cup really tasted")
	if not await visit(t,room):return
	if not await send(t,room,2):return
	await wake(t,room,1)
	var stop:=Time.get_ticks_msec()+8500
	while post.d.keepsake=="" and Time.get_ticks_msec()<stop:await t.settle(1)
	t.check(post.complete() and post.d.keepsake!="","third return mail binds personal photo, tape and tea into an edition")
	if not await visit(t,room):return
	t.check(room.mode=="post_folio" and post.sheet.texture.get_size()==Vector2(2400,1344),"Sunday edition opens at print resolution")
	key(room,KEY_SPACE)
	t.check(post.sample_player.playing,"completed folio plays the original mailed audio")
	await t.shot("36-sunday-post")
	key(room,KEY_1)
	t.check(room.mode=="post_read" and post.reader.readonly and post.reader.photo!=null,"bound folio reopens preserved original letter and attachment")
	key(room,KEY_ESCAPE)
	key(room,KEY_E)
	var copy=room.Memory.new()
	copy.restore()
	t.check(room.mode=="play" and copy.data.post.sent.size()==3 and copy.data.post.keepsake==post.d.keepsake,"completed correspondence and signed replies survive disk reload")
