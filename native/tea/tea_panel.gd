extends Control

const Brew=preload("res://tea/brewing.gd")
const SIZE:=Vector2(344,614)
const CREAM:=Color("#ede5ca")
const MUTED:=Color("#bdc7b0")
const LINE:=Color("#6c7969")
const BRASS:=Color("#dab77d")
var station
var buttons:Array=[]
var hover:=Vector2(-1,-1)
var journal:=false
var message:=""
var until:=0
var selected_page:=0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	hide()

func scale_ui() -> float:
	return minf(1.12,minf((size.y-25.)/SIZE.y,(size.x*.37)/SIZE.x))

func origin() -> Vector2:
	var s:=scale_ui()
	return Vector2(size.x-SIZE.x*s-15.,(size.y-SIZE.y*s)*.5)

func at_mouse() -> Vector2:return (get_local_mouse_position()-origin())/scale_ui()

func say(text_:String) -> void:
	message=text_
	until=Time.get_ticks_msec()+3700
	queue_redraw()

func text_(x:float,y:float,txt:String,px:int,color:=CREAM,font:Font=null,width:float=-1,align:=HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(font if font else station.room.hud.sans,Vector2(x,y),txt,align,width,px,color)

func button(id:String,r:Rect2,name_:String,active:=false,enabled:=true) -> void:
	var bg:=Color("#314139") if enabled else Color("#29362f")
	if active:bg=Color("#cfba8e")
	if enabled and r.has_point(hover):bg=bg.lightened(.10)
	draw_rect(r,bg)
	draw_rect(r,BRASS if active else LINE,false,1)
	text_(r.position.x,r.position.y+r.size.y*.66,name_,15,Color("#23312a") if active else (CREAM if enabled else LINE),null,r.size.x,HORIZONTAL_ALIGNMENT_CENTER)
	if enabled:buttons.append([id,r])

func bar(y:float,current:float,target:float,hi:float=1.) -> void:
	var rect:=Rect2(23,y,298,4)
	draw_rect(rect,Color("#536251"))
	draw_rect(Rect2(rect.position,Vector2(rect.size.x*clampf(current/hi,0,1),4)),BRASS)
	var x:=rect.position.x+rect.size.x*clampf(target/hi,0,1)
	draw_line(Vector2(x,y-3),Vector2(x,y+7),CREAM,1.5)

func _draw() -> void:
	if not visible or not station:return
	buttons.clear()
	draw_set_transform(origin(),0,Vector2.ONE*scale_ui())
	draw_rect(Rect2(Vector2.ZERO,SIZE),Color("#1e2c25f3"))
	draw_rect(Rect2(0,0,4,SIZE.y),BRASS)
	var d:Dictionary=station.d
	var h=station.room.hud
	text_(22,32,"PIER TEA COMPANY    /    No.07",13,BRASS,h.mono)
	text_(19,82,"窗边茶台" if not journal else "我的茶记",36,CREAM,h.serif)
	button("exit",Rect2(268,49,53,28),"离开")
	draw_line(Vector2(23,100),Vector2(321,100),LINE)
	if journal:
		if d.tastings.is_empty():
			text_(24,158,"茶记里还没有第一泡。",22,CREAM,h.serif)
			text_(24,206,"斟出茶，端起茶盏按 R 品尝。",16,MUTED)
		else:
			var pages:=ceili(d.tastings.size()/3.)
			selected_page=clampi(selected_page,0,pages-1)
			for i in 3:
				var n:int=d.tastings.size()-1-selected_page*3-i
				if n<0:break
				var rec:Dictionary=d.tastings[n]
				var y:=145.+i*130.
				text_(24,y,"DAY %02d     /     %.0f °C   •   %.0f s"%[rec.day,rec.temperature,rec.seconds],14,BRASS,h.mono)
				text_(23,y+33,Brew.LEAVES[rec.leaf]+"   "+Brew.strength_name(rec.strength),24,CREAM,h.serif)
				draw_multiline_string(h.sans,Vector2(24,y+63),Brew.note(rec.leaf,rec.strength),HORIZONTAL_ALIGNMENT_LEFT,293,16,2,MUTED)
			button("previous",Rect2(23,503,87,34),"上一页",false,selected_page>0)
			button("next",Rect2(116,503,87,34),"下一页",false,selected_page<pages-1)
			text_(230,527,"%d / %d"%[selected_page+1,pages],16,MUTED,h.mono)
		button("journal",Rect2(23,559,298,37),"回到茶台")
		return
	var leaf:int=d.leaf
	text_(23,133,"茶叶",16,MUTED)
	for i in 3:button("leaf"+str(i),Rect2(23+100*i,147,95,35),Brew.LEAVES[i],i==leaf)
	text_(23,211,"水壶",16,MUTED)
	text_(125,211,"%03d ml   /   %02d °C"%[roundi(d.water),roundi(d.temp)],17,CREAM,h.mono,195,HORIZONTAL_ALIGNMENT_RIGHT)
	bar(227,d.temp,Brew.T[leaf],100.)
	text_(23,256,"建议 %.0f °C　·　%s"%[Brew.T[leaf],"加热中" if d.heating else "炉盘关闭"],15,MUTED)
	button("heat",Rect2(23,271,159,35),"关炉盘   E" if d.heating else "开炉盘   E",d.heating)
	button("refill",Rect2(188,271,133,35),"补水至 320 ml")
	draw_line(Vector2(23,327),Vector2(321,327),LINE)
	text_(23,355,"滤壶",16,MUTED)
	text_(100,355,"%03d ml   /   %.1f s"%[roundi(d.brew),d.time],17,CREAM,h.mono,220,HORIZONTAL_ALIGNMENT_RIGHT)
	bar(370,d.extraction,1.,2.)
	text_(23,400,"已滤出茶叶" if d.strained else ("建议浸泡 %.0f 秒"%Brew.SOAK[leaf]),15,MUTED)
	button("pour",Rect2(23,414,170,39),"按住注水   Space",station.holding,not station.serving and not d.strained)
	button("serve",Rect2(199,414,122,39),"滤出并斟茶   F",false,d.brew>=6 and not station.serving)
	button("rinse",Rect2(23,464,104,32),"清洗滤壶",false,d.brew>0 or d.strained)
	button("empty",Rect2(133,464,89,32),"倒空茶盏",false,d.cup>0 and station.on_dock())
	button("pick",Rect2(228,464,93,32),"端起茶盏",false,station.on_dock())
	if Time.get_ticks_msec()<until:
		draw_multiline_string(h.sans,Vector2(23,528),message,HORIZONTAL_ALIGNMENT_LEFT,299,15,2,BRASS)
	else:
		text_(23,529,"注水时移动鼠标调整落点。",15,MUTED)
		text_(23,552,"茶盏   %d / 100 ml"%roundi(d.cup),15,MUTED)
	button("journal",Rect2(23,568,298,30),"翻看茶记    ·    %d 泡"%d.tastings.size())

func act(id:String) -> void:
	if id.begins_with("leaf"):station.select_leaf(int(id.right(1)))
	else:
		match id:
			"exit":station.close()
			"journal":journal=not journal
			"previous":selected_page-=1
			"next":selected_page+=1
			"heat":station.switch_heat()
			"refill":station.refill()
			"pour":station.pour(true)
			"serve":station.serve()
			"rinse":station.rinse()
			"empty":station.clear_cup()
			"pick":station.pick_cup()
	queue_redraw()

func _input(e:InputEvent) -> void:
	if not visible or not station or station.room.mode!="tea":return
	if e is InputEventMouseMotion:
		hover=at_mouse()
		if station.holding:
			station.aim=(station.aim+e.relative*Vector2(.00015,.00017)).clamp(Vector2(-.083,-.078),Vector2(.083,.078))
		queue_redraw()
	elif e is InputEventMouseButton:
		if e.button_index==MOUSE_BUTTON_LEFT:
			if e.pressed:
				for b in buttons:
					if b[1].has_point(at_mouse()):act(b[0]);break
			else:station.pour(false)
		elif e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			station.room.camera.fov=clampf(station.room.camera.fov+(2 if e.button_index==MOUSE_BUTTON_WHEEL_DOWN else -2),33,51)
	elif e is InputEventKey and not e.echo:
		var key:int=e.physical_keycode if e.physical_keycode else e.keycode
		if key==KEY_SPACE and not journal:station.pour(e.pressed)
		elif e.pressed:
			match key:
				KEY_ESCAPE:act("exit")
				KEY_J:act("journal")
				KEY_E:
					if not journal:act("heat")
				KEY_F:
					if not journal:act("serve")
				KEY_V:station.room.tape.toggle()
				KEY_1,KEY_2,KEY_3:
					if not journal:station.select_leaf(key-KEY_1)
				KEY_LEFT:station.aim.x=clampf(station.aim.x-.008,-.083,.083)
				KEY_RIGHT:station.aim.x=clampf(station.aim.x+.008,-.083,.083)
	get_viewport().set_input_as_handled()
