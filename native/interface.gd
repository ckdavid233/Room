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

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	sans.font_names=PackedStringArray(["Microsoft YaHei UI","Segoe UI","Arial"])
	serif.font_names=PackedStringArray(["Georgia","SimSun","Microsoft YaHei"])
	mono.font_names=PackedStringArray(["Consolas","Microsoft YaHei UI"])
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
	draw_texture_rect(fade_bottom,Rect2(0,size.y-118,size.x,118),false)
	draw_texture_rect(fade_top,Rect2(0,0,size.x,96),false)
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
			var txt:String=room.prompt
			var tw:=sans.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+36
			var r:=Rect2(c+Vector2(-tw/2,30),Vector2(tw,38))
			draw_rect(r,Color(.065,.086,.073,.86))
			line_text(r.position+Vector2(0,25),txt,17,IVORY,sans,tw,HORIZONTAL_ALIGNMENT_CENTER)
		room.guide.nav(self)
		var controls:="WASD  移动       E  互动       P  相机       J  手记       F1  手册"
		if room.s.recorder:controls+="       V  收音"
		line_text(Vector2(34,size.y-35),controls,16)
		line_text(Vector2(size.x-220,size.y-35),"Esc   暂停",15,PALE,sans,182,HORIZONTAL_ALIGNMENT_RIGHT)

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
	var p:=panel(692,494,"PREFERENCES","游戏设置")
	line_text(p+Vector2(35,156),"渲染方式",18)
	for i in 4:
		var q:int=[0,1,3,2][i]
		button("quality_%d"%q,Rect2(p+Vector2(33+i*157,174),Vector2(150,46)),["流畅光栅","均衡光追","完整路径追踪","精致实时光追"][q],q==room.s.quality)
	line_text(p+Vector2(35,258),"空间音效",17)
	button("sound",Rect2(p+Vector2(185,229),Vector2(110,41)),"开启" if room.s.sound else "静音")
	button("hand",Rect2(p+Vector2(330,229),Vector2(202,41)),"手部动作  ·  "+("开启" if room.s.hand else "关闭"))
	line_text(p+Vector2(35,314),"鼠标灵敏度",17)
	button("sensitivity",Rect2(p+Vector2(185,286),Vector2(110,41)),["舒缓","标准","灵敏"][room.s.sensitivity])
	button("fullscreen",Rect2(p+Vector2(330,286),Vector2(145,41)),"切换全屏")
	button("time_speed",Rect2(p+Vector2(482,286),Vector2(177,41)),"房间时钟  ·  "+room.clockwork.SPEED_LABELS[int(room.clockwork.data.speed)])
	line_text(p+Vector2(35,372),"Shift 快走    C 蹲下    R 床边休息    F 拍照",16,PALE)
	line_text(p+Vector2(35,402),"%s   ·   %d FPS" % [room.gpu_name,Engine.get_frames_per_second()],14,PALE,mono)
	button("quit",Rect2(p+Vector2(35,427),Vector2(160,42)),"保存并退出")
	button("upscaler",Rect2(p+Vector2(326,427),Vector2(323,42)),"重建方式   /   "+("FSR 2.2 时域" if room.s.temporal else "FSR 1.0 空域"))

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
		line_text(size*.5+Vector2(-120,0),"栖间   Afterlight",30,IVORY,serif)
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
				line_text(Vector2(35,size.y-29),"鼠标 环顾     空格 提灯     R 吃早餐     H 隐藏界面     E 起身" if room.home.seat_kind=="patioseat" else "鼠标 环顾     空格 电视开关     R 换台     L 观影灯光     H 隐藏界面     E 起身",16,PALE)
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
	if room.budget.display:room.budget.draw(self)
	room.spotmeter.draw(self)
	if notice!="" and Time.get_ticks_msec()<notice_until:
		var width:=sans.get_string_size(notice,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+48
		draw_rect(Rect2((size.x-width)/2,67,width,40),Color(.08,.12,.095,.94))
		line_text(Vector2((size.x-width)/2,94),notice,17,IVORY,sans,width,HORIZONTAL_ALIGNMENT_CENTER)
	if flash>0:
		draw_rect(Rect2(Vector2.ZERO,size),Color(1,.98,.91,flash))
	if transition_alpha>0:
		draw_rect(Rect2(Vector2.ZERO,size),Color(.035,.045,.04,transition_alpha))

