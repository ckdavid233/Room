extends Control

const Story=preload("res://archive/ferry_story.gd")
const PAPER_SHADER=preload("res://archive/paper.gdshader")
const BOARD:=Vector2(1120,684)
const PAPER:=Color("#eee6d4")
const MUTED:=Color("#c0b6a2")
const BRASS:=Color("#d1a875")
const PANEL:=Color("#252421")
const LINE:=Color("#716959")
const SUBJECTS:=[Vector2(.36,.54),Vector2(.49,.47),Vector2(.72,.61),Vector2(.5,.5)]
const EASEL:=Rect2(118,178,480,320)
var host
var film:TextureRect
var strip:TextureRect
var buttons:Array=[]
var slots:Array=[]
var d:Dictionary={}
var hover:=Vector2(-100,-100)
var loupe:=false
var masking:=false
var burn:=false
var brush:=.125
var agitating:=false
var saving:=false
var exposure_left:=0.0
var exposure_total:=0.0
var refresh_time:=0.0
var leave_after_save:=false
var write_due:=-1.0
var bath_saved:=0.0

func coated_paper(parent:Node) -> TextureRect:
	var rect:=TextureRect.new()
	rect.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode=TextureRect.STRETCH_SCALE
	rect.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var m:=ShaderMaterial.new()
	m.shader=PAPER_SHADER
	rect.material=m
	parent.add_child(rect)
	return rect

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	film=coated_paper(self)
	strip=coated_paper(self)
	resized.connect(layout_paper)
	hide()
	set_process(false)

func open() -> void:
	slots=host.available_slots()
	d=host.data.draft
	if d.is_empty() or not int(d.get("slot",-1)) in slots:
		d={} if slots.is_empty() else Story.new_draft(slots[0])
	restore_plate()
	loupe=false
	masking=false
	agitating=false
	exposure_left=0
	write_due=-1
	bath_saved=0
	show()
	set_process(true)
	refresh(true)

func restore_plate() -> void:
	var tex:Texture2D=host.photo_for(d.slot) if not d.is_empty() else null
	film.texture=tex
	strip.texture=tex
	for rect in [film,strip]:rect.material.set_shader_parameter("negative_image",tex)

func persist() -> void:
	host.data.draft=d.duplicate(true)
	host.store()
	write_due=-1

func remember() -> void:
	host.data.draft=d.duplicate(true)
	write_due=.55

func close() -> void:
	if saving:
		leave_after_save=true
		return
	agitating=false
	exposure_left=0
	persist()
	hide()
	set_process(false)
	host.leave_station()

func refresh(parameters:bool) -> void:
	if parameters and not d.is_empty():
		var main_mode:int=(3 if masking else 1) if d.stage==0 else 0
		apply_material(film,main_mode,d.bath if d.stage>0 else 1.0)
		apply_material(strip,2,1.0)
	layout_paper()
	queue_redraw()

func layout_paper() -> void:
	if not film:return
	var scale_px:=screen_scale()
	film.position=origin()+EASEL.position*scale_px
	film.size=EASEL.size*scale_px
	strip.position=origin()+Vector2(36,559)*scale_px
	strip.size=Vector2(645,50)*scale_px
	film.visible=not d.is_empty() and exposure_left<=0
	strip.visible=not d.is_empty() and d.stage==0 and d.tested

func apply_material(rect:TextureRect,mode:int,bath:float) -> void:
	var m:ShaderMaterial=rect.material
	m.set_shader_parameter("reference_values",Story.reference_settings(d.slot))
	m.set_shader_parameter("seconds",d.seconds)
	m.set_shader_parameter("grade",d.grade)
	m.set_shader_parameter("focus",d.focus)
	m.set_shader_parameter("bath",bath)
	m.set_shader_parameter("display_mode",mode)
	m.set_shader_parameter("loupe",loupe and mode==1)
	m.set_shader_parameter("subject",SUBJECTS[d.slot])
	m.set_shader_parameter("source_aspect",float(film.texture.get_width())/film.texture.get_height() if film.texture else 1.5)
	var marks:=PackedVector4Array(d.get("strokes",[]))
	m.set_shader_parameter("stroke_count",marks.size())
	marks.resize(12)
	m.set_shader_parameter("strokes",marks)
	m.set_shader_parameter("brush_center",(hover-EASEL.position)/EASEL.size)
	m.set_shader_parameter("brush_radius",brush)

func _process(delta:float) -> void:
	if not visible or saving or d.is_empty():return
	if write_due>=0:
		write_due-=delta
		if write_due<0:persist()
	if exposure_left>0:
		exposure_left=maxf(0.,exposure_left-delta)
		if exposure_left==0:
			d.stage=1
			d.bath=0.0
			host.effect("water")
			persist()
			refresh(true)
		else:queue_redraw()
	elif d.stage==1:
		d.bath=minf(1.5,d.bath+minf(delta,.12)*(.23 if agitating else .066))
		if absf(d.bath-bath_saved)>.19:
			bath_saved=d.bath
			remember()
		refresh_time+=delta
		if refresh_time>.065:
			refresh_time=0
			refresh(true)

func act(id:String) -> void:
	if not visible:return
	if id=="exit":
		close()
		return
	if saving or exposure_left>0 or d.is_empty():return
	if id.begins_with("slot:"):
		var next:=int(id.get_slice(":",1))
		if next in slots and next!=d.slot:
			select_negative(next)
		return
	if id.begins_with("test:") and d.stage==0:
		d.seconds=clampf(roundf(d.seconds*pow(2,(int(id.get_slice(":",1))-2)*.5)),3,28)
		host.effect("dial")
		remember()
		refresh(true)
		return
	if d.stage==0:
		match id:
			"mask":
				masking=not masking
				loupe=false
			"dodge","burn":
				masking=true
				burn=id=="burn"
			"smaller","larger":brush=clampf(brush+(.025 if id=="larger" else -.025),.035,.28)
			"undo":
				if not d.strokes.is_empty():d.strokes.pop_back()
			"focus-","focus+":d.focus=clampf(d.focus+(-2 if id=="focus-" else 2),0,100)
			"time-","time+":d.seconds=clampf(d.seconds+(-1 if id=="time-" else 1),3,28)
			"grade-","grade+":d.grade=clampf(d.grade+(-.5 if id=="grade-" else .5),1,5)
			"loupe":
				loupe=not loupe
				masking=false
			"test":d.tested=true
			"advance":
				loupe=false
				masking=false
				exposure_total=.6+d.seconds*.065
				exposure_left=exposure_total
				host.effect("clock")
			_:return
		if id not in ["loupe","advance"]:host.effect("dial")
	elif d.stage==1:
		if id=="advance" and d.bath>=.52:
			d.stage=2
			agitating=false
			host.effect("tongs")
		else:return
	elif d.stage==2:
		if id=="retry":select_negative(d.slot);return
		if id=="advance":commit_print();return
	remember()
	refresh(true)

func select_negative(id:int) -> void:
	d=Story.new_draft(id)
	masking=false
	loupe=false
	agitating=false
	host.effect("paper")
	restore_plate()
	persist()
	refresh(true)

func commit_print() -> void:
	if saving:return
	saving=true
	var gate:=SubViewport.new()
	gate.disable_3d=true
	gate.size=Vector2i(1056,704)
	add_child(gate)
	var sheet:=coated_paper(gate)
	sheet.size=Vector2(gate.size)
	sheet.texture=film.texture
	sheet.material=film.material.duplicate()
	apply_material(sheet,0,d.bath)
	gate.render_target_update_mode=SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var image:=gate.get_texture().get_image()
	gate.queue_free()
	var ok:bool=host.accept_print(d,image)
	saving=false
	if ok:
		host.data.draft={}
		d={}
		hide()
		set_process(false)
		host.leave_station()
	elif leave_after_save:close()
	leave_after_save=false
	queue_redraw()

func screen_scale() -> float:
	return minf(1.12,minf((size.x-32.)/BOARD.x,(size.y-26.)/BOARD.y))

func origin() -> Vector2:
	return (size-BOARD*screen_scale())*.5

func local_point(p:Vector2) -> Vector2:
	return (p-origin())/screen_scale()

func stamp(p:Vector2) -> bool:
	if not masking or not EASEL.has_point(p) or d.stage!=0:return false
	if d.strokes.size()>=12:
		host.room.hud.tell("这张遮片已有 12 笔，可以撤销最近一笔再调整。")
		return false
	var uv:Vector2=(p-EASEL.position)/EASEL.size
	d.strokes.append(Vector4(uv.x,uv.y,brush,.72 if burn else -.72))
	remember()
	refresh(true)
	return true

func _input(e:InputEvent) -> void:
	if not visible:return
	if e is InputEventMouseMotion:
		hover=local_point(get_local_mouse_position())
		if masking:film.material.set_shader_parameter("brush_center",(hover-EASEL.position)/EASEL.size)
		queue_redraw()
	if e is InputEventMouseButton and e.pressed and masking and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		act("larger" if e.button_index==MOUSE_BUTTON_WHEEL_UP else "smaller")
		get_viewport().set_input_as_handled()
		return
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
		var p:=local_point(get_local_mouse_position())
		if not e.pressed:agitating=false
		else:
			if stamp(p):
				get_viewport().set_input_as_handled()
				return
			for pair in buttons:
				if pair[1].has_point(p):
					if pair[0]=="agitate":agitating=true
					else:act(pair[0])
					break
		get_viewport().set_input_as_handled()
	if e is InputEventKey:
		var key:int=e.physical_keycode if e.physical_keycode!=0 else e.keycode
		if key==KEY_SPACE and not d.is_empty() and d.stage==1:
			agitating=e.pressed
		elif e.pressed and (not e.echo or key in [KEY_A,KEY_D,KEY_Q,KEY_E]):
			var action:String={KEY_ESCAPE:"exit",KEY_A:"focus-",KEY_D:"focus+",KEY_Q:"time-",KEY_E:"time+",KEY_Z:"grade-",KEY_X:"grade+",KEY_L:"loupe",KEY_T:"test",KEY_ENTER:"advance",KEY_KP_ENTER:"advance",KEY_R:"retry"}.get(key,"")
			if key in [KEY_1,KEY_2,KEY_3,KEY_4] and key-KEY_1<slots.size():
				action="slot:"+str(slots[key-KEY_1])
			if key==KEY_B:action="mask"
			if key==KEY_BACKSPACE and masking:action="undo"
			if action!="":act(action)
		get_viewport().set_input_as_handled()

func txt(p:Vector2,s:String,px:int=18,color:=PAPER,font:Font=null,width:float=-1,align:=HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(font if font else host.room.hud.sans,p,s,align,width,px,color)

func btn(id:String,r:Rect2,text_:String,lit:=false,enabled:=true) -> void:
	var hot:=enabled and r.has_point(hover)
	var col:=Color("#363530") if enabled else Color("#2b2b27")
	if lit and enabled:col=Color("#ceae84")
	if hot:col=col.lightened(.12)
	draw_rect(r,col)
	draw_rect(r,BRASS if lit or hot else LINE,false,1)
	txt(r.position+Vector2(0,r.size.y*.5+5),text_,16,Color("#211f1c") if lit and enabled else (PAPER if enabled else LINE),null,r.size.x,HORIZONTAL_ALIGNMENT_CENTER)
	if enabled:buttons.append([id,r])

func adjust(y:float,title:String,val:String,fraction:float,id:String) -> void:
	txt(Vector2(728,y),title,17,MUTED)
	txt(Vector2(889,y),val,20,PAPER,host.room.hud.mono,155,HORIZONTAL_ALIGNMENT_RIGHT)
	draw_rect(Rect2(735,y+24,241,3),LINE)
	draw_rect(Rect2(735,y+24,241*clampf(fraction,0,1),3),BRASS)
	draw_circle(Vector2(735+241*clampf(fraction,0,1),y+25),5,PAPER,true,-1,true)
	btn(id+"-",Rect2(991,y+8,37,32),"−")
	btn(id+"+",Rect2(1034,y+8,37,32),"+")

func _draw() -> void:
	buttons.clear()
	if not visible or not host:return
	draw_rect(Rect2(Vector2.ZERO,size),Color(.032,.018,.014,.65))
	draw_set_transform(origin(),0,Vector2.ONE*screen_scale())
	draw_rect(Rect2(Vector2.ZERO,BOARD),PANEL)
	draw_rect(Rect2(0,0,BOARD.x,5),BRASS)
	txt(Vector2(35,38),"AFTERLIGHT OPTICAL WORKS     /     FIELD 35",14,BRASS,host.room.hud.mono)
	txt(Vector2(32,84),"放大与印相",37,PAPER,host.room.hud.serif)
	btn("exit",Rect2(995,36,88,39),"离开  Esc")
	draw_line(Vector2(34,105),Vector2(1084,105),LINE)
	if d.is_empty():
		txt(Vector2(57,237),"底片夹还是空的。",31,PAPER,host.room.hud.serif)
		txt(Vector2(58,290),Story.SOURCES[0],20)
		txt(Vector2(58,338),"也可以用相机拍一张自己的房间，再回来把它印在纸上。",18,MUTED)
		return
	var title:String=Story.TITLES[d.slot] if d.slot<3 else "我拍的房间"
	txt(Vector2(37,139),"底片    /    "+title,19)
	txt(Vector2(722,139),["01    放大机","02    显影盘","03    干燥架"][d.stage],22,BRASS,host.room.hud.serif)
	var mat:=Rect2(35,157,646,363)
	draw_rect(mat,Color("#171917"))
	var frame:=Rect2(96,171,525,334)
	draw_rect(frame,PAPER if d.stage>0 else Color("#7e7664"))
	if loupe and d.stage==0:
		draw_line(Vector2(113,338),Vector2(604,338),Color(1,1,1,.18))
	if exposure_left>0:
		draw_rect(frame,Color(.05,.036,.025,.78))
		txt(Vector2(frame.position.x,341),"曝光中   %02d 秒"%ceili(d.seconds*exposure_left/exposure_total),24,PAPER,null,frame.size.x,HORIZONTAL_ALIGNMENT_CENTER)
		draw_rect(Rect2(183,369,348*(1-exposure_left/exposure_total),3),BRASS)
	if d.stage==0:
		if masking:
			txt(Vector2(728,190),"局部遮光与加光",24,PAPER,host.room.hud.serif)
			txt(Vector2(728,224),"在校样上点击，羽化边缘会融入纸面。",17,MUTED)
			btn("dodge",Rect2(728,248,161,40),"遮光  ·  提亮",not burn)
			btn("burn",Rect2(899,248,170,40),"加光  ·  压暗",burn)
			txt(Vector2(729,327),"半径   %02d %%  ·  滚轮调整"%roundi(brush*100),17,MUTED)
			btn("smaller",Rect2(991,300,37,32),"−")
			btn("larger",Rect2(1034,300,37,32),"+")
			btn("undo",Rect2(728,351,341,37),"撤销最后一笔    %02d / 12"%d.strokes.size(),false,not d.strokes.is_empty())
			btn("mask",Rect2(728,399,341,42),"收起局部校样   B")
		else:
			adjust(191,"对焦轮","%03d"%int(d.focus),d.focus/100.,"focus")
			adjust(251,"曝光时间","%02d s"%int(d.seconds),(d.seconds-3)/25.,"time")
			adjust(311,"反差滤片","%.1f"%d.grade,(d.grade-1)/4.,"grade")
			btn("mask",Rect2(728,360,341,31),"局部遮光 / 加光   B"+("   ·   %d 笔"%d.strokes.size() if d.strokes.size()>0 else ""))
			btn("loupe",Rect2(728,399,166,42),"收起放大镜" if loupe else "裂像放大镜  L",loupe)
			btn("test",Rect2(904,399,165,42),"制作试条  T")
		btn("advance",Rect2(728,459,341,48),"开始曝光    Enter",true)
		txt(Vector2(36,550),"试条     /     半档递增",16,MUTED)
		if d.tested:
			for i in 5:
				var x:=36.+i*129
				draw_line(Vector2(x,559),Vector2(x,609),PAPER,1)
				txt(Vector2(x,628),"%d s"%roundi(clampf(d.seconds*pow(2,(i-2)*.5),3,28)),14,MUTED,host.room.hud.mono,129,HORIZONTAL_ALIGNMENT_CENTER)
				buttons.append(["test:"+str(i),Rect2(x,558,129,72)])
		else:txt(Vector2(36,596),"先用放大镜对齐上下两半，再用试条比较纸面黑度。",18)
	elif d.stage==1:
		txt(Vector2(728,204),"相纸已经入盘。",24)
		txt(Vector2(728,247),"按住空格，轻摇盘子。",18,MUTED)
		txt(Vector2(728,277),"暗部会先浮起，留意纸上细节。",17,MUTED)
		var bar:=Rect2(729,321,341,5)
		draw_rect(bar,LINE)
		draw_rect(Rect2(bar.position,Vector2(341*minf(1,d.bath/1.5),5)),BRASS)
		txt(Vector2(728,359),["尚在起影","可以停显","暗部渐深"][0 if d.bath<.52 else (1 if d.bath<1.17 else 2)],17,BRASS)
		btn("agitate",Rect2(728,399,341,42),"正在轻摇" if agitating else "按住轻摇    Space",agitating)
		btn("advance",Rect2(728,459,341,48),"停显并定影    Enter",true,d.bath>=.52)
		txt(Vector2(36,573),"眼睛适应红灯以后，试着分别看亮部和暗部。",18,MUTED)
	else:
		txt(Vector2(728,207),"印样已定影。",26)
		txt(Vector2(728,258),Story.wording(d),16,BRASS)
		txt(Vector2(728,302),"%.0f 秒     /     %.1f 号滤片"%[d.seconds,d.grade],18)
		btn("retry",Rect2(728,399,341,42),"重新印这张    R")
		btn("advance",Rect2(728,459,341,48),"夹上晾线    Enter" if d.slot<3 else "收藏这张印相    Enter",true)
		txt(Vector2(36,573),"银盐纸会保留这一次的反差、焦点和显影程度。",19,MUTED)
	if d.stage==0:
		var x:=728.
		for i in slots:
			btn("slot:"+str(i),Rect2(x,559,76,35),Story.TITLES[i] if i<3 else "自选",i==d.slot)
			x+=86
	txt(Vector2(37,658),"A / D  对焦      Q / E  秒数      Z / X  滤片" if d.stage==0 else "Esc   暂离暗房，保留当前印相进度",14,MUTED,host.room.hud.mono)
