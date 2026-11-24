extends Control

const Stock=preload("res://camera/field35.gd")
var room
var files:=PackedStringArray()
var index:=0
var current_file:=""
var frame:Texture2D
var information:Dictionary
var zoom:=1.
var pan:=Vector2.ZERO
var dragging:=false
var quiet:=false
var actions:Array=[]
var hover:=Vector2(-1,-1)
var feedback:=""
var feedback_until:=0
var hist:=PackedFloat32Array()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	hide()

func open(file:String) -> void:
	files=room.state.photo_files()
	index=files.find(file)
	if index<0:return
	room.set_mode("light_table")
	quiet=false
	show()
	load_frame()

func load_frame() -> void:
	current_file=files[index]
	var image:=Image.load_from_file(ProjectSettings.globalize_path(room.state.photo_dir.path_join(current_file)))
	if not image or image.is_empty():
		frame=null
		information={}
	else:
		information=room.s.shots.get(current_file,{}).duplicate()
		information.width=image.get_width()
		information.height=image.get_height()
		image.generate_mipmaps()
		frame=ImageTexture.create_from_image(image)
		image.resize(160,106,Image.INTERPOLATE_BILINEAR)
		hist.resize(60)
		hist.fill(0.)
		for y in image.get_height():
			for x in image.get_width():
				var c:=image.get_pixel(x,y)
				var bucket:=clampi(int(c.get_luminance()*59.),0,59)
				hist[bucket]+=1.
		var peak:=1.
		for n in hist:peak=maxf(peak,n)
		for i in hist.size():hist[i]=sqrt(hist[i]/peak)
	zoom=1.
	pan=Vector2.ZERO
	dragging=false
	queue_redraw()

func close() -> void:
	hide()
	frame=null
	room.set_mode("journal")
	room.hud.album_page=index/4
	room.load_album()

func plate() -> Rect2:
	if quiet:return Rect2(Vector2.ZERO,size)
	return Rect2(32,97,maxf(300.,size.x-348.),maxf(178.,size.y-170.))

func draw_area() -> Rect2:
	if not frame:return Rect2()
	var p:=plate()
	var fit:=minf(p.size.x/frame.get_width(),p.size.y/frame.get_height())
	var extent:=frame.get_size()*fit*zoom
	return Rect2(p.get_center()-extent*.5+pan,extent)

func clamp_pan() -> void:
	var extra:Vector2=(draw_area().size-plate().size).max(Vector2.ZERO)*.5
	pan=pan.clamp(-extra,extra)

func magnify(factor:float,point:Vector2) -> void:
	if not frame:return
	var origin:=plate().get_center()
	var before:=zoom
	zoom=clampf(zoom*factor,1.,5.)
	pan=(point-origin)-(point-origin-pan)*(zoom/before)
	clamp_pan()
	queue_redraw()

func act(id:String) -> void:
	match id:
		"linear":
			if information.has("raw"):room.latitude.open(information)
		"back":close()
		"previous","next":
			index=posmod(index+(1 if id=="next" else -1),files.size())
			load_frame()
		"quiet":
			quiet=not quiet
			clamp_pan()
		"fit":
			zoom=1.
			pan=Vector2.ZERO
		"negative":
			if frame and room.atelier.choose_custom(current_file):
				feedback="已装入自选底片夹。" if room.atelier.data.custom_file==current_file else "将在当前印样完成后装片。"
				feedback_until=Time.get_ticks_msec()+3300
		"clear":
			room.atelier.data.chosen_file=""
			room.atelier.store()
			feedback="自选底片将跟随最新照片。"
			feedback_until=Time.get_ticks_msec()+3300
	queue_redraw()

func button(id:String,r:Rect2,value:String,lit:=false) -> void:
	var fill:=Color("#c7bea0") if lit else Color("#2e352f")
	if r.has_point(hover):fill=fill.lightened(.10)
	draw_rect(r,fill)
	draw_rect(r,Color("#707768"),false,1)
	draw_string(room.hud.sans,r.position+Vector2(0,r.size.y*.64),value,HORIZONTAL_ALIGNMENT_CENTER,r.size.x,16,Color("#30382e") if lit else Color("#e0dfcb"))
	actions.append([id,r])

func _draw() -> void:
	if not visible or not room:return
	var h=room.hud
	actions.clear()
	draw_rect(Rect2(Vector2.ZERO,size),Color("#171d1a"))
	var p:=plate()
	draw_rect(p,Color("#0b100e"))
	if frame:
		# Map the clipped rect back to the unchanged image region so zooming
		# never lets the photograph paint over the instrument column.
		var dest:=draw_area()
		var clipped:=dest.intersection(p)
		if clipped.has_area():
			var source:=Rect2((clipped.position-dest.position)/dest.size*frame.get_size(),clipped.size/dest.size*frame.get_size())
			draw_texture_rect_region(frame,clipped,source)
	if quiet:return
	draw_string(h.serif,Vector2(31,62),"观片台",HORIZONTAL_ALIGNMENT_LEFT,-1,36,Color("#eee6d1"))
	draw_string(h.mono,Vector2(171,59),"LIGHT TABLE     /     %02d – %02d"%[index+1,files.size()],HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("#b4bba4"))
	button("back",Rect2(size.x-116,27,84,37),"返回手记")
	var x:=size.x-292
	var pale:=Color("#d5d4bb")
	var soft:=Color("#b3b99f")
	draw_string(h.mono,Vector2(x,124),"FIELD 35   /   FRAME",HORIZONTAL_ALIGNMENT_LEFT,-1,14,soft)
	draw_string(h.serif,Vector2(x,165),"照片记录",HORIZONTAL_ALIGNMENT_LEFT,-1,29,pale)
	if information.has("mm"):
		draw_string(h.sans,Vector2(x,211),"第 %d 天   ·   %s   %s"%[information.day,room.state.TIMES[information.hour],"雨" if information.weather==1 else "晴"],HORIZONTAL_ALIGNMENT_LEFT,-1,17,pale)
		draw_string(h.sans,Vector2(x,245),Stock.STOCK[information.stock],HORIZONTAL_ALIGNMENT_LEFT,-1,19,pale)
		var aperture:="  f/%.1f"%information.aperture if information.aperture>0 else ""
		draw_string(h.mono,Vector2(x,278),"%.0f mm%s   %+.1f EV"%[information.mm,aperture,information.ev],HORIZONTAL_ALIGNMENT_LEFT,-1,17,pale)
		draw_string(h.sans,Vector2(x,307),"%d 次采样    ·    %.2f m"%[information.samples,information.distance],HORIZONTAL_ALIGNMENT_LEFT,-1,16,soft)
	else:
		draw_string(h.sans,Vector2(x,218),current_file.get_basename().get_slice("_",1),HORIZONTAL_ALIGNMENT_LEFT,247,17,pale)
	if information.has("width"):draw_string(h.mono,Vector2(x,338),"%d × %d     JPEG"%[information.width,information.height],HORIZONTAL_ALIGNMENT_LEFT,-1,15,soft)
	var by:=minf(443.,size.y-220.)
	draw_line(Vector2(x,by+1),Vector2(x+238,by+1),Color("#546356"))
	for i in hist.size():
		var px:=x+float(i)*238./hist.size()
		draw_line(Vector2(px,by),Vector2(px,by-50.*hist[i]),Color("#a9b79b"),2.0)
	var chosen:bool=room.atelier.data.chosen_file==current_file
	button("clear" if chosen else "negative",Rect2(x,size.y-171,249,42),"改用最新照片" if chosen else "装入暗房底片夹",not chosen)
	if Time.get_ticks_msec()<feedback_until:draw_string(h.sans,Vector2(x,size.y-100),feedback,HORIZONTAL_ALIGNMENT_LEFT,255,15,pale)
	elif chosen:draw_string(h.sans,Vector2(x,size.y-100),"这张照片已放入自选底片夹。",HORIZONTAL_ALIGNMENT_LEFT,255,15,soft)
	button("previous",Rect2(32,size.y-58,70,32),"上一张")
	if information.has("raw"):button("linear",Rect2(x,size.y-78,249,37),"R   查看线性底片")
	button("next",Rect2(110,size.y-58,70,32),"下一张")
	button("fit",Rect2(188,size.y-58,76,32),"%d %%"%roundi(zoom*100))
	draw_string(h.sans,Vector2(285,size.y-35),"滚轮放大　拖动平移　H 隐藏面板",HORIZONTAL_ALIGNMENT_LEFT,-1,15,soft)

func _input(e:InputEvent) -> void:
	if not visible:return
	var pos:=get_local_mouse_position()
	if e is InputEventMouseMotion:
		hover=pos
		if dragging:
			pan+=e.relative
			clamp_pan()
		queue_redraw()
	elif e is InputEventMouseButton:
		if e.button_index==MOUSE_BUTTON_LEFT:
			dragging=e.pressed and plate().has_point(pos)
			if e.pressed:
				for row in actions:
					if row[1].has_point(pos):act(row[0]);break
		elif e.pressed and plate().has_point(pos):
			if e.button_index==MOUSE_BUTTON_WHEEL_UP:magnify(1.28,pos)
			elif e.button_index==MOUSE_BUTTON_WHEEL_DOWN:magnify(1./1.28,pos)
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_ESCAPE,KEY_J:act("back")
			KEY_H:act("quiet")
			KEY_R:act("linear")
			KEY_LEFT:act("previous")
			KEY_RIGHT:act("next")
			KEY_ENTER:act("negative")
			KEY_0:act("fit")
	get_viewport().set_input_as_handled()
