extends Control
const Story=preload("res://post/letters.gd")
const Brew=preload("res://tea/brewing.gd")
const PAPER=preload("res://post/writing-paper.jpg")
const STAMPS=[preload("res://post/stamp-0.jpg"),preload("res://post/stamp-1.jpg"),preload("res://post/stamp-2.jpg")]
const WIDTH:=1110.
const HEIGHT:=650.
const INK:=Color("#353c31")
const GREEN:=Color("#36544a")
const RUST:=Color("#865443")
var host
var journal:=false
var from_folio:=false
var page:=0
var options:Array=[]
var cursor:=0
var choice:=0
var photo:Texture2D
var edit:=LineEdit.new()
var btns:Array=[]
var readonly:=false

func setup(post) -> void:
	host=post
	hide()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=MOUSE_FILTER_IGNORE
	add_child(edit)
	edit.max_length=48
	edit.placeholder_text="写一句自己的回信"
	edit.add_theme_font_override("font",host.room.hud.sans)
	edit.add_theme_color_override("font_color",INK)
	edit.add_theme_color_override("font_placeholder_color",Color("#817c68"))
	var box:=StyleBoxFlat.new()
	box.bg_color=Color("#eee8d5")
	box.border_color=Color("#a9a18a")
	box.set_border_width_all(1)
	box.content_margin_left=8
	box.content_margin_right=8
	edit.add_theme_stylebox_override("normal",box)
	edit.add_theme_stylebox_override("focus",box)
	edit.text_changed.connect(func(s:String):
		if visible and not readonly:host.d.memo=s)
	edit.text_submitted.connect(func(_s:String):edit.release_focus())
	resized.connect(func():if visible:layout())

func factor() -> float:return minf((size.x-44.)/WIDTH,(size.y-34.)/HEIGHT)
func origin() -> Vector2:return (size-Vector2(WIDTH,HEIGHT)*factor())*.5
func layout() -> void:
	var f:=factor()
	edit.position=origin()+Vector2(592,494)*f
	edit.size=Vector2(428,42)*f
	edit.add_theme_font_size_override("font_size",maxi(12,roundi(18*f)))
	queue_redraw()

func open(via_journal:bool,from_book:=false) -> void:
	journal=via_journal
	from_folio=from_book
	host.room.set_mode("post_read")
	show()
	change_page(host.current())

func change_page(next:int) -> void:
	host.sample_player.stop()
	page=clampi(next,0,host.current())
	readonly=page<host.d.sent.size()
	cursor=0
	choice=0
	if readonly:
		options=[host.d.sent[page].attachment]
	else:
		options=host.candidates(page)
		for i in options.size():
			if options[i].id==host.d.pick:cursor=i
	edit.visible=not readonly
	edit.text=host.d.memo if not readonly else ""
	preview()
	layout()

func preview() -> void:
	photo=null
	if page==0 and not options.is_empty():
		var f:String=host.folder.path_join("window-07.jpg") if readonly else host.room.state.photo_dir.path_join(options[cursor].file)
		var im:=Image.load_from_file(ProjectSettings.globalize_path(f))
		if im and not im.is_empty():
			if im.get_width()>920:im.resize(920,maxi(1,roundi(im.get_height()*920./im.get_width())),Image.INTERPOLATE_LANCZOS)
			photo=ImageTexture.create_from_image(im)
	if not readonly and not options.is_empty():host.d.pick=options[cursor].id
	queue_redraw()

func close() -> void:
	host.sample_player.stop()
	if host.room.tape.player.playing:host.room.tape.stop_playback()
	edit.release_focus()
	hide()
	if from_folio:
		host.sheet.open(journal)
		return
	host.room.set_mode("journal" if journal else "play")
	if journal:host.room.load_album()
	host.room.save_game()

func choose(step:int) -> void:
	if options.size()<2:return
	cursor=posmod(cursor+step,options.size())
	preview()

func activate(id:String) -> void:
	if id.begins_with("p"):
		change_page(id.trim_prefix("p").to_int())
		return
	match id:
		"back":close()
		"left":choose(-1)
		"right":choose(1)
		"line":
			edit.text=Story.REPLIES[page][choice]
			host.d.memo=edit.text
			choice=(choice+1)%3
		"audition":
			if options.is_empty():return
			if readonly:host.play_clip(host.folder.path_join("room-tone.wav"))
			elif host.room.tape.player.playing:host.room.tape.stop_playback()
			else:host.room.tape.cue(options[cursor].file)
		"seal":
			if journal:
				close()
				host.room.hud.tell("草稿已保存，到门口信槽投递。")
			elif not options.is_empty():host.attach(options[cursor],edit.text)

func input(event:InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		var pt:Vector2=(event.position-origin())/factor()
		for pair in btns:
			if pair[1].has_point(pt):
				activate(pair[0])
				return
	if event is InputEventKey and event.pressed and not event.echo:
		if edit.has_focus():
			if event.physical_keycode==KEY_ESCAPE:edit.release_focus()
			return
		match event.physical_keycode:
			KEY_ESCAPE:close()
			KEY_LEFT:choose(-1)
			KEY_RIGHT:choose(1)
			KEY_TAB:
				if not readonly:edit.grab_focus()
			KEY_SPACE:
				if page==1:activate("audition")
			KEY_ENTER,KEY_KP_ENTER:
				if not readonly and not options.is_empty():activate("seal")

func label(s:String,x:float,y:float,sz:int,col:=INK,font:Font=null,width:float=-1.,align:=HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(font if font else host.room.hud.sans,Vector2(x,y),s,align,width,sz,col)

func btn(id:String,r:Rect2,s:String,solid:=false) -> void:
	draw_rect(r,GREEN if solid else Color("#e0d7be"))
	if not solid:draw_rect(r,Color("#b4a98c"),false,1.)
	label(s,r.position.x,r.position.y+r.size.y*.66,16,Color("#f2ecd6") if solid else GREEN,null,r.size.x,HORIZONTAL_ALIGNMENT_CENTER)
	btns.append([id,r])

func framed_image(tex:Texture2D,r:Rect2) -> void:
	var dim:=Vector2(tex.get_size())
	var factor_:float=maxf(r.size.x/dim.x,r.size.y/dim.y)
	var slice:=r.size/factor_
	draw_texture_rect_region(tex,r,Rect2((dim-slice)*.5,slice))

func draw_attachment() -> void:
	var r:=Rect2(592,170,442,215)
	draw_rect(r,Color("#d8ceb4"))
	if options.is_empty():
		for i in 4:draw_line(r.position+Vector2(25,48+i*39),r.position+Vector2(417,48+i*39),Color("#bdb29a"),1.)
		label("附件袋",619,217,22,RUST,host.room.hud.serif)
		var hints:=[["到窗边举起相机 P，让窗框入镜，","按 F 拍下此刻的光。"],["在门边拿起录音机，按 V 开始和收带。","录三秒以上，留下雨声、唱片或手边的动作。"],["在窗边茶车泡茶，端起茶盏按 R 尝一口。","茶谱会记下叶种、水温和浸泡时间。"]]
		label(hints[page][0],616,282,17,INK)
		label(hints[page][1],616,315,17,INK)
		return
	var opt:Dictionary=options[cursor]
	if page==0 and photo:
		draw_rect(r,Color("#f8f0dd"))
		framed_image(photo,r.grow(-8))
	elif page==1:
		draw_rect(r,Color("#2e453f"))
		var wave:PackedFloat32Array=opt.wave
		var stride:float=(r.size.x-44)/maxf(1,wave.size()-1)
		var max_peak:=.001
		for s in wave:max_peak=maxf(max_peak,s)
		for i in wave.size():
			var x:=r.position.x+22+i*stride
			var amplitude:=maxf(1.,sqrt(wave[i]/max_peak)*59.)
			draw_line(Vector2(x,r.get_center().y-amplitude),Vector2(x,r.get_center().y+amplitude),Color("#d0cda0"),2.)
		label("%.1f s     /     STEREO"%float(opt.seconds),615,361,15,Color("#e7ddbf"),host.room.hud.mono)
	elif page==2:
		var color:=Brew.color(opt.leaf,opt.strength)
		draw_rect(r,Color("#e9dfc2"))
		var center:=r.position+Vector2(87,103)
		draw_circle(center,55,Color("#b4a384"),true,-1,true)
		draw_circle(center,51,Color("#e8e3c7"),true,-1,true)
		draw_circle(center,42,color,true,-1,true)
		draw_arc(center,38,-2.7,-.9,35,Color("#efe1b6"),2,true)
		label(opt.name,746,247,33,INK,host.room.hud.serif)
		label("%.0f ℃    /    %.0f 秒"%[opt.temperature,opt.seconds],747,289,21,RUST,host.room.hud.mono)
		label(Brew.strength_name(opt.strength),747,330,18,GREEN)
	if page==1:btn("audition",Rect2(944,337,75,33),"试听")

func _draw() -> void:
	if not host or not visible:return
	btns.clear()
	draw_rect(Rect2(Vector2.ZERO,size),Color(.03,.045,.036,.83))
	var f:=factor()
	draw_set_transform(origin(),0,Vector2.ONE*f)
	draw_rect(Rect2(5,8,WIDTH,HEIGHT),Color("#161913bb"))
	draw_texture_rect(PAPER,Rect2(0,0,WIDTH,HEIGHT),false)
	draw_line(Vector2(554,9),Vector2(554,HEIGHT-9),Color("#c8baa1"),2.)
	draw_line(Vector2(557,9),Vector2(557,HEIGHT-9),Color("#f5ebd5"),1.)
	label("远 灯 岛 来 信",54,62,20,GREEN,host.room.hud.serif)
	label("%02d  /  03"%[page+1],390,62,17,RUST,host.room.hud.mono,100,HORIZONTAL_ALIGNMENT_RIGHT)
	draw_line(Vector2(54,81),Vector2(506,81),RUST,1.4)
	label(Story.TITLES[page],53,149,42,INK,host.room.hud.serif)
	label(Story.DATES[page],57,183,16,RUST)
	label(Story.SALUTATIONS[page],56,237,22,GREEN,host.room.hud.serif)
	for i in Story.BODY[page].size():label(Story.BODY[page][i],57,285+i*35,20,INK,host.room.hud.serif)
	label("闻岚",391,543,28,GREEN,host.room.hud.serif)
	for i in host.current()+1:btn("p%d"%i,Rect2(54+71*i,585,59,33),"第%d封"%(i+1),i==page)
	draw_texture_rect(STAMPS[page],Rect2(962,38,64,79),false)
	label("回信",591,84,38,GREEN,host.room.hud.serif)
	label("%s   /   %s"%[Story.DEFAULTS[page],"已寄出" if readonly else "待装入信封"],593,125,18,RUST)
	draw_attachment()
	if not options.is_empty():
		label(options[cursor].name,593,419,20,INK,host.room.hud.serif,310)
		if options.size()>1:
			btn("left",Rect2(909,396,38,33),"‹")
			label("%d/%d"%[cursor+1,options.size()],951,419,14,Color("#776f5c"),host.room.hud.mono,46,HORIZONTAL_ALIGNMENT_CENTER)
			btn("right",Rect2(998,396,38,33),"›")
	if readonly:
		label("你的回信 · 第 %d 天"%int(host.d.sent[page].day),593,482,16,RUST)
		var message:String=host.d.sent[page].note
		label(message.left(20),593,522,21,GREEN,host.room.hud.serif)
		if message.length()>20:label(message.substr(20,21),593,550,20,GREEN,host.room.hud.serif)
		if host.pending():label("下次醒来，看看门口的信篮。",593,602,17,RUST)
	else:
		label("附上一句话",593,473,17,GREEN)
		btn("line",Rect2(910,444,124,36),"换一行便签")
		if not options.is_empty():btn("seal",Rect2(860,579,174,47),"保存草稿" if journal else "封缄，去投信",true)
	btn("back",Rect2(592,579,107,47),"收起信纸")

