extends Control

const Story=preload("res://archive/ferry_story.gd")
const Surface=preload("res://archive/edition_sheet.gd")
var host
var back:=""
var page:=-1
var writing:=false
var buttons:Array=[]
var sheet_texture:Texture2D
var custom_thumb:Texture2D
var sheet_name:=""
var hover:=Vector2(-1,-1)
var sheet_gate:SubViewport
var sheet_surface:Control

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	hide()

func open(letter:bool,initial:=-1) -> void:
	back=host.room.mode
	page=-1 if letter else initial
	host.room.set_mode("ferry_notes")
	if not host.data.custom_print.is_empty():custom_thumb=host.load_jpeg(host.photo_folder.path_join(host.data.custom_print.file),760)
	if host.data.sheet!=sheet_name:
		sheet_name=host.data.sheet
		sheet_texture=host.load_jpeg(host.photo_folder.path_join(sheet_name),1180) if sheet_name!="" else null
	show()
	queue_redraw()

func close() -> void:
	hide()
	if host.room.tape.playing=="@edition":host.room.tape.stop_playback()
	if back=="journal":
		host.room.set_mode("journal")
		host.room.load_album()
	elif back=="menu":host.room.set_mode("menu")
	else:host.room.set_mode("play")

func publish() -> void:
	if writing or host.thumbs.size()!=3:return
	writing=true
	if not sheet_gate:
		sheet_gate=SubViewport.new()
		sheet_gate.disable_3d=true
		sheet_gate.size=Vector2i(2190,1410)
		sheet_gate.render_target_update_mode=SubViewport.UPDATE_DISABLED
		add_child(sheet_gate)
		sheet_surface=Surface.new()
		sheet_surface.host=host
		sheet_surface.size=Vector2(sheet_gate.size)
		sheet_gate.add_child(sheet_surface)
	var edition:int=host.data.edition+1
	var file:="Ferry_Edition_%03d.jpg"%edition
	while FileAccess.file_exists(host.photo_folder.path_join(file)):
		edition+=1
		file="Ferry_Edition_%03d.jpg"%edition
	sheet_surface.number=edition
	var score:Dictionary=host.room.tape.find_take(host.room.s.score_file).duplicate(true)
	sheet_surface.score=score
	sheet_surface.queue_redraw()
	sheet_gate.render_target_update_mode=SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var image:=sheet_gate.get_texture().get_image()
	var sound_file:=""
	if not score.is_empty():
		var sound:AudioStreamWAV=host.room.tape.trimmed_copy(score)
		sound_file=file.get_basename()+".wav"
		if not sound or sound.save_to_wav(host.photo_folder.path_join(sound_file))!=OK:
			host.room.hud.tell("配乐写入失败，这一版尚未发行。")
			writing=false
			return
	if image and not image.is_empty() and image.save_jpg(host.photo_folder.path_join(file),.96)==OK:
		host.data.edition=edition
		host.data.sheet=file
		host.data.edition_sound=sound_file
		host.data.edition_title=score.get("title","")
		sheet_name=file
		image.resize(1120,721,Image.INTERPOLATE_LANCZOS)
		sheet_texture=ImageTexture.create_from_image(image)
		host.display_edition(sheet_texture)
		host.effect("ferry")
		host.update_terminal()
		host.store()
		host.room.hud.tell("《末班渡轮》第 %d 版已印好，可在渡口手记中翻阅。"%edition)
	else:
		if not sound_file.is_empty():DirAccess.remove_absolute(ProjectSettings.globalize_path(host.photo_folder.path_join(sound_file)))
		host.room.hud.tell("展签未能写入，请检查磁盘空间")
	writing=false
	queue_redraw()

func scale_for_screen() -> float:
	return minf(1.14,minf((size.x-24)/1036.,(size.y-24)/646.))

func top_left() -> Vector2:
	return (size-Vector2(1036,646)*scale_for_screen())*.5

func hit(p:Vector2) -> void:
	for row in buttons:
		if row[1].has_point(p):
			activate(row[0])
			return

func activate(id:String) -> void:
	match id:
		"close":
			if page!=-1:page=-1
			else:close()
		"sheet":
			page=4
			if not host.data.edition_sound.is_empty():host.room.tape.play_edition(host.photo_folder.path_join(host.data.edition_sound))
		"listen":host.room.tape.play_edition(host.photo_folder.path_join(host.data.edition_sound))
		"custom":page=3
		_:page=int(id)
	queue_redraw()

func _input(e:InputEvent) -> void:
	if not visible:return
	if e is InputEventMouseMotion:hover=(get_local_mouse_position()-top_left())/scale_for_screen();queue_redraw()
	if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
		hit((get_local_mouse_position()-top_left())/scale_for_screen());get_viewport().set_input_as_handled()
	if e is InputEventKey:
		if e.pressed and not e.echo:
			var k:int=e.physical_keycode if e.physical_keycode!=0 else e.keycode
			if k in [KEY_ESCAPE,KEY_J,KEY_BACKSPACE]:activate("close")
			elif k in [KEY_1,KEY_2,KEY_3]:activate(str(k-KEY_1))
		get_viewport().set_input_as_handled()

func line(at:Vector2,value:String,px:int=17,color:=Color("#353c33"),font:Font=null) -> void:
	draw_string(font if font else host.room.hud.sans,at,value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func draw_paragraph(at:Vector2,value:String,width:float,px:int=18) -> void:
	draw_multiline_string(host.room.hud.sans,at,value,HORIZONTAL_ALIGNMENT_LEFT,width,px,-1,Color("#4b5146"),TextServer.AUTOWRAP_ARBITRARY)

func button(id:String,r:Rect2,value:String) -> void:
	draw_rect(r,Color("#ced0ba") if r.has_point(hover) else Color("#dad8c5"))
	draw_rect(r,Color("#939780"),false,1)
	draw_string(host.room.hud.sans,r.position+Vector2(0,r.size.y*.5+6),value,HORIZONTAL_ALIGNMENT_CENTER,r.size.x,16,Color("#354339"))
	buttons.append([id,r])

func _draw() -> void:
	buttons.clear()
	if not visible:return
	var h=host.room.hud
	draw_rect(Rect2(Vector2.ZERO,size),Color(.03,.04,.025,.56))
	draw_set_transform(top_left(),0,Vector2.ONE*scale_for_screen())
	draw_rect(Rect2(0,0,1036,646),Color("#e8e2cf"))
	draw_rect(Rect2(0,0,8,646),Color("#6f493c"))
	line(Vector2(39,40),"FIELD BOOK     /     PIER SERVICE 07",15,Color("#845347"),h.mono)
	line(Vector2(34,96),"末班渡轮",44,Color("#29372f"),h.serif)
	button("close",Rect2(912,36,83,38),"返回")
	draw_line(Vector2(38,118),Vector2(996,118),Color("#8a8f77"))
	if page==-1:
		line(Vector2(40,160),"给下一位住客",24,Color("#3c4734"),h.serif)
		line(Vector2(41,198),"搬走前，我把最后一卷分在三个纸套里。如果放大机还能用，请替我把这趟船印出来。",19)
		for i in 3:
			var x:=40+i*324
			var r:=Rect2(x,240,304,185)
			var tex:Texture2D=host.thumbs.get(i)
			if not tex and i in host.data.found:tex=load("res://archive/film-"+Story.KEYS[i]+".jpg")
			draw_rect(r,Color("#c8c4af"))
			if tex:draw_texture_rect(tex,Rect2(x+9,249,286,166),false)
			else:
				draw_rect(Rect2(x+18,258,268,149),Color("#aca58d"),false,1)
				line(Vector2(x+36,315),"PIER FILE  /  0%d"%(i+1),17,Color("#756c55"),h.mono)
				line(Vector2(x+35,363),"待寻底片",26,Color("#6c705f"),h.serif)
			line(Vector2(x,465),Story.TITLES[i],25,Color("#3c4734"),h.serif)
			draw_paragraph(Vector2(x,502),Story.SOURCES[i] if not i in host.data.found else ("印相已归档。点击看印样。" if tex==host.thumbs.get(i) else "已找到底片。到放大机做一张印样。"),293,16)
			buttons.append([str(i),Rect2(x,238,304,289)])
		line(Vector2(40,594),"底片 %d / 3      印相 %d / 3"%[host.data.found.size(),host.thumbs.size()],18,Color("#685340"),h.mono)
		if custom_thumb:button("custom",Rect2(565,566,170,42),"我的房间印相")
		if sheet_texture:button("sheet",Rect2(750,566,244,42),"翻阅展签  ·  第 %d 版"%host.data.edition)
	elif page==4:
		if sheet_texture:draw_texture_rect(sheet_texture,Rect2(165,127,706,455),false)
		line(Vector2(40,617),"展签已保存到相册旁的 darkroom 文件夹。",16)
		if not host.data.edition_sound.is_empty():button("listen",Rect2(701,584,293,40),"试听 / 停止   ·   "+str(host.data.edition_title))
	else:
		var is_custom:=page==3
		var tex:Texture2D=custom_thumb if is_custom else host.thumbs.get(page)
		var known:bool=is_custom or page in host.data.found
		if not tex and known and not is_custom:tex=load("res://archive/film-"+Story.KEYS[page]+".jpg")
		var r:=Rect2(40,164,604,399)
		draw_rect(r,Color("#cbc7b4"))
		if tex:draw_texture_rect(tex,Rect2(52,176,580,375),false)
		else:line(r.position+Vector2(179,206),"这一格还空着。",29,Color("#83836f"),h.serif)
		line(Vector2(678,195),"我的房间" if is_custom else Story.TITLES[page],33,Color("#3c4734"),h.serif)
		if is_custom:
			draw_paragraph(Vector2(678,252),"从房间里拍的照片印成。可在观片台选一张照片，再到放大机印下一版。",309)
		else:
			line(Vector2(681,239),Story.TIMES[page]+"   /   F7–%02d"%(12+page*6),16,Color("#95594a"),h.mono)
			draw_paragraph(Vector2(678,302),Story.LETTERS[page] if known else Story.SOURCES[page],303,19)
			if known:draw_paragraph(Vector2(678,450),Story.PRINT_HINTS[page],305,17)
