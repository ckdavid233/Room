extends Control

signal chosen(action:String)
const IVORY:=Color("#faf4df")
const PALE:=Color("#c6d0b2")
const INK:=Color("#202820")
const PANEL:=Color("#171d1af4")
var room
var sans:=SystemFont.new()
var serif:=SystemFont.new()
var mono:=SystemFont.new()
const Kraft=preload("res://guide/kraft.gd")
var kraft=Kraft.new()
const PAPER_HAND_PATH="res://guide/fonts/MaShanZheng-Regular.ttf"
var paper_fallback:=SystemFont.new()
var paper_title:Font=paper_fallback
var paper_body:Font=paper_fallback
var ink_keys:=RegEx.new()
var buttons:Array=[]
var fade_top:GradientTexture2D
var fade_bottom:GradientTexture2D
var album:Array=[]
var album_page:=0
var notice:=""
var notice_until:=0
var flash:=0.0
var transition_alpha:=0.0
var hover_pos:=Vector2(-1,-1)
var interaction_guide_open:=true
var settings_group:=""
var build_label:String=preload("res://build_info.gd").label()
const Ritual=preload("res://home/ritual.gd")
var ritual_page:Dictionary={}
var ritual_open:=false
var ritual_notice:=""
var ritual_notice_until:=0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	sans.font_names=PackedStringArray(["Microsoft YaHei UI","Segoe UI","Arial"])
	serif.font_names=PackedStringArray(["Georgia","SimSun","Microsoft YaHei"])
	mono.font_names=PackedStringArray(["Consolas","Microsoft YaHei UI"])
	paper_fallback.font_names=PackedStringArray(["KaiTi","Microsoft YaHei UI","Segoe UI"])
	if ResourceLoader.exists(PAPER_HAND_PATH):
		var handwritten:=load(PAPER_HAND_PATH) as FontFile
		if handwritten:
			handwritten.fallbacks=[paper_fallback]
			paper_title=handwritten
			paper_body=handwritten
	ink_keys.compile("(?<![A-Za-z0-9])(?:Backspace|Enter|Shift|Space|Ctrl|Tab|Esc|F[1-9][0-9]?|WASD|[A-Z])(?![A-Za-z0-9])")
	kraft.prepare()
	fade_top=gradient(Color(0.035,.05,.039,.63), Color(0,0,0,0))
	fade_bottom=gradient(Color(0,0,0,0), Color(.025,.035,.028,.90))

func gradient(a:Color,b:Color) -> GradientTexture2D:
	var tex:=GradientTexture2D.new()
	tex.gradient=Gradient.new()
	tex.gradient.colors=PackedColorArray([a,b])
	tex.fill_from=Vector2.ZERO
	tex.fill_to=Vector2(0,1)
	tex.width=2
	tex.height=256
	return tex

func line_text(at:Vector2, value:String, font_size:int, color:=IVORY, font:Font=null, width:float=-1, align:=HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(font if font else sans,at,value,align,width,font_size,color)

## Chinese remains brush lettering; functional key names keep a distinct, clear Latin face.
func ink_spans(value:String,face:Font) -> Array:
	var spans:Array=[]
	var offset:=0
	for found in ink_keys.search_all(value):
		var start:=found.get_start()
		if start>offset:spans.append([value.substr(offset,start-offset),face])
		spans.append([found.get_string(),mono])
		offset=found.get_end()
	if offset<value.length():spans.append([value.substr(offset),face])
	return spans

func ink_width(value:String,font_size:int,face:Font) -> float:
	var w:=0.
	for span:Array in ink_spans(value,face):
		w+=span[1].get_string_size(span[0],HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
	return w

func ink_line(at:Vector2,value:String,font_size:int,color:Color,face:Font,width:float=-1.,align:=HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var spans:=ink_spans(value,face)
	if spans.is_empty():return
	var x:=at.x
	if width>=0. and align!=HORIZONTAL_ALIGNMENT_LEFT:
		x+=maxf(0.,width-ink_width(value,font_size,face))*(.5 if align==HORIZONTAL_ALIGNMENT_CENTER else 1.)
	for span:Array in spans:
		draw_string(span[1],Vector2(x,at.y),span[0],HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,color)
		x+=span[1].get_string_size(span[0],HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x

## Add a stable, very small baseline and angle change to a few real handwritten glyphs.
## Instruction paragraphs and shortcut keys stay on an even baseline for readability.
func paper_heading(at:Vector2,value:String,font_size:int,color:=Kraft.INK) -> void:
	var x:=0.
	for i in value.length():
		var ch:=value.substr(i,1)
		var code:=value.unicode_at(i)
		var span:=paper_title.get_string_size(ch,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
		if code>=0x3400 and code<=0x9fff:
			var shift:=float(posmod(code*7+i*5,7)-3)*.24
			var angle:=deg_to_rad(float(posmod(code+i*3,9)-4)*.42)
			draw_set_transform(at+Vector2(x+span*.5,shift),angle)
			draw_string(paper_title,Vector2(-span*.5,0),ch,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,color)
		else:
			draw_set_transform(at+Vector2(x,0))
			draw_string(paper_title,Vector2.ZERO,ch,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,color)
		x+=span
	draw_set_transform(Vector2.ZERO)

func button(id:String, rect:Rect2, title:String, primary:=false) -> void:
	var hover:=rect.has_point(hover_pos)
	var bg:Color
	if primary:
		bg=Color("#fff9e8") if hover else IVORY
	else:
		bg=Color(.85,.88,.8,.23) if hover else Color(.09,.12,.095,.74)
	draw_rect(rect,bg)
	draw_rect(rect,Color(1,1,1,.5 if hover else .23),false,1)
	line_text(rect.position+Vector2(0,rect.size.y/2+6),title,17,INK if primary else IVORY,sans,rect.size.x,HORIZONTAL_ALIGNMENT_CENTER)
	buttons.append([id,rect])

func _input(event:InputEvent) -> void:
	if room and room.ready_for_play and room.mode=="play" and not room.in_transition and not room.quiet_walk:
		if event is InputEventKey and event.pressed and not event.echo:
			var key:int=event.physical_keycode if event.physical_keycode!=0 else event.keycode
			if key==KEY_F7:
				ritual_open=not ritual_open
				get_viewport().set_input_as_handled()
				queue_redraw()
				return
			if key==KEY_N and ritual_open and not ritual_state().active:
				if Ritual.begin(ritual_state(),ritual_snapshot(),int(room.s.day)):
					ritual_notice="新的一页开始了"
					ritual_notice_until=Time.get_ticks_msec()+3300
					room.save_game()
				get_viewport().set_input_as_handled()
				queue_redraw()
				return

	if room and room.ready_for_play and room.mode in ["play","mirror"] and not room.in_transition:
		if event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode==KEY_F6 or event.keycode==KEY_F6):
			interaction_guide_open=not interaction_guide_open
			get_viewport().set_input_as_handled()
			queue_redraw()
			return
	if event is InputEventMouseMotion and Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:
		hover_pos=get_local_mouse_position()
		var hover:=false
		for btn in buttons:
			hover=hover or btn[1].has_point(hover_pos)
		mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND if hover else Control.CURSOR_ARROW
		queue_redraw()
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:
		for btn in buttons:
			if btn[1].has_point(get_local_mouse_position()):
				get_viewport().set_input_as_handled()
				chosen.emit(btn[0])
				return

func tell(message:String) -> void:
	notice=message
	notice_until=Time.get_ticks_msec()+3300
	queue_redraw()

func panel(w:float,h:float, small:String,big:String) -> Vector2:
	var p:=(size-Vector2(w,h))/2
	draw_rect(Rect2(Vector2.ZERO,size),Color(.025,.04,.03,.48))
	draw_rect(Rect2(p,Vector2(w,h)),PANEL)
	draw_rect(Rect2(p,Vector2(w,h)),Color("#b7b7a45e"),false,1)
	line_text(p+Vector2(35,42),small,14,PALE,mono)
	line_text(p+Vector2(32,91),big,36,IVORY,serif)
	draw_line(p+Vector2(34,111),p+Vector2(w-34,111),Color("#9fba9d57"))
	button("back",Rect2(p+Vector2(w-87,28),Vector2(52,37)),"返回")
	return p

func brand() -> void:
	var p:=Vector2(48,38)
	var mark:=Rect2(p,Vector2(26,34))
	draw_rect(mark,IVORY,false,1.9)
	draw_line(p+Vector2(8.5,1),p+Vector2(8.5,33),IVORY,1.25)
	draw_line(p+Vector2(9,20),p+Vector2(25,12),IVORY,1.4)
	draw_line(p+Vector2(10,24),p+Vector2(25,17),IVORY,1.0)
	line_text(p+Vector2(43,27),"栖 间",24)
	draw_line(p+Vector2(116,6),p+Vector2(116,29),Color(1,1,1,.35),1)
	line_text(p+Vector2(133,25),"A F T E R L I G H T",17,IVORY,serif)

func menu() -> void:
	draw_texture_rect(fade_top,Rect2(0,0,size.x,190),false)
	draw_texture_rect(fade_bottom,Rect2(0,size.y*.45,size.x,size.y*.55),false)
	brand()
	button("settings",Rect2(size.x-156,35,111,42),"游戏设置")
	var h:int=room.s.hour
	var y:=size.y-201
	line_text(Vector2(52,y-40),"DAY  %02d    /    %s" % [room.s.day,room.state.ENGLISH[h]],16,PALE,mono)
	line_text(Vector2(48,y+29),["晨光初醒","窗边的午后","日落之前","夜灯微明"][h],57,IVORY,serif)
	var note:="七号住宅　·　木移门后是卧室，厨房里的水壶刚好够泡一杯。"
	if room.post.d.sent.size()>0:note="下次睡醒时，去门口看看有没有回信。" if room.post.pending() else "远灯岛又来信了。"
	if room.post.complete():note="远灯岛的折页册，已经回到了七号房。"
	line_text(Vector2(53,y+71),note,19)
	button("play",Rect2(52,size.y-98,154,49),"继续生活" if room.entered else "回到家中",true)
	button("journal",Rect2(219,size.y-98,144,49),"光影手记")
	button("ferry_notes",Rect2(377,size.y-98,158,49),"末班渡轮")
	button("guide",Rect2(549,size.y-98,144,49),"入住手册")
	line_text(Vector2(size.x-277,size.y-111),room.clockwork.stamp,54,IVORY,serif,225,HORIZONTAL_ALIGNMENT_RIGHT)
	line_text(Vector2(size.x-290,size.y-78),"%s   /   相册  %02d" % [room.state.HOURS[h],room.photo_count],16,PALE,sans,236,HORIZONTAL_ALIGNMENT_RIGHT)
	draw_line(Vector2(size.x-176,size.y-52),Vector2(size.x-53,size.y-52),Color(1,1,1,.47))

func hud() -> void:
	if room.mode=="photo" and room.field_camera.quiet and not room.saving_photo:return
	if room.mode=="play" and room.quiet_walk:return
	if room.mode=="photo":
		draw_texture_rect(fade_bottom,Rect2(0,size.y-94,size.x,94),false)
		draw_texture_rect(fade_top,Rect2(0,0,size.x,78),false)
	else:
		draw_texture_rect(fade_bottom,Rect2(0,size.y-66,size.x,66),false,Color(1,1,1,.48))
		draw_texture_rect(fade_top,Rect2(0,0,size.x,59),false,Color(1,1,1,.55))
	line_text(Vector2(36,43),"%s   /   %s" % [room.clockwork.stamp,room.state.HOURS[room.s.hour]],18,IVORY)
	if room.tape.is_recording:
		draw_circle(Vector2(43,71),4.5,Color("#e3a185"),true,-1,true)
		line_text(Vector2(55,77),"REC   %04.1f / 24"%room.tape.elapsed,16,IVORY,mono)
		for i in 12:
			draw_rect(Rect2(215+5*i,65,3,11),PALE if i<clampf(sqrt(room.tape.meter)*28,0,12) else Color("#687467"))
	if room.mode=="photo":
		for u in [1.0/3,2.0/3]:
			draw_line(Vector2(size.x*u,0),Vector2(size.x*u,size.y),Color(1,1,1,.14))
			draw_line(Vector2(0,size.y*u),Vector2(size.x,size.y*u),Color(1,1,1,.14))
		var optics=room.field_camera
		line_text(Vector2(34,size.y-36),"F  快门      滚轮  焦距      Tab  光圈      B  胶片      K  操作      P  收起",17)
		line_text(Vector2(size.x-520,43),optics.readout(),17,IVORY,mono,485,HORIZONTAL_ALIGNMENT_RIGHT)
		var backend:String="RAW + JPEG" if optics.digital_raw and not room.rolls.armed() else optics.STOCK[optics.profile.stock]
		line_text(Vector2(size.x-385,72),backend+"    /    "+room.render_label(),15,PALE,sans,350,HORIZONTAL_ALIGNMENT_RIGHT)
		if room.rolls.phase()=="camera":
			line_text(Vector2(34,105),room.rolls.readout() if room.rolls.armed() else "即时照片   /   L 切换到胶卷",16,IVORY,mono)
			if room.rolls.armed():line_text(Vector2(34,size.y-67),"X 过片　 Y 双重曝光　 U 回卷　 L 切换即时照片",16,PALE)
		if optics.guide:
			var info:=Rect2(size.x-409,size.y-251,374,166)
			draw_rect(info,Color("#202a23ed"))
			line_text(info.position+Vector2(18,31),"FIELD 35   /   取景器",18,IVORY,serif)
			line_text(info.position+Vector2(18,63),"[  ]  曝光补偿，一格为 ⅓ 档",16)
			line_text(info.position+Vector2(18,90),"中键或 M  锁焦　 Shift + 滚轮  手动对焦",16)
			line_text(info.position+Vector2(18,116),"Q / E  升降机位　 H  隐藏取景信息",16)
			line_text(info.position+Vector2(18,143),"T 接上数字后背，保存线性 OpenEXR。",15,PALE)
		if room.saving_photo:
			var panel_rect:=Rect2(size*.5-Vector2(128,33),Vector2(256,66))
			draw_rect(panel_rect,Color(.045,.065,.052,.91))
			line_text(panel_rect.position+Vector2(0,28),"正在曝光     %d %%"%roundi(room.shutter_progress*100),17,IVORY,sans,256,HORIZONTAL_ALIGNMENT_CENTER)
			var bar:=Rect2(panel_rect.position+Vector2(23,45),Vector2(210,2))
			draw_rect(bar,Color("#536054"))
			bar.size.x*=room.shutter_progress
			draw_rect(bar,PALE)
	else:
		var c:=size*.5
		if room.linen.grabbed>=0:
			var linen=room.linen
			var hand:Vector2=room.camera.unproject_position(linen.rig.to_global(linen.points[linen.grabbed]))
			var point:Vector2=room.camera.unproject_position(linen.rig.to_global(linen.target))
			draw_line(hand,point,Color(1,.92,.71,.66),1.25,true)
			draw_arc(hand,8.0,0,TAU,32,Color(1,.92,.71,.87),1.3,true)
		draw_circle(c,3.9 if room.action_id!="" else 2.3,Color(0,0,0,.65),true,-1,true)
		draw_circle(c,2.4 if room.action_id!="" else 1.35,IVORY,true,-1,true)
		if room.prompt!="":
			var sign_y:=minf(size.y-96.,c.y+30.)
			if size.x<900. and size.y>=410.:sign_y=maxf(sign_y,minf(338.,size.y-96.))
			paper_sign("action",str(room.prompt),sign_y,17)
		if not room.forest_visit.active:room.guide.nav(self)
		var controls:="WASD  移动       E  互动       P  相机       J  光影手记       F1  手册       F7  居家手记"
		if room.forest_visit.active:controls="WASD  漫步       E  互动       F6  指南"
		elif room.s.recorder:controls+="       V  收音"
		line_text(Vector2(34,size.y-35),controls,16)
		line_text(Vector2(size.x-220,size.y-35),"Esc   返回前院" if room.forest_visit.active else "Esc   暂停",15,PALE,sans,182,HORIZONTAL_ALIGNMENT_RIGHT)


## Keep recipe guidance read-only: the kitchen remains the source of truth.
static func breakfast_guidance(d:Dictionary,holding_plate:bool,door_travel:float,target:String) -> PackedStringArray:
	match str(d.get("stage","empty")):
		"empty":
			if target not in ["home_fridge","home_eggs","home_board","home_hob"]:return PackedStringArray()
			if not d.get("fridge",false):return PackedStringArray(["早餐  1/7","对准冰箱门，按 E 打开","再找中层搁架上的鸡蛋。"])
			if door_travel<.72:return PackedStringArray(["早餐  1/7","等冷藏门打开","对准中层的鸡蛋，按 E 取用。"])
			return PackedStringArray(["早餐  1/7","对准冰箱中层的鸡蛋，按 E","取出的鸡蛋会放到岛台砧板。"])
		"raw":
			return PackedStringArray(["早餐  2/7","到岛台对准砧板，按 E 打蛋","不用再次拿起鸡蛋。"])
		"prepped":
			return PackedStringArray(["早餐  3/7","到抽油烟机下的平底锅前，按 E 下锅","默认开中火；对准灶台按 R 调火。"])
		"frying":
			if d.get("flipped",false):return PackedStringArray(["早餐  4/7","已翻面：对准灶台，按 E 盛盘","想煎熟一些就再等会儿。盛盘后自动关火。"])
			if float(d.get("cook",0.0))>=7.0:return PackedStringArray(["早餐  4/7","蛋白已定形：对准灶台，按 E 翻面","翻面后再按一次 E 盛盘。"])
			if int(d.get("heat",0))==0:return PackedStringArray(["早餐  4/7","灶台没有开火：对准灶台，按 R 开火","等蛋白定形，提示会自动切到翻面。"])
			return PackedStringArray(["早餐  4/7","正在煎，等蛋白定形","保持开火；提示会自动切到翻面。"])
		"served":
			if holding_plate:return PackedStringArray(["早餐  5/7","端着餐盘按 R 品尝","也可以端到阳台小桌旁，再按 T 就座。"])
			return PackedStringArray(["早餐  5/7","对准盛着煎蛋的餐盘，按 E 吃","也可以按 R 端起餐盘。"])
		"dish":
			if holding_plate:return PackedStringArray(["早餐  6/7","走到水槽，准星对着槽底，按 F","餐盘放稳后，再操作水龙头。"])
			return PackedStringArray(["早餐  6/7","对准用过的白瓷餐盘，按 E 端起","把盘子端到水槽。"])
		"sink":
			if d.get("tap",false):return PackedStringArray(["早餐  7/7","对准已打开的水龙头，按 E 冲洗","洗干净的盘子会回到岛台。"])
			return PackedStringArray(["早餐  7/7","对准水龙头，按 E 打开","开水后再按一次 E 冲洗。"])
	return PackedStringArray()

func guide_wrapped(value:String,max_width:float,font_size:int,split_actions:=true) -> PackedStringArray:
	var lines:=PackedStringArray()
	var groups:=value.split(" / ",false) if split_actions else PackedStringArray([value])
	for phrase in groups:
		var line:=""
		for character in phrase.strip_edges():
			if not line.is_empty() and paper_body.get_string_size(line+character,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>max_width:
				lines.append(line.strip_edges())
				line=""
			line+=character
		if not line.is_empty():lines.append(line.strip_edges())
	return lines

func paper_sign(slot:String,value:String,y:float,font_size:int) -> void:
	var max_width:=minf(size.x-44.,700.)
	if max_width<120.:return
	var width:=clampf(ink_width(value,font_size,paper_body)+46.,104.,max_width)
	var lines:=guide_wrapped(value,width-42.,font_size,false)
	var height:=18.+float(lines.size())*22.
	var rect:=Rect2(floorf((size.x-width)*.5),y,width,height)
	kraft.piece(self,slot,rect,2 if slot=="action" else 3)
	for i in lines.size():
		ink_line(rect.position+Vector2(0,24.+float(i)*22.),lines[i],font_size,Kraft.INK,paper_body,width,HORIZONTAL_ALIGNMENT_CENTER)

func interaction_guide() -> void:
	if size.x<540:return
	var width:=minf(360.,size.x*.43)
	var y:=286. if room.budget.display else 112.
	var right:=size.x-34.
	var full_label:="F6  操作指南"
	if not interaction_guide_open:
		var tab:=Rect2(right-145.,y,145.,34.)
		kraft.piece(self,"guide_tab",tab,0)
		ink_line(tab.position+Vector2(0,23),full_label,15,Kraft.INK,paper_title,tab.size.x,HORIZONTAL_ALIGNMENT_CENTER)
		return
	var info:=PackedStringArray()
	if room.mode=="mirror":
		info=PackedStringArray(["穿衣镜","R 哈气，按住左键在雾面写字","G 擦净；P 拍照；E 退开。"])
	else:
		var d:Dictionary=room.home.d
		if room.forest_visit.active:
			info=PackedStringArray(["林溪小径","对准值守屋的门、巡溪簿或桌灯按 E。","返程可以对准来路的石灯按 E，或按 Esc。"])
		elif str(room.action_id)=="home_forest_trail":
			info=PackedStringArray(["林溪小径","E 前往林溪，随时 Esc 回来。"])
		elif str(room.action_id).begins_with("home_garden_"):
			info=PackedStringArray(["角落花圃","R 选种，E 播种；拿浇水壶按 F，或等露天花盆淋雨。","开花后可保留，或按 E 剪一枝插入旁边花瓶。"])
		elif str(room.action_id).begins_with("home_cipher_"):
			info=PackedStringArray(["归巢窗格","E 看题签，R / E 反拨 / 正拨。","拨好后对准窗闩按 E 验证。"])
		elif room.home.courtyard and str(room.action_id).begins_with("home_entry_"):
			info=PackedStringArray(["出门去院子",str(room.prompt)])
		elif room.home.courtyard and room.home.courtyard.contains(room.player.position):
			info=PackedStringArray(["院子","新花圃在院子尽头的矮墙边。","信箱沿石路走；回家找带灯的门。"])
		else:info=breakfast_guidance(d,room.home.household.holding_plate(),float(room.home.frac.get("fridge",0.)),room.action_id)
		if info.is_empty() and not str(room.prompt).is_empty():
			info=PackedStringArray(["当前互动",str(room.prompt)])
	if info.is_empty():
		var tab:=Rect2(right-198.,y,198.,34.)
		kraft.piece(self,"guide_tab",tab,0)
		ink_line(tab.position+Vector2(16,23),"操作指南   ·   F6 收起",15,Kraft.INK,paper_title)
		return
	var body:=PackedStringArray()
	for ix in range(1,info.size()):
		body.append_array(guide_wrapped(info[ix],width-32.,17))
	var height:=54.+float(body.size())*23.
	var p:=Vector2(right-width,y)
	kraft.piece(self,"guide_sheet",Rect2(p,Vector2(width,height)),0)
	paper_heading(p+Vector2(18,28),info[0],22)
	ink_line(p+Vector2(width-108.,26),"F6 收起",15,Kraft.MUTED,paper_body,87.,HORIZONTAL_ALIGNMENT_RIGHT)
	kraft.rule(self,p+Vector2(18,38),width-39.)
	for i in body.size():
		ink_line(p+Vector2(16,59.+23.*float(i)),body[i],17,Kraft.INK,paper_body)



func ritual_state() -> Dictionary:
	if ritual_page.is_empty():
		ritual_page=Ritual.restore(room.s.ritual)
		room.s.ritual=ritual_page
	return ritual_page

func ritual_snapshot() -> Dictionary:
	return Ritual.snapshot(room.home.d,room.home.household.coffee.d,room.tea.d)

## Called before the room writes its normal save; records only actual gameplay.
func remember_ritual() -> void:
	var page:=ritual_state()
	if not page.active:return
	var entries:=Ritual.observe(page,ritual_snapshot(),int(room.s.day))
	if entries.is_empty():return
	ritual_notice="这页写好了" if not page.active else "记下了："+entries[-1]
	ritual_notice_until=Time.get_ticks_msec()+4400
	queue_redraw()

func ritual_hud() -> void:
	if size.x<540:return
	var page:=ritual_state()
	var done:Dictionary=page.done
	var count:=done.size()
	var active:bool=page.active
	var fresh:=Time.get_ticks_msec()<ritual_notice_until
	if not ritual_open and not active and not fresh:return
	var p:=Vector2(35,112)
	if not ritual_open:
		var card:=Rect2(p,Vector2(258,60 if fresh else 35))
		kraft.piece(self,"ritual_tab",card,1)
		ink_line(p+Vector2(16,23),"居家手记   %d/3  ·  F7 展开"%count,16,Kraft.INK,paper_title)
		if fresh:line_text(p+Vector2(16,46),ritual_notice,15,Kraft.MUTED,paper_body)
		return
	var w:=minf(308.,size.x*.43)
	var h:=197. if active else 214.
	kraft.piece(self,"ritual_leaf",Rect2(p,Vector2(w,h)),1)
	paper_heading(p+Vector2(17,28),"居家手记  %d/3"%count,22)
	ink_line(p+Vector2(w-91.,26),"F7 收起",15,Kraft.MUTED,paper_body,72.,HORIZONTAL_ALIGNMENT_RIGHT)
	for i in Ritual.ORDER.size():
		var start:=p+Vector2(17.+float(i)*(w-30.)/3.,40)
		var width:=(w-47.)/3.
		if done.has(Ritual.ORDER[i]):
			draw_line(start,start+Vector2(width,0.7),Kraft.PENCIL,2.1,true)
		else:kraft.rule(self,start,width)
	for i in Ritual.ORDER.size():
		var key:String=Ritual.ORDER[i]
		var finished:=done.has(key)
		var y:=66.+25.*float(i)
		var mark:=p+Vector2(20,y-5.)
		if finished:
			draw_polyline(PackedVector2Array([mark+Vector2(-4,0),mark+Vector2(-.5,3.2),mark+Vector2(5.5,-4.6)]),Kraft.PENCIL,1.8,true)
		else:draw_circle(mark,3.1,Kraft.MUTED,false,1.1,true)
		line_text(p+Vector2(32,y),str(done[key]) if finished else str(Ritual.TITLES[key]),17,Kraft.INK,paper_body)
	line_text(p+Vector2(14,150),ritual_notice if fresh else ("顺序不限，进度自动保存。" if active else ("这页已保存。" if count==3 else "自愿记录，随时都可以开始。")),14,Kraft.MUTED,paper_body)
	if active:
		var hint:="完成后会自动写进这页。"
		if not done.has("meal"):hint="煎蛋不熟悉？对准冰箱看右上角。"
		elif not done.has("drink"):hint="窗边泡茶，或在厨房手冲。"
		elif not done.has("wash"):hint="端盘到水槽，按 F 放好再冲洗。"
		ink_line(p+Vector2(16,175),hint,14,Kraft.MUTED,paper_body)
	else:
		ink_line(p+Vector2(16,178),"N  写下一页" if count==3 else "N  开始记录",16,Kraft.INK,paper_title)
		if int(page.last.day)>0:line_text(p+Vector2(16,197),"最近完成：第 %d 天"%int(page.last.day),14,Kraft.MUTED,paper_body)


func journal() -> void:
	var p:=panel(908,584,"FIELD NOTES    /    CONTACT SHEET","光影手记")
	var count:int=room.s.stamps.size()
	line_text(p+Vector2(35,146),("四时典藏已完成" if count==4 else "四时拍摄委托")+"    %d / 4"%count,18,PALE)
	for i in 4:
		var x:=p.x+35+(i%2)*428
		var y:=p.y+172+floori(i/2.0)*67
		var done:bool=i in room.s.stamps
		draw_circle(Vector2(x+8,y+5),6,PALE if done else Color("#8c9e8a"),done,1.5,true)
		line_text(Vector2(x+24,y+11),room.state.TITLES[i]+("  ✓" if done else ""),18)
		line_text(Vector2(x+24,y+35),room.state.HINTS[i],15,Color("#c3c9ba"))
	draw_line(p+Vector2(35,303),p+Vector2(874,303),Color("#9fba9d57"))
	line_text(p+Vector2(35,337),"我的照片   /   %d"%room.photo_count,17,PALE)
	if album.is_empty():
		line_text(p+Vector2(36,411),"拿起相机，按 F 留下第一张照片。",19)
	for i in album.size():
		var r:=Rect2(p+Vector2(35+i*215,355),Vector2(195,115))
		draw_texture_rect(album[i].texture,r,false)
		draw_rect(r,Color("#d6dac1"),false,1)
		line_text(r.position+Vector2(0,138),album[i].label,14,PALE)
		buttons.append(["image_%d"%i,r])
	button("folder",Rect2(p+Vector2(35,515),Vector2(145,40)),"照片文件夹")
	button("ferry_notes",Rect2(p+Vector2(192,515),Vector2(150,40)),"渡口手记")
	button("letters",Rect2(p+Vector2(354,515),Vector2(150,40)),"远灯岛来信")
	if album_page>0:
		button("prev",Rect2(p+Vector2(685,515),Vector2(84,40)),"上一页")
	if (album_page+1)*4<room.photo_count:
		button("next",Rect2(p+Vector2(783,515),Vector2(84,40)),"下一页")

func settings() -> void:
	var tall:=610. if settings_group!="" else 515.
	var p:=panel(748,tall,"PREFERENCES","游戏设置")
	line_text(p+Vector2(35,144),"画质预设",19,IVORY)
	for i in 4:
		var q:int=[0,1,3,2][i]
		button("quality_%d"%q,Rect2(p+Vector2(34+i*173,156),Vector2(166,38)),["流畅光栅","均衡光追","静止路径参考","精致实时光追"][q],q==room.s.quality)
	var description:=["优先保证流畅，适合大多数电脑。","平衡实时光照和走动性能。","停下观察时使用；走动时减少采样。","走动时也保留实时光追，开销最高。"]
	line_text(p+Vector2(35,217),description[int(room.s.quality)],16,PALE)
	button("sound",Rect2(p+Vector2(35,235),Vector2(166,37)),"音效  ·  "+("开启" if room.s.sound else "静音"))
	button("fullscreen",Rect2(p+Vector2(211,235),Vector2(147,37)),"切换全屏")
	line_text(p+Vector2(376,259),"游玩中按 F3 看帧时间",15,PALE)
	var titles:={"display":"画面细节","controls":"操作与视角","world":"人物与环境"}
	var summaries:={"display":"重建、镜面","controls":"步态、鼠标、身体显示","world":"人物模型、盘子水花、时钟"}
	var y:=294.
	for key:String in ["display","controls","world"]:
		var opened:=settings_group==key
		button("settings_group_"+key,Rect2(p+Vector2(35,y),Vector2(679,39)),("−  " if opened else "+  ")+titles[key],opened)
		line_text(p+Vector2(424,y+25),summaries[key],15,(INK if opened else PALE),sans,270.,HORIZONTAL_ALIGNMENT_RIGHT)
		y+=47.
		if opened:y+=settings_details(key,p+Vector2(35,y-1.))
	button("quit",Rect2(p+Vector2(35,tall-57.),Vector2(158,39)),"保存并退出")
	line_text(p+Vector2(376,tall-34.),"构建  "+build_label,14,PALE,sans,338.,HORIZONTAL_ALIGNMENT_RIGHT)

func settings_details(which:String,at:Vector2) -> float:
	match which:
		"display":
			button("upscaler",Rect2(at,Vector2(209,36)),"重建  ·  "+room.budget.reconstruction_label())
			button("mirror_detail",Rect2(at+Vector2(219,0),Vector2(184,36)),"镜面  ·  "+["省资源","自适应","高细节"][room.s.mirror_detail])
			var size_out:Vector2i=room.get_window().size
			var internal:Vector2i=Vector2i(Vector2(size_out)*room.get_viewport().scaling_3d_scale)
			line_text(at+Vector2(2,58),"%s  ·  %d × %d 输出  /  %d × %d 内部"%[room.render_label(),size_out.x,size_out.y,internal.x,internal.y],14,PALE,mono)
			return 74.
		"controls":
			button("head_motion",Rect2(at,Vector2(156,36)),"步态  ·  "+["关闭","舒缓","自然"][room.s.head_motion])
			button("sensitivity",Rect2(at+Vector2(166,0),Vector2(176,36)),"鼠标  ·  "+["舒缓","标准","灵敏"][room.s.sensitivity])
			button("hand",Rect2(at+Vector2(352,0),Vector2(155,36)),"身体  ·  "+("可见" if room.s.hand else "隐藏"))
			return 46.
		"world":
			button("rocketbox_avatar",Rect2(at,Vector2(165,36)),"人物  ·  "+("新版" if room.s.rocketbox_avatar else "原版"))
			button("water_splash",Rect2(at+Vector2(175,0),Vector2(185,36)),"盘子水花  ·  "+("模拟" if room.simulated_plate_spray() else "经典"))
			button("time_speed",Rect2(at+Vector2(370,0),Vector2(209,36)),"房间时钟  ·  "+room.clockwork.SPEED_LABELS[int(room.clockwork.data.speed)])
			var model_note:="人物设定下次启动生效。"
			if "--rocketbox-resident" in OS.get_cmdline_user_args():model_note="本次由快捷入口启用新版人物；此处保存下次常规启动的选择。"
			line_text(at+Vector2(2,57),model_note,14,PALE)
			return 72.
	return 0.

func rest_panel() -> void:
	var p:=panel(688,427,"BEDSIDE    /    REST","睡到什么时候？")
	line_text(p+Vector2(35,157),"拉过被子，醒来时换一种光线。",18,PALE)
	for i in 4:
		button("sleep_%d"%i,Rect2(p+Vector2(35+i*156,190),Vector2(145,65)),room.state.HOURS[i]+"  "+room.state.TIMES[i],i==(int(room.s.hour)+1)%4)
	line_text(p+Vector2(35,306),"醒来时的天气",17)
	for i in 3:
		button("forecast_%d"%i,Rect2(p+Vector2(205+i*149,279),Vector2(139,42)),["按预报","放晴","下雨"][i],i==room.s.forecast)
	line_text(p+Vector2(35,381),"第 %d 天    /    窗外%s"%[room.s.day,"阵雨" if room.s.weather==1 else "晴"],15,PALE,mono)
	button("lie",Rect2(p+Vector2(433,349),Vector2(196,41)),"回到枕边" if room.bed_rest.active else "先躺下歇一会儿")
	if room.clockwork.data.armed:button("sleep_alarm",Rect2(p+Vector2(213,349),Vector2(202,41)),"闹铃唤醒  "+room.clockwork.time_text(room.clockwork.alarm_at))

func _draw() -> void:
	buttons.clear()
	if not room or not room.ready_for_play:
		draw_rect(Rect2(Vector2.ZERO,size),INK)
		line_text(Vector2(0,size.y*.5),"栖间   Afterlight",30,IVORY,serif,size.x,HORIZONTAL_ALIGNMENT_CENTER)
		var status:="正在准备住宅…"
		if room:
			var current:Variant=room.get("load_status")
			if current is String and not current.is_empty():status=current
		line_text(Vector2(0,size.y*.5+37.),status,16,PALE,sans,size.x,HORIZONTAL_ALIGNMENT_CENTER)
		return
	match room.mode:
		"menu":menu()
		"turntable":room.deck.draw(self)
		"boatyard":room.boatyard.draw(self)
		"film_tank":room.rolls.draw(self)
		"bird_notes":room.visitor.draw(self)
		"mirror":
			draw_texture_rect(fade_bottom,Rect2(0,size.y-94,size.x,94),false)
			line_text(Vector2(36,size.y-34),"R  哈气     按住左键写字     G  擦净     P  拍照     E  退开",17)
		"task_light":
			var stand=room.task_light
			draw_texture_rect(fade_top,Rect2(0,0,size.x,143),false)
			draw_texture_rect(fade_bottom,Rect2(0,size.y-120,size.x,120),false)
			line_text(Vector2(34,43),stand.readout(),20)
			line_text(Vector2(34,71),stand.meter.msg,16,PALE,mono)
			line_text(Vector2(size.x-478,43),stand.meter.assignment(),17,IVORY,sans,444,HORIZONTAL_ALIGNMENT_RIGHT)
			line_text(Vector2(34,size.y-57),"拖动灯臂　 Shift 横拖转向　 滚轮压低灯罩　 E 开关　 F 亮度　 R 色温",17)
			line_text(Vector2(34,size.y-28),"M 读灰卡　 C 设参照　 Z 查看指针　 Enter 记录练习　 T 离开",16,PALE)
		"clockwork":
			var clock=room.clockwork
			if not clock.quiet:
				draw_texture_rect(fade_bottom,Rect2(0,size.y-138,size.x,138),false)
				line_text(Vector2(35,size.y-84),"闹铃  "+clock.time_text(clock.alarm_at)+"     "+("已上弦" if clock.data.armed else "已停用"),23)
				line_text(Vector2(35,size.y-54),"拖动表盘拨闹针　 滚轮微调一分钟　 A 切换上下午　 R 闹铃开关",17)
				line_text(Vector2(35,size.y-26),"空格 睡到闹铃时间　 H 隐藏界面　 E 放回",16,PALE)
		"post_insert":
			draw_texture_rect(fade_bottom,Rect2(0,size.y-115,size.x,115),false)
			line_text(Vector2(36,size.y-52),"将回信送入信槽",24,IVORY,serif)
			line_text(Vector2(36,size.y-23),"按住 E 或按住左键向上推动    ·    Esc 收回",16)
		"play","photo":hud()
		"home_sofa":
			if not room.home.quiet:
				draw_texture_rect(fade_bottom,Rect2(0,size.y-95,size.x,95),false)
				line_text(Vector2(35,size.y-29),"鼠标 环顾     空格 提灯     R 吃早餐     H 隐藏界面     E 起身" if room.home.seat_kind=="patioseat" else ("鼠标 环顾     E / Esc 起身     起身后可冲水、洗手" if room.home.seat_kind=="toilet" else "鼠标 环顾     空格 电视开关     R 换台     L 观影灯光     H 隐藏界面     E 起身"),16,PALE)
		"bedrest":
			if not room.bed_rest.quiet:
				draw_texture_rect(fade_bottom,Rect2(0,size.y-100,size.x,100),false)
				line_text(Vector2(32,size.y-37),"G  拉被角　 R  入睡　 P  拍照　 Tab  隐藏界面　 E  起床",17)
		"seat":
			if not room.reading.quiet:
				draw_texture_rect(fade_bottom,Rect2(0,size.y-104,size.x,104),false)
				var keys:="鼠标  环顾     F  拍照     Tab  隐藏界面     E  起身"
				if room.tea.seated_cup:keys+="     R  啜饮"
				if room.s.recorder:keys+="     V  收带" if room.tape.is_recording else "     V  收音"
				line_text(Vector2(35,size.y-37),keys,17)
		"journal":journal()
		"settings":settings()
		"rest":rest_panel()
		"computer":
			draw_texture_rect(fade_bottom,Rect2(0,size.y-82,size.x,82),false)
			line_text(Vector2(35,size.y-28),"鼠标操作       Backspace  返回桌面",15)
			button("focus_pc",Rect2(size.x-340,size.y-64,169,40),"F2  回到显示器" if room.monitor_focus.focused else "F2  放大显示器")
			button("leave_pc",Rect2(size.x-157,size.y-64,123,40),"离开电脑")
	if room.mode=="mirror" or (room.mode=="play" and not room.quiet_walk):interaction_guide()
	if room.mode=="play" and not room.quiet_walk:ritual_hud()
	if room.budget.display:room.budget.draw(self)
	room.spotmeter.draw(self)
	if notice!="" and Time.get_ticks_msec()<notice_until:
		if room.mode in ["play","mirror"]:paper_sign("notice",notice,67.,17)
		else:
			var width:=sans.get_string_size(notice,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+48
			draw_rect(Rect2((size.x-width)/2,67,width,40),Color(.08,.12,.095,.94))
			line_text(Vector2((size.x-width)/2,94),notice,17,IVORY,sans,width,HORIZONTAL_ALIGNMENT_CENTER)
	if flash>0:
		draw_rect(Rect2(Vector2.ZERO,size),Color(1,.98,.91,flash))
	if transition_alpha>0:
		draw_rect(Rect2(Vector2.ZERO,size),Color(.035,.045,.04,transition_alpha))

