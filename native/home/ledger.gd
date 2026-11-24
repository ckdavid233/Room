extends RefCounted
## This program edits the exact same circuit levels as the physical wall switches.
const LABELS:=["卧室顶灯","岛台吊灯","客厅落地灯","橱下工作灯","镜前灯"]
const KEYS:=["Bedroom","Pendant","Floor","Strip","Vanity"]
const INK:=Color("#263f39")
const SAGE:=Color("#647a63")
const PAPER:=Color("#e6dfc9")
var home
var ui
var selected:=0
var reply:=""
func setup(h,t) -> void:
	home=h;ui=t
	home.d.merge({"scenes":{},"house_log":[]},false)
func add(entry:String) -> void:
	var row:Dictionary={"day":int(home.room.s.day),"time":home.room.clockwork.stamp,"entry":entry}
	home.d.house_log.push_front(row)
	if home.d.house_log.size()>32:home.d.house_log.pop_back()
func save_scene(slot:String) -> void:
	home.d.scenes[slot]=home.d.circuits.duplicate()
	reply="已记下 "+slot+" 的五路亮度。"
	home.room.save_game()
	ui._refresh()
func recall(slot:String) -> void:
	if not home.d.scenes.has(slot):
		reply="先记下 "+slot+" 的灯光。"
	else:
		for k in KEYS:home.d.circuits[k]=clampi(int(home.d.scenes[slot].get(k,0)),0,3)
		home.lighting.dirty=.4
		reply="已切换到 "+slot+"。"
		home.room.save_game()
	ui._refresh()
func key(code:int) -> void:
	if code>=KEY_1 and code<=KEY_5:selected=code-KEY_1;home.lighting.change(KEYS[selected],false)
	elif code in [KEY_UP,KEY_DOWN]:selected=posmod(selected+(1 if code==KEY_DOWN else -1),5)
	elif code in [KEY_SPACE,KEY_ENTER]:home.lighting.change(KEYS[selected],false)
	elif code in [KEY_RIGHT,KEY_R]:home.lighting.change(KEYS[selected],true)
	elif code==KEY_A:save_scene("A")
	elif code==KEY_B:save_scene("B")
	elif code==KEY_Q:recall("A")
	elif code==KEY_W:recall("B")
	ui._refresh()
func click(p:Vector2) -> void:
	for i in 5:
		if Rect2(48,199+52*i,483,43).has_point(p):
			selected=i
			home.lighting.change(KEYS[i],p.x>356.)
			ui._refresh()
			return
	for i in 4:
		if Rect2(49+i*120,479,112,40).has_point(p):
			if i<2:save_scene("A" if i==0 else "B")
			else:recall("A" if i==2 else "B")
			return
func draw() -> void:
	ui.draw_rect(Rect2(0,41,1024,535),PAPER)
	ui._label("HOUSE   /   07",49,82,17,SAGE,ui.mono)
	ui._label("七号住户簿",46,139,42,INK,ui.serif)
	ui._label("第 %d 天     %s"%[home.room.s.day,home.room.clockwork.stamp],732,123,23,INK,ui.mono)
	ui.draw_line(Vector2(47,160),Vector2(971,160),INK,2)
	ui._label("灯路",50,190,18,SAGE,ui.bold)
	ui._label("住户记录",583,190,18,SAGE,ui.bold)
	for i in 5:
		var y:=201+i*52
		var level:int=home.d.circuits[KEYS[i]]
		if i==selected:ui.draw_rect(Rect2(47,y-2,482,44),Color("#d2d1b8"))
		ui._label("%02d"%[i+1],58,y+26,16,SAGE,ui.mono)
		ui._label(LABELS[i],112,y+27,21,INK)
		for j in 3:ui.draw_rect(Rect2(367+j*41,y+7,28,19),Color("#9c733e") if j<level else Color("#b4b69f"))
	ui.draw_line(Vector2(553,186),Vector2(553,517),Color("#a7ae97"),1)
	if home.d.house_log.is_empty():
		ui._label("在厨房做一份早餐，",583,266,22,INK,ui.serif)
		ui._label("第一条记录就会出现在这里。",583,307,19,SAGE)
	else:
		for i in mini(5,home.d.house_log.size()):
			var r:Dictionary=home.d.house_log[i]
			ui._label("D%02d  %s"%[r.day,r.time],582,235+i*52,14,SAGE,ui.mono)
			ui._label(str(r.entry),702,236+i*52,17,INK)
	for i in 4:
		ui.draw_rect(Rect2(49+i*120,479,112,40),INK if i<2 else SAGE)
		ui._label(["记下 A","记下 B","还原 A","还原 B"][i],64+i*120,506,18,PAPER)
	ui._label(reply if reply!="" else "1–5 灯开关    R 调光    A / B 记下    Q / W 还原",49,553,16,SAGE)
