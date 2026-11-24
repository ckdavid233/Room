extends Node3D
const Letters=preload("res://post/letters.gd")
const Brew=preload("res://tea/brewing.gd")
var room
var d:Dictionary
var folder:=""
var model:Node3D
var flap:Node3D
var mail:Node3D
var keepsake=preload("res://post/folded_print.gd").new()
var reader
var sheet
var packet:Dictionary={}
var pose:Transform3D
var insertion:=0.
var pushing:=false
var caught:=false
var arrived:=0.
var flap_amount:=0.
var waiting_for_print:=false
var sample_player:=AudioStreamPlayer.new()

func setup(game) -> void:
	room=game
	folder=room.state.root_dir.path_join("post")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	d={"received":0,"sent":[],"opened":false,"memo":"","pick":"","keepsake":"","seen":false}
	var saved:Dictionary=room.s.post
	for k in d:
		if typeof(saved.get(k))==typeof(d[k]):d[k]=saved[k]
	var usable:Array=[]
	for row in d.sent:
		if usable.size()>=3 or not row is Dictionary or not row.has_all(["attachment","note","day"]):break
		if not row.attachment is Dictionary:break
		usable.append(row)
	d.sent=usable
	d.received=clampi(d.received,maxi(0,usable.size()-1),mini(3,usable.size()))
	room.s.post=d
	position=Vector3(-1.72,.956,2.696)
	rotation.y=PI
	model=preload("res://post/door-mail.glb").instantiate()
	add_child(model)
	flap=model.find_child("MailFlap",true,false)
	mail=model.find_child("Airmail",true,false)
	add_child(keepsake)
	keepsake.position=Vector3(.035,-.065,.052)
	keepsake.rotation=Vector3(-.26,-.12,-.075)
	keepsake.hide()
	var body:=StaticBody3D.new()
	add_child(body)
	body.set_meta("action","postbox")
	var shape:=BoxShape3D.new()
	shape.size=Vector3(.361,.306,.14)
	room.props.collision(body,shape,Vector3(0,-.027,.060))
	add_child(sample_player)
	sample_player.bus="Room"
	sample_player.volume_db=-1.
	reader=preload("res://post/reading.gd").new()
	room.layer.add_child(reader)
	reader.setup(self)
	sheet=preload("res://post/folio.gd").new()
	room.layer.add_child(sheet)
	sheet.setup(self)
	mail_in_basket()
	if complete():
		if not show_print():make_keepsake.call_deferred()
	set_process(false)

func pending() -> bool:return d.sent.size()>int(d.received)
func complete() -> bool:return int(d.received)==3
func current() -> int:return mini(2,int(d.received))

func mail_in_basket() -> void:
	mail.visible=not pending() and not keepsake.visible
	mail.position=Vector3(-.005,-.071,.067)
	mail.rotation=Vector3(-.28,.045,-.052)
	flap.rotation.x=0.
	flap_amount=0.

func show_print() -> bool:
	if d.keepsake=="":return false
	var photo:Texture2D=room.atelier.load_jpeg(folder.path_join(d.keepsake),640)
	if not photo:return false
	keepsake.build(photo)
	keepsake.show()
	mail.hide()
	return true

func prompt() -> String:
	if complete():return "E   翻开从渡口寄来的折页册"
	if pending():return "E   查看已寄的回信"
	return "E   "+("翻阅来信与回信" if d.opened else "取出门口的来信")

func visit(from_journal:=false) -> void:
	if complete():
		sheet.open(from_journal)
		return
	if not from_journal and not d.opened and not pending():
		room.hands.touch(to_global(Vector3(0,-.045,.095)),"dial",.43)
		room.sfx("paper",global_position,-13.)
	d.opened=true
	reader.open(from_journal)
	room.save_game()

func wake() -> bool:
	if not pending():return false
	d.received=mini(3,d.sent.size())
	d.opened=false
	d.memo=""
	d.pick=""
	mail_in_basket()
	arrived=1.
	set_process(true)
	room.sfx("paper",global_position,-10.)
	room.save_game()
	if complete():make_keepsake.call_deferred()
	return true

func shot_context(cam:Camera3D) -> Dictionary:
	var frame:=cam.get_viewport().get_visible_rect()
	var inside:=frame.grow(-minf(frame.size.x,frame.size.y)*.06)
	var visible_cells:=0
	for z in [-1.12,-.48,.34,1.02]:
		for y in [1.1,1.64,2.20]:
			var p:=Vector3(-2.79,y,z)
			if cam.is_position_behind(p) or not inside.has_point(cam.unproject_position(p)):continue
			var hit:Dictionary=room.ray(cam.global_position,p)
			if hit.is_empty() or hit.position.distance_to(p)<.18:visible_cells+=1
	return {"window":visible_cells,"vent":room.s.vent,"drape":room.drapes.absorption(),"weather":room.s.weather,"hour":room.s.hour,"day":room.s.day}

func candidates(id:int) -> Array:
	var opts:Array=[]
	match id:
		0:
			for filename in room.state.photo_files():
				var rec:Dictionary=room.s.shots.get(filename,{})
				var mood:Dictionary=rec.get("room",{})
				if int(mood.get("window",0))<2:continue
				var hour:=clampi(int(mood.hour),0,3)
				var sky:="雨窗" if mood.get("weather",0)==1 else "晴窗"
				opts.append({"id":filename,"file":filename,"name":"%s · %s"%[room.state.HOURS[hour],sky],"day":mood.day,"room":mood.duplicate(),"lens":float(rec.get("mm",35.))})
				if opts.size()>=32:break
		1:
			for i in range(room.s.takes.size()-1,-1,-1):
				var row:Dictionary=room.s.takes[i]
				var seconds:=float(row["out"])-float(row["in"])
				if seconds<2.98:continue
				if str(row.title).contains("底噪") and row.get("sources",[]).is_empty():continue
				opts.append({"id":row.file,"file":row.file,"name":row.title,"seconds":seconds,"in":row["in"],"out":row["out"],"wave":row.wave,"day":row.day,"sources":row.get("sources",[])})
		2:
			var journal:Array=room.tea.d.tastings
			for i in range(journal.size()-1,-1,-1):
				var r:Dictionary=journal[i]
				var id_:="%d-%d-%.3f-%.3f"%[r.day,r.leaf,r.temperature,r.seconds]
				opts.append({"id":id_,"name":Brew.LEAVES[int(r.leaf)],"day":r.day,"leaf":r.leaf,"strength":r.strength,"seconds":r.seconds,"temperature":r.temperature})
	return opts

func attach(chosen:Dictionary,response:String) -> bool:
	if pending() or complete() or chosen.is_empty():return false
	var verified:Dictionary={}
	for option in candidates(current()):
		if option.id==chosen.id:
			verified=option
			break
	if verified.is_empty():return false
	var note:=response.strip_edges().left(48)
	if note=="":note=Letters.REPLIES[current()][0]
	packet={"attachment":verified.duplicate(true),"note":note,"day":room.s.day,"hour":room.s.hour}
	reader.close()
	pose=room.camera.transform
	room.set_mode("post_insert")
	room.camera.global_position=to_global(Vector3(.052,.264,.62))
	room.camera.look_at(to_global(Vector3(0,.038,.053)))
	room.camera.fov=38.
	insertion=0.
	pushing=false
	caught=false
	mail.show()
	animate_insert()
	set_process(true)
	return true

func animate_insert() -> void:
	var f:=smoothstep(0.,1.,insertion)
	mail.position=Vector3(lerpf(.023,0.,f),lerpf(-.053,.059,f),lerpf(.287,-.107,f))
	mail.rotation=Vector3(lerpf(-.86,-PI*.5,f),lerpf(.048,0.,f),lerpf(-.038,0.,f))
	flap.rotation.x=-1.41*smoothstep(.12,.56,insertion)*(1.-smoothstep(.89,1.,insertion))

func cancel() -> void:
	packet={}
	pushing=false
	caught=false
	mail_in_basket()
	room.camera.transform=pose
	room.camera.fov=64.
	room.set_mode("play")
	set_process(false)

func input(event:InputEvent) -> void:
	if event is InputEventKey and not event.echo:
		if event.physical_keycode==KEY_ESCAPE and event.pressed:cancel()
		if event.physical_keycode in [KEY_E,KEY_SPACE]:pushing=event.pressed
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:pushing=event.pressed
	if event is InputEventMouseMotion and pushing:
		insertion=clampf(insertion-event.relative.y*.0025,0.,1.)

func commit() -> void:
	var index:=current()
	if pending() or complete() or packet.is_empty():cancel();return
	var attachment:Dictionary=packet.attachment
	var result:=OK
	if index==0:
		var target:=folder.path_join("window-07.jpg")
		var src:String=room.state.photo_dir.path_join(attachment.file)
		var access:=DirAccess.open(folder)
		result=access.copy(ProjectSettings.globalize_path(src),ProjectSettings.globalize_path(target))
		attachment["kept"]="window-07.jpg"
	elif index==1:
		var row:Dictionary=room.tape.find_take(attachment.file)
		var use:=row.duplicate()
		use["in"]=attachment["in"]
		use["out"]=attachment["out"]
		var wav:AudioStreamWAV=room.tape.trimmed_copy(use)
		if not wav:result=ERR_FILE_CANT_READ
		else:result=wav.save_to_wav(ProjectSettings.globalize_path(folder.path_join("room-tone.wav")))
		attachment["kept"]="room-tone.wav"
	if result!=OK:
		cancel()
		room.hud.tell("附件未能保存，可以再来投递。")
		return
	d.sent.append(packet.duplicate(true))
	d.memo=""
	d.pick=""
	cancel()
	room.sfx("peg",global_position,-11.)
	room.save_game()
	room.hud.tell("已投递。下次睡醒时，再看看门口的信篮。")

func _process(delta:float) -> void:
	if room.mode=="post_insert":
		insertion=clampf(insertion+delta*(.92 if pushing else (-.24 if insertion<.62 else .28)),0.,1.)
		if not caught and insertion>.62:
			caught=true
			room.sfx("paper",global_position,-9.)
		animate_insert()
		if insertion>=.999:commit()
	elif arrived>0.:
		arrived=move_toward(arrived,0.,delta*1.34)
		flap.rotation.x=-1.12*sin(PI*arrived)
		mail.position.y=-.071+.14*sin(PI*arrived)
		if arrived<=0:
			mail_in_basket()
			set_process(false)

func play_clip(path:String) -> void:
	if sample_player.playing:
		sample_player.stop()
		return
	var stream:=AudioStreamWAV.load_from_file(ProjectSettings.globalize_path(path))
	if stream:
		sample_player.stream=stream
		sample_player.play()

func make_keepsake() -> void:
	if not complete() or waiting_for_print:return
	if d.keepsake!="" and FileAccess.file_exists(folder.path_join(d.keepsake)):return
	waiting_for_print=true
	var gate:=SubViewport.new()
	gate.size=Vector2i(2400,1344)
	gate.disable_3d=true
	gate.render_target_update_mode=SubViewport.UPDATE_ONCE
	add_child(gate)
	var page=preload("res://post/keepsake.gd").new()
	page.host=self
	page.photo=photo_attachment()
	page.size=Vector2(gate.size)
	gate.add_child(page)
	await RenderingServer.frame_post_draw
	await room.get_tree().process_frame
	gate.render_target_update_mode=SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var img:=gate.get_texture().get_image()
	var path:="Sunday_at_Room_07.jpg"
	if img and not img.is_empty() and img.save_jpg(ProjectSettings.globalize_path(folder.path_join(path)),.965)==OK:
		d.keepsake=path
		show_print()
		room.save_game()
	gate.queue_free()
	waiting_for_print=false
	if sheet.visible:sheet.refresh()

func photo_attachment() -> Texture2D:
	if d.sent.is_empty():return null
	var file:=folder.path_join("window-07.jpg")
	if not FileAccess.file_exists(file):return null
	var im:=Image.load_from_file(ProjectSettings.globalize_path(file))
	return ImageTexture.create_from_image(im) if im and not im.is_empty() else null
