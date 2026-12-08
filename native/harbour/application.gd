extends RefCounted
const Nav=preload("res://harbour/navigation.gd")
const Scene=preload("res://harbour/diorama.gd")
const DARK:=Color("#162e33")
const INK:=Color("#263937")
const PALE:=Color("#eee8c9")
const FOAM:=Color("#b6d5c2")
const AMBER:=Color("#e4be72")
var terminal
var room
var nav=Nav.new()
var scene
var view:SubViewport
var motor:=AudioStreamPlayer3D.new()
var data:Dictionary
var selected:=0
var stage:="schedule"
var chart:=true
var help:=false
var frame:=0.
var sim_time:=0.
var touch_helm:=0.
var touch_left:=0.
var write_in:=0.
var sound_cool:=0.
var ticket
var active:=false

func setup(term,game) -> void:
	terminal=term
	room=game
	nav.setup()
	data={"best":[{},{},{}],"resume":{},"departures":0,"post":{}}
	var source:Dictionary=room.s.harbour
	if source.get("best") is Array and source.best.size()==3:
		for i in 3:
			if source.best[i] is Dictionary and source.best[i].has_all(["time","stars","bumps"]):data.best[i]=source.best[i].duplicate()
	if source.get("resume") is Dictionary:data.resume=source.resume.duplicate()
	if source.get("post") is Dictionary:data.post=source.post.duplicate()
	data.departures=maxi(0,int(source.get("departures",0)))
	data.bridge=bool(source.get("bridge",false))
	data.lamp=bool(source.get("lamp",true))
	room.s.harbour=data
	room.add_child(motor)
	motor.position=Vector3(1.80,1.14,-2.38)
	motor.bus="Room"
	motor.unit_size=1.65
	motor.volume_db=-24
	motor.stream=preload("res://audio/harbour_diesel.ogg")
	motor.stream.loop=true
	ticket=preload("res://harbour/ticket.gd").new()
	room.add_child(ticket)
	ticket.setup(room,data.post)

func ensure_scene() -> void:
	if view:return
	view=SubViewport.new()
	view.size=Vector2i(640,352)
	view.world_3d=World3D.new()
	view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	view.msaa_3d=Viewport.MSAA_2X
	terminal.add_child(view)
	scene=Scene.new()
	view.add_child(scene)
	nav.reset(selected)
	scene.aboard=data.bridge
	scene.lamp_on=data.lamp
	scene.setup(view,nav)
	if int(room.boatyard.state.fitted)==6:scene.fit_launch(room.boatyard.state.paint)

func open() -> void:
	ensure_scene()
	active=true
	stage="schedule"
	help=false
	selected=clampi(int(data.resume.get("route",selected)),0,2)
	nav.reset(selected)
	scene.update(0,true,true)
	view.render_target_update_mode=SubViewport.UPDATE_ONCE
	terminal._refresh()

func leave() -> void:
	if not active:return
	if stage in ["sailing","pause"]:save()
	active=false
	motor.stop()
	if view:view.render_target_update_mode=SubViewport.UPDATE_DISABLED

func save() -> void:
	if stage in ["sailing","pause"] and not nav.finish:data.resume=nav.snapshot()
	room.s.harbour=data
	room.save_game()

func depart(restart:=false) -> void:
	var resume:Dictionary=data.resume
	var restored:=false
	if not restart and resume.get("route",-1)==selected:restored=nav.restore(resume)
	if not restored:
		nav.reset(selected)
		data.departures+=1
	stage="sailing"
	chart=false
	help=false
	frame=0.
	sim_time=0.
	touch_left=0.
	write_in=0.
	scene.update(0.,false,true)
	motor.play()
	save()
	room.sfx("dial",motor.position,-10.)
	terminal._refresh()

func route_next(offset:int) -> void:
	selected=posmod(selected+offset,3)
	nav.reset(selected)
	scene.update(0,true,true)
	view.render_target_update_mode=SubViewport.UPDATE_ONCE
	terminal._refresh()

func key(code:int) -> void:
	if not active:return
	if stage=="schedule":
		match code:
			KEY_UP,KEY_LEFT,KEY_W,KEY_A:route_next(-1)
			KEY_DOWN,KEY_RIGHT,KEY_S,KEY_D:route_next(1)
			KEY_ENTER,KEY_KP_ENTER,KEY_SPACE:depart()
			KEY_R:depart(true)
	elif stage=="manifest":
		if code in [KEY_ENTER,KEY_SPACE,KEY_KP_ENTER]:
			stage="schedule"
			route_next(0)
	elif code==KEY_P:
		stage="pause" if stage=="sailing" else "sailing"
		if stage=="pause":
			motor.stop()
			save()
		else:motor.play()
	elif stage=="sailing":
		match code:
			KEY_C:
				scene.aboard=not scene.aboard
				data.bridge=scene.aboard
				chart=false
				scene.update(0.,false,true)
				save()
			KEY_UP,KEY_W:nav.adjust(1)
			KEY_DOWN,KEY_S:nav.adjust(-1)
			KEY_SPACE:nav.dock()
			KEY_M:chart=not chart
			KEY_L:
				if scene.aboard and not chart:
					scene.lamp_on=not scene.lamp_on
					data.lamp=scene.lamp_on
					scene.update(0.,false,true)
					view.render_target_update_mode=SubViewport.UPDATE_ONCE
					room.sfx("switch",motor.position,-18.)
					save()
			KEY_K:help=not help
			KEY_H:
				if sound_cool<=0.:
					room.sfx("harbour_horn",motor.position,-13.)
					sound_cool=1.8
	elif stage=="pause" and code==KEY_ENTER:key(KEY_P)
	terminal._refresh()

func event() -> void:
	var value:String=nav.last_event
	nav.last_event=""
	match value:
		"finish":
			stage="manifest"
			motor.stop()
			var report:={"route":nav.route,"time":nav.time,"stars":nav.grade(),"bumps":nav.bumps,"stops":nav.delivered,"serial":data.departures}
			var best:Dictionary=data.best[nav.route]
			if best.is_empty() or report.stars>best.stars or (report.stars==best.stars and report.time<best.time):data.best[nav.route]=report.duplicate()
			data.resume={}
			data.post=report
			ticket.issue(report)
			room.sfx("ferry",motor.position,-9.)
			save()
		"delivery":
			room.sfx("confirm",motor.position,-13.)
			save()
		"rope":room.sfx("peg",motor.position,-13.)
		"bump":room.sfx("wood",motor.position,-16.)
		"detent":room.sfx("dial",motor.position,-17.)

func process(dt:float) -> void:
	if not active:return
	sound_cool=maxf(0.,sound_cool-dt)
	if stage=="sailing":
		touch_left=maxf(0.,touch_left-dt)
		var wheel:=float(Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A))
		if touch_left>0. and wheel==0.:wheel=touch_helm
		sim_time+=minf(dt,.15)
		while sim_time>=1./60. and stage=="sailing":
			nav.step(1./60.,wheel,Input.is_physical_key_pressed(KEY_SPACE))
			sim_time-=1./60.
			if nav.last_event!="":event()
		motor.pitch_scale=.76+.16*absf(nav.throttle)+nav.velocity.length()*.10
		motor.volume_db=-28.+absf(nav.throttle)*2.2+nav.velocity.length()*1.2
		write_in+=dt
		if write_in>9.:
			write_in=0.
			save()
	frame+=dt
	var focus:bool=room.monitor_focus.focused
	var cadence:=1./42. if focus and scene.aboard and not chart else 1./28.
	if frame>=cadence and stage=="sailing":
		var required:=Vector2i(1104,608) if focus else Vector2i(640,352)
		if scene.aboard and not chart:required.y=464 if focus else 269
		if view.size!=required:view.size=required
		frame=0.
		scene.update(maxf(dt,cadence),chart)
		view.render_target_update_mode=SubViewport.UPDATE_ONCE
		terminal._refresh()

func click(p:Vector2) -> void:
	if stage=="schedule":
		for i in 3:
			if Rect2(51,222+i*66,363,54).has_point(p):
				route_next(i-selected)
				return
		if Rect2(54,452,253,55).has_point(p):depart()
	elif stage=="manifest":key(KEY_ENTER)
	elif stage=="pause":key(KEY_P)
	elif stage=="sailing":
		if Rect2(48,482,225,78).has_point(p):
			var idx:=clampi(floori((p.x-48.)/45),0,4)
			nav.adjust(idx-1-nav.throttle)
		elif Rect2(305,495,70,57).has_point(p):
			touch_helm=-1.
			touch_left=.85
		elif Rect2(378,495,70,57).has_point(p):
			touch_helm=1.
			touch_left=.85
		elif Rect2(719,493,115,57).has_point(p):key(KEY_SPACE)
		elif Rect2(844,493,126,57).has_point(p):key(KEY_M)
	terminal._refresh()

func label(text_:String,x:float,y:float,pixels:int,color:Color,font:Font=null,width:float=-1,align:=HORIZONTAL_ALIGNMENT_LEFT) -> void:
	terminal.draw_string(font if font else terminal.regular,Vector2(x,y),text_,align,width,pixels,color)

func rect(r:Rect2,c:Color) -> void:terminal.draw_rect(r,c)

func edge(r:Rect2,c:=Color("#8b9c88")) -> void:terminal.draw_rect(r,c,false,1.)

func abtn(r:Rect2,text_:String,focus:=false) -> void:
	rect(r,AMBER if focus else Color("#324846"))
	edge(r)
	label(text_,r.position.x,r.position.y+r.size.y*.65,17,INK if focus else PALE,null,r.size.x,HORIZONTAL_ALIGNMENT_CENTER)

func timer(seconds:float) -> String:return "%02d:%02d"%[floori(seconds/60.),floori(seconds)%60]

func draw() -> void:
	if not view:return
	rect(Rect2(0,41,1024,535),DARK)
	var on_bridge:bool=scene.aboard and not chart and stage=="sailing"
	terminal.draw_texture_rect(view.get_texture(),Rect2(0,41,1024,430 if on_bridge else 535),false)
	if stage=="schedule":
		rect(Rect2(27,61,422,478),Color("#182c2bf3"))
		rect(Rect2(27,61,5,478),AMBER)
		label("PIER SERVICE    /    DISPATCH",54,102,16,AMBER,terminal.mono)
		label("夜班渡口",51,170,56,PALE,terminal.serif)
		label("选择一张时刻表",55,206,18,FOAM)
		for i in 3:
			var y:=222.+i*66.
			var r:=Rect2(54,y,358,54)
			rect(r,Color("#d6cb9f") if i==selected else Color("#2e4540"))
			label("0%d"%(i+1),69,y+34,18,INK if i==selected else FOAM,terminal.mono)
			label(nav.NAMES[i],112,y+34,22,INK if i==selected else PALE,terminal.serif)
			var best:Dictionary=data.best[i]
			var score:String="%d / 3"%best.stars if not best.is_empty() else "%d 站"%nav.STOPS[i].size()
			label(score,305,y+34,17,INK if i==selected else FOAM,terminal.mono,88,HORIZONTAL_ALIGNMENT_RIGHT)
		abtn(Rect2(54,452,253,52),"接续航次    Enter" if data.resume.get("route",-1)==selected else "上船发航    Enter",true)
		label(nav.CONDITIONS[selected],52,525,15,FOAM)
		return
	if stage in ["pause","manifest"]:
		rect(Rect2(0,41,1024,535),Color("#0c2220a3"))
		var r:=Rect2(245,114,534,364)
		rect(r,Color("#e4dec4"))
		edge(r,DARK)
		label("PIER SERVICE   /   LOGBOOK",279,157,16,Color("#735d42"),terminal.mono)
		label("靠泊结单" if stage=="manifest" else "航次暂歇",275,223,49,INK,terminal.serif)
		if stage=="manifest":
			var rec:Dictionary=data.post
			label("%s     %d / 3 枚船印"%[nav.NAMES[nav.route],rec.stars],280,273,23,INK)
			label("%s      %d 站交接      护舷触碰 %d 次"%[timer(rec.time),rec.stops,rec.bumps],280,316,18,INK)
			label("这张船票已经从书桌的票夹里露出来了。",280,357,17,INK)
			abtn(Rect2(278,393,465,46),"返回时刻表    Enter",true)
		else:
			label("回到桌面后，船的位置和已经交接的邮袋都会保留。",278,287,16,INK)
			abtn(Rect2(279,381,461,49),"继续掌舵    P",true)
		return
	rect(Rect2(18,56,379,80),Color("#142d2be6"))
	label("%s     %02d / %02d"%[nav.NAMES[nav.route],nav.delivered+1,nav.STOPS[nav.route].size()],32,82,15,FOAM,terminal.mono)
	label("下一站   "+str(nav.berths[nav.destination()].name),32,119,28,PALE,terminal.serif)
	rect(Rect2(774,56,231,58),Color("#142d2be6"))
	label("%s    %4.1f kn"%[timer(nav.time),nav.velocity.length()*1.944],790,93,22,PALE,terminal.mono)
	if nav.time<nav.message_until:
		var note:=Rect2(405,60,361,43) if on_bridge else Rect2(268,423,490,38)
		rect(note,Color("#17332ee8"))
		label(nav.message,note.position.x+5,note.position.y+26,15 if on_bridge else 17,PALE,null,note.size.x-10,HORIZONTAL_ALIGNMENT_CENTER)
	rect(Rect2(0,471,1024,105),Color("#152d2cf5"))
	label("车钟     W / S",48,495,14,FOAM)
	for i in 5:
		var x:=49.+45*i
		rect(Rect2(x,505,40,38),AMBER if nav.throttle==i-1 else Color("#3a514a"))
		label(["R","N","1","2","3"][i],x,531,20,INK if nav.throttle==i-1 else PALE,terminal.mono,40,HORIZONTAL_ALIGNMENT_CENTER)
	abtn(Rect2(306,502,66,42),"左舵")
	abtn(Rect2(380,502,66,42),"右舵")
	label("A / D   操舵",309,564,13,FOAM)
	label("距泊位   %.1f m"%nav.closest,475,527,19,PALE)
	label(("L 仪表灯" + ("亮" if scene.lamp_on else "灭") + "　Q/E 瞭望　K 操作") if on_bridge else "C 驾驶台　H 鸣笛　K 操作",475,555,14,FOAM)
	abtn(Rect2(720,502,110,42),"系缆",nav.closest<2.08)
	abtn(Rect2(846,502,123,42),"海图  M",chart)
	if help:
		rect(Rect2(160,178,704,191),Color("#19302df5"))
		label("甲板手册",187,222,27,PALE,terminal.serif)
		label("W / S 增减车钟，A / D 掌舵。海图 M 可看全部泊位。",189,263,20,FOAM)
		label("靠近金色环时收油，船身沿码头摆正，再按空格系缆。",189,299,20,FOAM)
		label("C 登上驾驶台，Q / E 瞭望，L 开关仪表灯。双灯标出目标泊位。",189,335,17,FOAM)
