extends Control
## The plan and optional navigation pin share the room's world coordinates.
const PAGE:=Vector2(1070,660)
const MAP:=Rect2(55,155,465,407)
const PAPER:=Color("#e2bd83")
const PAPER_TINT:=Color("#f0c79a")
const PLAN_PAPER:=Color("#ead2a9")
const COFFEE_PAGE:=16
const BEDROOM_DOOR_PAGE:=20
const COURTYARD_PAGE:=21
const TOUR:=[
	{"page":BEDROOM_DOOR_PAGE,"tab":"木移门","title":"推开卧室木门","summary":"从卧室走到客厅。这扇木移门通向屋里的其他房间，不是出户门。","steps":["WASD 走到标记附近。门合着时，对准把手按 E 拉开。","门已经开着？径直穿过去，别再按 E 把门关上。"],"arrival":"就在木移门旁。没开就对准把手按 E；开着就直接穿过。"},
	{"page":14,"tab":"客厅","title":"先认识客厅","summary":"厨房在客厅另一头；靠玻璃的一侧通往阳台。客厅也可以坐一会儿，不用急着做任务。","steps":["对准沙发按 E 坐下，再按 E 起身。","茶几上按 E 拿调频旋钮；到窗边收音机前按 F 装回，E 开机，R 调频。"],"arrival":"到了客厅。茶几上有旋钮，收音机在电视柜旁靠窗。"},
	{"page":13,"tab":"厨房","title":"在厨房做点事","summary":"开放式厨房里有冰箱、岛台、平底锅和水槽。初次做早餐不用背步骤。","steps":["对准冰箱按 E 打开，再对准中层的鸡蛋按 E。","右上角的 F6 操作指南会提示打蛋、煎蛋、盛盘和洗盘。浇花用的水也在这里接。"],"arrival":"到了厨房。想做早餐，先回头找冰箱，对准门按 E。"},
	{"page":18,"tab":"阳台","title":"去阳台照料香草","summary":"玻璃移门后是阳台。浇水壶在卧室出门右手的小木架上。","steps":["对准壶按 E 拿起。持壶走到厨房水槽前，按 F 接水。","持壶对准玻璃门按 E 开门；走到阳台左边香草盆，按 F 浇水。回木架按 F 归位。"],"arrival":"就是这扇阳台玻璃门。拿好水壶时，对准门按 E 开门。"}
]
const GRINDER:=preload("res://home/hand_grinder.gd")
# Deliberately uneven pulp edge, kept clear of the controls and map hit areas.
const CUT:=[Vector2(.001,.022),Vector2(.042,.008),Vector2(.18,.012),Vector2(.302,.004),Vector2(.433,.011),Vector2(.573,.005),Vector2(.746,.012),Vector2(.878,.006),Vector2(.982,.016),Vector2(.994,.045),Vector2(.992,.257),Vector2(.997,.429),Vector2(.991,.689),Vector2(.996,.947),Vector2(.981,.984),Vector2(.86,.991),Vector2(.699,.984),Vector2(.556,.995),Vector2(.438,.988),Vector2(.274,.995),Vector2(.133,.987),Vector2(.014,.991),Vector2(.004,.936),Vector2(.009,.769),Vector2(.002,.574),Vector2(.007,.306)]
const INK:=Color("#2b2118")
const LIGHT:=Color("#684e36")
const RED:=Color("#953f2b")
const TEAL:=Color("#695337")
const LINES:=Color("#916c495e")
const BOOK:=[
	["门口的来信","CORRESPONDENCE","闻岚搬去了远灯岛。门上有一道信槽，里面留着写给下一位住客的信。",Vector3(-1.72,.96,2.60),["E  取信，挑选你在房内留下的作品","写好回信，按住 E 把信推进槽里","睡一觉，回来听信篮里的动静"]],
	["床与晨光","BEDSIDE","窗前的床可以睡。被角能握在手里，枕头会随躺下的重量下陷。",Vector3(-1.07,.78,-1.39),["E  铺被或掀被，按住左键拖动布料","R  休息，选择时刻和醒来时的天气","躺下后 G 拉被，P 拍照，E 起身"]],
	["窗与院子","THE COURTYARD","两幅帘子各有自己的滑轨。把窗开一条缝，听听房外的雨。",Vector3(-2.94,1.57,.08),["E  升降百叶，R 开合上悬窗","对准窗帘拉环，按住左键拖动","取景时让窗框入镜，可作为第一封信的附件"]],
	["茶台与皮椅","TEA BY THE WINDOW","煮水、投茶、出汤。水会冷，茶会继续浸出，杯子也可以端走。",Vector3(-2.61,.87,2.29),["E  走近茶台，选择茶叶并打开炉火","对准滤壶倾注，再滤出茶汤、斟杯","端起茶后 R 啜饮，走到皮椅旁按 T"]],
	["黑胶与声音","RECORD LIBRARY","老唱片有两个面。抽一段喜欢的音槽，录一段属于这个房间的声音。",Vector3(2.76,.90,.45),["E  播放，T 走近唱机，R 翻面","点选音槽、空格落针，Q 切换转速","拿起随身录音机后 V 收音；电脑 V 剪辑"]],
	["房内电脑","THE WORKSTATION","屏幕上有三条渡口航线、一套光学工坊，以及你收集的房间档案。",Vector3(1.76,1.19,-2.47),["E  坐到电脑前，F2 放大屏幕","N  驾驶邮船；O 用实物模型比较渲染","F  编排展册，Backspace 回桌面，Esc 离座"]],
	["灰卡与折臂灯","EXPOSURE STUDIES","移动光源，亲手看一道阴影变软。桌角的灰卡可以当作稳定的测量对象。",Vector3(2.55,1.19,-2.48),["T  走近灯，拖动灯臂，滚轮调整灯罩","E  灯开关，F 亮度，R 色温","M  测灰卡，C 设参照，Z 近看指针"]],
	["暗房与影展","THE PRINT ROOM","上一位住客留下三张失散的底片。第一张就在书桌抽屉的纸袋里。",Vector3(1.27,1.04,2.37),["E  检查抽屉、唱片套和蓝色的速写本","在放大机上调焦、打试条、局部加减光","显影后定影，晾好的照片可以到电脑编排"]],
	["机械闹钟","ROOM TIME","床头钟与电脑走的是同一时间。闹铃指向的那一分钟，也可以是起床时间。",Vector3(-2.43,.62,-2.30),["E  看表，拖动闹针，滚轮逐分钟微调","R  闹铃开关，A 切换上下午","空格睡到闹铃响；设置可调整时间流速"]],
	["穿衣镜","SILVERED GLASS","墙上的拱镜照见屋里的另一个角度。哈一口气，留一句只有你看见的话。",Vector3(3.12,1.40,1.70),["E  走近，R 向镜面哈气","按住左键写字，G 擦干净","P  拍下倒影，E 退开"]]
	,["书架上的模型","AOI MODEL WORKS","六件独立的零件，三种船厂涂装。在书桌滑台上完成装配，就能到电脑里驾驶自己造的青鳞号。",Vector3(1.84,2.07,-2.62),["E  取下模型，拖动夹具，Tab 俯视定位销","Q / E 旋转，滚轮升降，方向键微调","对齐后按住空格压合，1～3 选择涂装"]]
	,["冲洗一卷胶片","ESTUARY FILM LAB","放大机旁有只密封冲洗罐。给相机装一卷黑白胶片，亲手显影，再选一张放大。",Vector3(.655,.91,2.475),["E  接近胶罐，1～3 选感光度，E 装卷","P  取景，F 曝光，X 过片，Y 重曝，U 回卷","回罐旁 E 显影，G 翻转，E 定影；J 看印样"]]
	,["树上的访客","COURTYARD FIELD NOTES","高窗边的黄铜漏斗通往窗外的小碟。院里的树麻雀会过来觅食，傍晚飞回树上。",Vector3(-3.07,2.21,.54),["E  在漏斗里添粟，留意窗外的青瓷碟","P  用长焦记录停栖、啄食、飞行","录下鸟鸣后，对准漏斗按 T 翻看观察簿"]]
	,["开放厨房","THE BREAKFAST COUNTER","从冷藏架取两枚鸡蛋，在岛台磕开。煎多久、用多大的火，会改变最后一口的口感。",Vector3(7.42,1.,-5.08),["E 开冰箱，再对准中层鸡蛋按 E","砧板备料，灶前 E 下锅和翻面，R 调火","R 端盘；吃完带到水槽，F 放稳，E 冲洗"]]
	,["客厅与灯光","THE SITTING ROOM","院窗旁是一盏向上和向下发光的落地灯。坐进沙发，从茶几一路看向窗外。",Vector3(4.84,.68,1.23),["E 坐下，鼠标环顾，E 起身","空格开关电视，R 换台，L 调观影灯光","门旁墙面开关 E 通断，R 切换三级亮度"]]
	,["洗漱间","THE WASHROOM","厨房西侧的移门后是淋浴房。打开花洒，水会打湿地砖，镜面也会逐渐起雾。",Vector3(.56,1.05,-5.11),["E 开合浴室移门，门会给住户让位","对准混水阀按 E 开关花洒","镜前灯有独立开关，R 调整亮度"]]
	,["磨豆与手冲","GRINDER / POUR OVER","磨豆器在厨房水壶右边。手摇两圈磨好一份粉，收进抽屉，再用它冲一杯咖啡。",GRINDER.AT+Vector3(0,.14,0),["对准磨豆器按 E 倒豆；按住左键向右拖，松手可暂停","磨完按 E 拉出粉屉，等抽屉打开后再按 E 取粉","E 烧水，再对滤杯 E 加粉。按住左键分段续水，E 收杯，再按 E 品尝"]]
	,["烤一枚秋梨","THE ENAMEL OVEN","将岛台木碗里的梨带到烤箱前。炉门打开时会散热，定时器响后仍有余温。",Vector3(7.44,.64,-4.88),["E 先拉开炉门，再去碗里 E 拿梨","对准烤盘 F 放下，关门，E 温控，R 定时","拉开门，蹲下 E 取梨，R 品尝"]]
	,["雨中的阳台","THE LOGGIA","推开客厅的玻璃门，可以走到木格栅下。雨天滑动玻璃上会留下水珠。",Vector3(6.31,1.14,3.16),["E 开关阳台门，WASD 自由出入","下雨时木地板变湿，开门能听清雨声","端着早餐盘到小桌旁按 T 坐下，R 享用"]]
	,["住户簿","CIRCUIT MEMORIES","书桌电脑可保存两种布光。记录早餐、咖啡和烤梨的时间与口味。",Vector3(1.77,1.15,-2.47),["电脑桌面按 H，1～5 开关，R 调亮度","A / B 分别记下本刻灯光，Q / W 调出","离座后 F4 点测光，Shift+F4 定参照，1/2 对照"]]
	,["卧室木移门","THE SLIDING DOOR","卧室右侧的木门通向客厅，不是出户门。穿过它就能去厨房、浴室和阳台。",Vector3(3.25,1.03,-1.145),["门合着时，对准把手按 E 拉开","已经打开就直接穿过门洞，进入客厅","去厨房或浴室可再用全屋图标记地点"]]
	,["出门去院子","THE EAST COURTYARD","客厅靠厨房的东墙上有一扇通到院子的门。和阳台不同，这次能走到户外。",Vector3(9.13,1.04,-1.42),["走到东墙，对准门把手按 E","沿铺石的小径走到信箱，对准信箱按 E","原路走回同一扇门，不用切换场景"]]
]
var room
var whole:=true
var selected:=BEDROOM_DOOR_PAGE
var marked:=-1
var tour_open:=false
var tour_stage:=0
var tour_pin:=-1
var tour_seen:Dictionary={}
var guide_before_tour:=BEDROOM_DOOR_PAGE
var map_before_tour:=true
var from_mode:="play"
var regions:Array=[]
var sheet:=preload("res://post/writing-paper.jpg")

func setup(game) -> void:
	room=game
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	hide()

func open() -> void:
	if room.mode not in ["menu","play","journal"]:return
	from_mode=room.mode
	# Preserve the reader's last map choice; first open starts at the shared doorway.
	room.set_mode("guide")
	show()
	queue_redraw()

func close() -> void:
	hide()
	room.set_mode(from_mode)
	if room.props.held:room.props.held.sleeping=false

func select(i:int) -> void:
	selected=posmod(i,BOOK.size())
	if tour_open:
		for stage in TOUR.size():
			if int(TOUR[stage].page)==selected:
				select_tour(stage)
				return
		tour_open=false
	whole=selected>=13
	queue_redraw()

func toggle_tour() -> void:
	if tour_open:
		tour_open=false
		if tour_pin>=0:
			marked=-1
			tour_pin=-1
		selected=guide_before_tour
		whole=map_before_tour
		queue_redraw()
		return
	guide_before_tour=selected
	map_before_tour=whole
	tour_open=true
	select_tour(tour_stage)

func select_tour(index:int) -> void:
	tour_stage=clampi(index,0,TOUR.size()-1)
	selected=int(TOUR[tour_stage].page)
	whole=true
	queue_redraw()

func turn_page(delta:int) -> void:
	if tour_open:select_tour(tour_stage+delta)
	else:select(selected+delta)

func reach_pin() -> void:
	var reached:=tour_pin
	var guided:=reached>=0 and marked==int(TOUR[reached].page)
	marked=-1
	tour_pin=-1
	if not guided:return
	tour_seen[reached]=true
	if tour_open and reached==tour_stage and reached<TOUR.size()-1:
		select_tour(reached+1)
	var hint:String=TOUR[reached].arrival
	if reached<TOUR.size()-1:hint+=" 按 F1 看下一站。"
	room.hud.tell.call_deferred(hint)

func pin() -> void:
	marked=-1 if marked==selected and (not tour_open or tour_pin==tour_stage) else selected
	tour_pin=tour_stage if marked>=0 and tour_open else -1
	close()
	if marked>=0:
		if room.mode!="play":room.start_play()
		room.hud.tell("已在房间内标记「"+location_name(marked)+"」")

func location_name(i:int) -> String:
	return "磨豆器" if i==COFFEE_PAGE else str(BOOK[i][0])

func draw_paper(surface:CanvasItem,rect:Rect2,tag:=false) -> void:
	var cut:=PackedVector2Array()
	var cast:=PackedVector2Array()
	var uv:=PackedVector2Array()
	for p:Vector2 in CUT:
		var at:=rect.position+p*rect.size
		cut.append(at)
		cast.append(at+(Vector2(1,2) if tag else Vector2(5,8)))
		uv.append(Vector2(.09,.19)+p*Vector2(.64,.18) if tag else p)
	surface.draw_colored_polygon(cast,Color("#180d08a0"))
	surface.draw_colored_polygon(cut,PAPER)
	var tint:=PAPER_TINT
	tint.a=.86 if tag else .78
	surface.draw_polygon(cut,PackedColorArray([tint]),uv,sheet)
	cut.append(cut[0])
	surface.draw_polyline(cut,Color("#67452177"),1.,true)

func nav(hud) -> void:
	if marked<0:return
	var where_:Vector3=BOOK[marked][3]
	var distance:float=room.player.global_position.distance_to(Vector3(where_.x,room.player.position.y,where_.z))
	if distance<1.15:
		reach_pin()
		return
	var v:Vector2=hud.size
	var local:Vector3=room.camera.to_local(where_)
	var dir:=Vector2(local.x,-local.y)
	if local.z>.0:dir.y=maxf(dir.y,.12)
	var at:Vector2
	if local.z<-.01:at=room.camera.unproject_position(where_)
	else:at=v*.5+dir.normalized()*v.length()
	at=at.clamp(Vector2(110,110),v-Vector2(110,110))
	hud.draw_arc(at,8,0,TAU,22,Color("#20180ee6"),3.1,true)
	hud.draw_arc(at,8,0,TAU,22,Color("#f3d9a8"),1.35,true)
	hud.draw_circle(at,2,Color("#f3d9a8"))
	var label: String="%s  ·  %.1f m"%[location_name(marked),distance]
	var w:float=hud.paper_body.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+30
	var badge:=Rect2(at+Vector2(-w*.5,15),Vector2(w,29))
	draw_paper(hud,badge,true)
	hud.line_text(badge.position+Vector2(0,20),label,15,INK,hud.paper_body,w,HORIZONTAL_ALIGNMENT_CENTER)

func factor() -> float:return minf(1.2,minf((size.x-32.)/PAGE.x,(size.y-28.)/PAGE.y))
func origin() -> Vector2:return (size-PAGE*factor())*.5
func geo(x:float,z:float) -> Vector2:return MAP.position+Vector2((x+3.2)/6.4*MAP.size.x,(z+2.8)/5.6*MAP.size.y)
func plan_rect(x:float,z:float,w:float,d:float,color:Color) -> void:
	var r:=Rect2(geo(x,z),geo(x+w,z+d)-geo(x,z))
	draw_rect(r,color)
	draw_rect(r,INK,false,1.15,true)
func label(at:Vector2,s:String,fs:int=16,c:Color=INK,face:Font=null) -> void:
	if face:
		draw_string(face,at,s,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,c)
		return
	paragraph(at,s,fs,-1.,1,c)

func paragraph(at:Vector2,value:String,fs:int,w:float,max_lines:int,c:Color=INK) -> void:
	var shaped:=TextParagraph.new()
	shaped.width=w
	shaped.max_lines_visible=max_lines
	shaped.break_flags=TextServer.BREAK_MANDATORY|TextServer.BREAK_WORD_BOUND|TextServer.BREAK_ADAPTIVE
	for span:Array in room.hud.ink_spans(value,room.hud.paper_body):
		shaped.add_string(span[0],span[1],fs)
	if shaped.get_line_count()>0:
		shaped.draw(get_canvas_item(),at-Vector2(0,shaped.get_line_ascent(0)),c)
func line(a:Vector2,b:Vector2,c:Color=LINES,w:=1.) -> void:draw_line(a,b,c,w,true)

func plan() -> void:
	draw_rect(MAP,PLAN_PAPER)
	for i in 33:
		var x:=MAP.position.x+i*MAP.size.x/32.
		line(Vector2(x,MAP.position.y),Vector2(x,MAP.end.y),Color("#a8846740"))
	for i in 29:
		var y:=MAP.position.y+i*MAP.size.y/28.
		line(Vector2(MAP.position.x,y),Vector2(MAP.end.x,y),Color("#a8846740"))
	plan_rect(-2.1,-2.69,2.05,2.31,Color("#c9bf9e"))
	plan_rect(-1.98,-2.58,.78,.39,PAPER)
	plan_rect(-1.10,-2.58,.78,.39,PAPER)
	for i in 7:line(geo(-2.025+i*.30,-2.00),geo(-2.025+i*.30,-.46),Color("#89998a6e"))
	plan_rect(-2.91,-2.64,.66,.48,Color("#c3b392"))
	plan_rect(.86,-2.72,1.90,.8,Color("#c2b497"))
	plan_rect(1.30,-2.57,.90,.078,INK)
	plan_rect(1.50,-1.94,.51,.49,Color("#c9bd9e"))
	plan_rect(2.71,-.22,.45,1.32,Color("#cab597"))
	plan_rect(.55,2.26,1.45,.52,Color("#c2b497"))
	plan_rect(-.48,1.68,.88,.82,Color("#9eaa98"))
	plan_rect(-3.14,1.98,.91,.64,Color("#c2b497"))
	draw_circle(geo(-2.66,.28),15.,Color("#b5ad8b"),true,-1,true)
	draw_rect(MAP,INK,false,2.,true)
	line(geo(-3.2,-1.65),geo(-3.2,1.50),PAPER,7.)
	line(geo(-3.2,-1.65),geo(-3.2,1.50),TEAL,1.2)
	line(geo(-3.12,-1.65),geo(-3.12,1.50),TEAL,1.2)
	line(geo(-2.21,2.8),geo(-1.25,2.8),PAPER,7.)
	var hinge:=geo(-2.21,2.8)
	line(hinge,hinge+Vector2(0,-67),INK,1.5)
	draw_arc(hinge,67.,-PI*.5,0.,28,LIGHT,1.,true)
	for i in mini(13,BOOK.size()):
		var p:Vector3=BOOK[i][3]
		var pt:=geo(p.x,p.z)
		if i==6:pt+=Vector2(5,5)
		if i==10:pt+=Vector2(-22,-6)
		var focus:=i==selected
		draw_circle(pt,12.0 if focus else 10.5,PAPER,true,-1,true)
		draw_circle(pt,10.0 if focus else 8.5,RED if focus else TEAL,true,-1,true)
		draw_string(room.hud.mono,pt+Vector2(-12,4),str(i+1),HORIZONTAL_ALIGNMENT_CENTER,24,11,Color.WHITE)
		regions.append([Rect2(pt-Vector2(14,14),Vector2(28,28)),i])
	var p:Vector3=room.player.global_position
	if not room.home.PLAN.BED.has_point(Vector2(p.x,p.z)):return
	var here:=geo(p.x,p.z)
	var forward:Vector2=Vector2(-sin(room.yaw),-cos(room.yaw))
	draw_colored_polygon(PackedVector2Array([here+forward*10.,here-forward*6.+forward.orthogonal()*5.,here-forward*6.-forward.orthogonal()*5.]),RED)

func house_xy(x:float,z:float) -> Vector2:
	return Vector2(55+(x+3.2)*36.,193+(z+5.55)*36.)

func house_rect(x:float,z:float,w:float,d:float,col:Color) -> void:
	var box:=Rect2(house_xy(x,z),Vector2(w,d)*36.)
	draw_rect(box,col)
	draw_rect(box,INK,false,1.6,true)

func house_plan() -> void:
	draw_rect(MAP,PLAN_PAPER)
	house_rect(3.56,3.15,5.38,1.64,Color("#c2bd98"))
	house_rect(-3.2,-2.8,6.4,5.6,Color("#debb90"))
	house_rect(3.32,-5.55,6.20,8.70,Color("#e0c49c"))
	house_rect(.48,-5.55,2.72,2.63,Color("#cbbfa8"))
	house_rect(3.41,-5.52,5.97,.66,LIGHT)
	house_rect(4.49,-3.68,2.26,.99,Color("#b8a586"))
	house_rect(4.25,-.24,1.02,2.89,Color("#bf9771"))
	house_rect(6.34,.57,.83,1.27,Color("#c2b497"))
	house_rect(9.0,-.32,.47,2.87,LIGHT)
	house_rect(-2.1,-2.69,2.05,2.31,Color("#b2b6a2"))
	house_rect(.85,-2.72,1.90,.80,Color("#b09b80"))
	for z in [-1.145,-3.725]:
		line(house_xy(3.25,z-.41),house_xy(3.25,z+.41),PAPER,7.)
	label(house_xy(-2.4,.5),"卧室",18)
	label(house_xy(6.65,2.64),"客厅",17)
	label(house_xy(6.00,4.27),"阳台",15)
	label(house_xy(7.17,-3.2),"厨房",17)
	label(house_xy(.79,-3.78),"浴室",15)
	if room.home.courtyard:
		line(house_xy(9.52,-1.94),house_xy(9.52,-.90),PAPER,6.)
	for i in [13,14,15,16,17,18,19,BEDROOM_DOOR_PAGE,COURTYARD_PAGE]:
		if i==COURTYARD_PAGE and not room.home.courtyard:continue
		var point:Vector3=BOOK[i][3]
		var pt:=house_xy(point.x,point.z)
		if i==17:pt+=Vector2(0,18)
		draw_circle(pt,12.,PLAN_PAPER,true,-1,true)
		draw_circle(pt,10.,RED if selected==i else TEAL,true,-1,true)
		draw_string(room.hud.mono,pt+Vector2(-11,4),str(i+1),HORIZONTAL_ALIGNMENT_CENTER,22,11,Color.WHITE)
		regions.append([Rect2(pt-Vector2(13,13),Vector2(26,26)),i])
	var pos:Vector3=room.player.position
	if room.home.courtyard and room.home.courtyard.contains(pos):
		label(house_xy(6.85,-.57),"你在院子里 →",15,RED)
		return
	var here:=house_xy(pos.x,pos.z)
	var front:=Vector2(-sin(room.yaw),-cos(room.yaw))
	draw_colored_polygon(PackedVector2Array([here+front*8.,here-front*6.+front.orthogonal()*5.,here-front*6.-front.orthogonal()*5.]),RED)

func status() -> String:
	match selected:
		13:return "已做过 %d 份早餐"%room.home.d.meals
		14:return ["电视已关闭","港湾气象台","七号影廊"][room.home.d.tv]
		COFFEE_PAGE:
			var grinder:Dictionary=room.home.d.get("hand_grinder",{})
			return "现磨粉 %d 份  ·  已品尝 %d 杯"%[int(grinder.get("servings",0)),int(room.home.d.coffee.cups)]
		17:return "烤箱 %d°C · 已享用 %d 枚烤梨"%[roundi(room.home.d.oven_state.temp),room.home.d.oven_state.baked]
		18:return "阳台门已打开" if room.home.d.balcony else "阳台门已合上"
		COURTYARD_PAGE:return "门外信箱已查过" if room.home.d.get("entry",{}).get("received",false) else "对准东墙出户门按 E"
		BEDROOM_DOOR_PAGE:return "木移门已打开，可以穿过" if room.home.d.door else "木移门合着，靠近对准把手按 E"
		19:return "住户簿已有 %d 条生活记录"%room.home.d.house_log.size()
		15:return "花洒正在出水" if room.home.d.shower else "花洒已关闭"
		0:return "已寄出 %d / 3 封回信"%room.post.d.sent.size()
		1:return "四时影展 已收藏 %d / 4 张"%room.s.stamps.size()
		2:return "左帘 %d%%　右帘 %d%%　通风窗%s"%[roundi(room.drapes.fraction[0]*100.),roundi(room.drapes.fraction[1]*100.),"已打开" if room.s.vent else "已合上"]
		3:return "留下 %d 份品茶记录"%room.tea.d.tastings.size()
		4:return "已保存 %d 段房间录音"%room.s.takes.size()
		5:return "当前时间 "+room.clockwork.stamp
		6:return "灰卡布光练习 %d / 3"%room.task_light.state.studies.size()
		7:return "已寻回 %d / 3 张底片"%room.atelier.data.found.size()
		8:return "闹铃 "+room.clockwork.time_text(room.clockwork.alarm_at)+(" 已上弦" if room.clockwork.data.armed else " 已停用")
		10:return "模型装配 %d / 6　%s"%[room.boatyard.state.fitted,room.boatyard.Kit.FINISH[int(room.boatyard.state.paint)]]
		11:return "已冲洗 %d 卷　·　每卷最多 6 格"%room.rolls.data.library.size()
		12:return "来访 %d 次　·　已留影 %d / 3 种姿态"%[room.visitor.state.visits,room.visitor.state.frames.size()]
		_:return "室内照片 %d 张"%room.photo_count

func draw_tour_right() -> void:
	# One calm optional sheet; the existing single navigation pin is reused.
	for i in TOUR.size():
		var r:=Rect2(594.+float(i)*108.,118.,101.,41.)
		var chosen:=i==tour_stage
		if chosen:draw_paper(self,r,true)
		var caption:String=str(TOUR[i].tab)
		if tour_seen.has(i):caption="✓ "+caption
		draw_string(room.hud.paper_body,r.position+Vector2(0,27),caption,HORIZONTAL_ALIGNMENT_CENTER,r.size.x,16,INK if chosen else LIGHT)
		line(r.position+Vector2(9,35),r.end-Vector2(9,6),RED if chosen else LINES,1.)
		regions.append([r,-10-i])
	var stop:Dictionary=TOUR[tour_stage]
	label(Vector2(594,220),str(stop.title),37,INK,room.hud.paper_title)
	paragraph(Vector2(595,268),str(stop.summary),18,419.,2)
	line(Vector2(594,333),Vector2(1019,333))
	for i in stop.steps.size():
		draw_circle(Vector2(600,363+i*56),2.5,RED)
		paragraph(Vector2(613,368+i*56),str(stop.steps[i]),17,401.,2)
	paragraph(Vector2(594,508),"这是最后一站。可以留在阳台，也可以随时回屋。" if tour_stage==TOUR.size()-1 else "可随时停下探索。到达标记后，按 F1 看下一站。",15,418.,2,TEAL)
	var r:=Rect2(592,541,221,47)
	draw_paper(self,r,true)
	line(r.position+Vector2(18,38),r.end-Vector2(18,9),RED,.9)
	var text:="收起这站的标记" if marked==selected and tour_pin==tour_stage else "Enter  标记并回到房间"
	paragraph(r.position+Vector2(14,30),text,16,r.size.x-25.,1)
	regions.append([r,-3])
	label(Vector2(845,570),"第 %d / %d 站"%[tour_stage+1,TOUR.size()],16,TEAL)

func _draw() -> void:
	if not visible or not room:return
	draw_rect(Rect2(Vector2.ZERO,size),Color("#0d1716b0"))
	var sc:=factor()
	draw_set_transform(origin(),0.,Vector2.ONE*sc)
	draw_paper(self,Rect2(Vector2.ZERO,PAGE))

	line(Vector2(551,132),Vector2(555,602),Color("#8c5e393f"),2.)
	line(Vector2(45,102),Vector2(1023,100),LINES,1.1)
	label(Vector2(47,42),"七号住宅  /  住户留存",14,TEAL,room.hud.mono)
	label(Vector2(46,80),"七号房 · 住户手册",35,INK,room.hud.paper_title)
	label(Vector2(884,64),"F1  合上手册",16)
	regions=[[Rect2(858,26,177,62),-2]]
	var tour_button:=Rect2(653.,36.,186.,43.)
	draw_paper(self,tour_button,true)
	paragraph(tour_button.position+Vector2(17.,28.),"T  回到住户手册" if tour_open else "T  第一次到家",17,163.,1)
	regions.append([tour_button,-7])
	if whole:house_plan()
	else:plan()
	label(Vector2(55,138),"七号住宅   /   全屋" if whole else "七号住宅   /   卧室详图",15,TEAL,room.hud.mono)
	var map_key:=Rect2(375,110,145,36)
	line(map_key.position+Vector2(9,31),map_key.end-Vector2(9,5),LINES)
	label(Vector2(389,134),"查看卧室详图" if whole else "查看全屋平面",15,TEAL)
	regions.append([map_key,-6])
	label(Vector2(55,596),"▲ 你的位置     点击平面上的编号翻阅物件",15,INK)
	line(Vector2(558,144),Vector2(556,600),Color("#f6dcac8c"))
	if tour_open:
		draw_tour_right()
		line(Vector2(42,614),Vector2(1025,611),LINES)
		label(Vector2(46,638),"栖间   /   住户留存本",13,LIGHT)
		label(Vector2(855,638),"第一次到家",14,LIGHT)
		return
	var ch:Array=BOOK[selected]
	label(Vector2(594,152),"%02d  /  %s"%[selected+1,ch[1]],15,TEAL,room.hud.mono)
	label(Vector2(594,208),ch[0],39,INK,room.hud.paper_title)
	paragraph(Vector2(595,259),ch[2],18,406.,-1)
	line(Vector2(594,325),Vector2(1019,325))
	for j in 3:
		draw_circle(Vector2(599,359+j*42),2.3,RED)
		paragraph(Vector2(611,363+j*42),ch[4][j],16,407.,2)
	label(Vector2(594,508),status(),16,TEAL)
	var pin_rect:=Rect2(592,541,193,46)
	draw_paper(self,pin_rect,true)
	line(pin_rect.position+Vector2(18,37),pin_rect.end-Vector2(18,9),RED,.9)
	draw_string(room.hud.paper_body,pin_rect.position+Vector2(0,29),"收起地点标记" if marked==selected else "在房间内标记",HORIZONTAL_ALIGNMENT_CENTER,pin_rect.size.x,16,INK)
	regions.append([pin_rect,-3])
	for j in 2:
		var r:=Rect2(809+j*101,541,93,46)
		line(r.position+Vector2(13,37),r.end-Vector2(13,9),LINES)
		draw_string(room.hud.paper_body,r.position+Vector2(0,29),"上一页" if j==0 else "下一页",HORIZONTAL_ALIGNMENT_CENTER,93,15,INK)
		regions.append([r,-4-j])
	line(Vector2(42,614),Vector2(1025,611),LINES)
	label(Vector2(46,638),"栖间   /   住户留存本",13,LIGHT)
	label(Vector2(897,639),"%02d   /   %02d"%[selected+1,BOOK.size()],14,LIGHT,room.hud.mono)

func input(e:InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
		var at:Vector2=(e.position-origin())/factor()
		for region in regions:
			if not region[0].has_point(at):continue
			match int(region[1]):
				-7:toggle_tour()
				-6:whole=not whole;queue_redraw()
				-2:close()
				-3:pin()
				-4:turn_page(-1)
				-5:turn_page(1)
				-10,-11,-12,-13:select_tour(-10-int(region[1]))
				_:select(region[1])
			return
	if e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_ESCAPE,KEY_F1:close()
			KEY_ENTER,KEY_KP_ENTER:pin()
			KEY_T:toggle_tour()
			KEY_RIGHT,KEY_D:turn_page(1)
			KEY_LEFT,KEY_A:turn_page(-1)
