extends RefCounted
## Fictional pulse trainer rendered inside the existing desktop, never into the house.
enum State { ATTRACT, RUNNING, PAUSED, LOST, WON }
const ARENA:=Rect2(60,123,904,382)
const START_BUTTON:=Rect2(343,388,338,56)
const WAVES:=5
const ARMOR:=3
const AURA:=Color("#9df6cc")
const GRID:=Color("#315750")
const WARM:=Color("#f1bd74")
const BRIGHT:=Color("#eaffdb")
const MUTED:=Color("#8baea2")
const DANGER:=Color("#ff9698")
const BACK:=Color("#102726")
var state:=State.ATTRACT
var position:=ARENA.get_center()
var face:=Vector2.UP
var wave:=0
var score:=0
var best:=0
var shield:=ARMOR
var intermission:=0.
var cooldown:=0.
var dash_wait:=0.
var dash_remaining:=0.
var dash_vector:=Vector2.ZERO
var immune:=0.
var clock:=0.
var serial:=0
var summary_saved:=false
var enemies:Array[Dictionary]=[]
var pulses:Array[Dictionary]=[]
var sparks:Array[Dictionary]=[]

func enter() -> void:
	start()
	state=State.ATTRACT

func leave() -> void:
	clear()
	state=State.ATTRACT

func clear() -> void:
	enemies.clear()
	pulses.clear()
	sparks.clear()
	dash_remaining=0.
	immune=0.

func start() -> void:
	clear()
	position=ARENA.get_center()
	face=Vector2.UP
	shield=ARMOR
	score=0
	wave=0
	dash_wait=0.
	cooldown=0.
	intermission=.90
	clock=0.
	serial=0
	summary_saved=false
	state=State.RUNNING

func finish(won:bool) -> void:
	state=State.WON if won else State.LOST
	if won:score+=shield*120
	best=maxi(best,score)
	pulses.clear()

func movement() -> Vector2:
	return Vector2(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W))).limit_length()

func aim_direction() -> Vector2:
	return Vector2(float(Input.is_physical_key_pressed(KEY_RIGHT))-float(Input.is_physical_key_pressed(KEY_LEFT)),float(Input.is_physical_key_pressed(KEY_DOWN))-float(Input.is_physical_key_pressed(KEY_UP))).limit_length()

func key(code:int) -> void:
	if code==KEY_ENTER or code==KEY_KP_ENTER:
		if state in [State.ATTRACT,State.WON,State.LOST]:start()
		elif state==State.PAUSED:state=State.RUNNING
		return
	if code==KEY_P and state in [State.RUNNING,State.PAUSED]:
		state=State.PAUSED if state==State.RUNNING else State.RUNNING
		return
	if state!=State.RUNNING:return
	match code:
		KEY_SHIFT:dash(movement())
		KEY_SPACE:fire(face)
		KEY_LEFT:fire(Vector2.LEFT)
		KEY_RIGHT:fire(Vector2.RIGHT)
		KEY_UP:fire(Vector2.UP)
		KEY_DOWN:fire(Vector2.DOWN)

func click(p:Vector2) -> void:
	if state in [State.ATTRACT,State.WON,State.LOST] and START_BUTTON.has_point(p):
		start()
		return
	if state==State.PAUSED:
		if START_BUTTON.has_point(p):state=State.RUNNING
		return
	if state==State.RUNNING and ARENA.has_point(p):fire((p-position).normalized())

func dash(direction:Vector2) -> void:
	if dash_wait>0.:return
	dash_vector=direction.normalized() if not direction.is_zero_approx() else face
	dash_wait=1.45
	dash_remaining=.14
	immune=maxf(immune,.25)

func fire(direction:Vector2) -> void:
	if not direction.is_zero_approx():face=direction.normalized()
	if cooldown>0. or pulses.size()>=22:return
	pulses.append({"p":position+face*18.,"v":face*580.,"life":.83})
	cooldown=.18

func next_wave() -> void:
	wave+=1
	if wave>1:shield=mini(ARMOR,shield+1)
	var count:=3+wave
	for i in count:
		var season:=posmod(i+wave*2,4)
		var offset:=fmod(.18+float(i)*.223+float(wave)*.17,.76)+.12
		var at:=Vector2.ZERO
		match season:
			0:at=ARENA.position+Vector2(offset*ARENA.size.x,19)
			1:at=Vector2(ARENA.end.x-20.,ARENA.position.y+offset*ARENA.size.y)
			2:at=Vector2(ARENA.position.x+offset*ARENA.size.x,ARENA.end.y-20.)
			3:at=ARENA.position+Vector2(20,offset*ARENA.size.y)
		var heavy:=wave>=2 and i%3==1
		var tempo:=wave>=3 and i%3==2
		serial+=1
		enemies.append({"p":at,"hp":2 if heavy else 1,"wait":.65+.16*i,"r":17. if heavy else 12.5,"speed":(52. if heavy else (98. if tempo else 70.))+wave*6.,"heavy":heavy,"tempo":tempo,"id":serial})

func burst(at:Vector2,color:Color) -> void:
	if sparks.size()>36:return
	for i in 6:
		var angle:=float(i)*TAU/6.+clock
		sparks.append({"p":at,"v":Vector2.from_angle(angle)*(45.+i*7),"life":.26,"color":color})

func step(dt:float,walk:Vector2=Vector2.ZERO,aim:Vector2=Vector2.ZERO,hold_fire:=false) -> void:
	if state!=State.RUNNING:return
	dt=clampf(dt,0.,.047)
	clock+=dt
	cooldown=maxf(0.,cooldown-dt)
	immune=maxf(0.,immune-dt)
	dash_wait=maxf(0.,dash_wait-dt)
	intermission=maxf(0.,intermission-dt)
	if not aim.is_zero_approx():fire(aim)
	elif hold_fire:fire(face)
	if dash_remaining>0.:
		position+=dash_vector*(740.*dt)
		dash_remaining=maxf(0.,dash_remaining-dt)
	else:position+=walk.limit_length()*dt*223.
	position=position.clamp(ARENA.position+Vector2.ONE*18.,ARENA.end-Vector2.ONE*18.)
	if enemies.is_empty() and intermission<=0.:
		if wave>=WAVES:
			finish(true)
			return
		next_wave()
	for i in range(pulses.size()-1,-1,-1):
		var p:=pulses[i]
		var old:Vector2=p.p
		p.p=old+Vector2(p.v)*dt
		p.life-=dt
		if p.life<=0. or not ARENA.grow(8.).has_point(p.p):
			pulses.remove_at(i)
			continue
		for j in range(enemies.size()-1,-1,-1):
			var bot:=enemies[j]
			if bot.wait>0.:continue
			var closest:=Geometry2D.get_closest_point_to_segment(bot.p,old,p.p)
			if closest.distance_squared_to(bot.p)>pow(float(bot.r)+5.,2):continue
			bot.hp-=1
			burst(closest,AURA)
			pulses.remove_at(i)
			if bot.hp<=0:
				score+=160 if bot.heavy else (125 if bot.tempo else 100)
				enemies.remove_at(j)
				if enemies.is_empty():intermission=.95
			break
	for i in range(enemies.size()-1,-1,-1):
		var bot:=enemies[i]
		bot.wait-=dt
		if bot.wait>0.:continue
		var toward:=Vector2(bot.p).direction_to(position)
		var drift:=toward.orthogonal()*sin(clock*3.+float(bot.id))*9. if bot.tempo else Vector2.ZERO
		bot.p+=dt*(toward*float(bot.speed)+drift)
		if immune<=0. and position.distance_squared_to(bot.p)<pow(float(bot.r)+14.,2):
			shield-=1
			immune=1.05
			burst(position,DANGER)
			bot.p-=toward*72.
			if shield<=0:
				finish(false)
				return
	for i in range(sparks.size()-1,-1,-1):
		var spark:=sparks[i]
		spark.life-=dt
		if spark.life<=0.:sparks.remove_at(i)
		else:spark.p+=spark.v*dt

func label(ui,value:String,at:Vector2,font_size:int,ink:Color=BRIGHT,mono:=false) -> void:
	ui._label(value,at.x,at.y,font_size,ink,ui.mono if mono else ui.bold)

func draw(ui) -> void:
	ui.draw_rect(Rect2(0,41,1024,535),BACK)
	ui.draw_rect(ARENA,Color("#132f2d"))
	for x in range(80,960,32):ui.draw_line(Vector2(x,123),Vector2(x,505),Color("#203e36"))
	for y in range(139,501,16):ui.draw_line(Vector2(60,y),Vector2(964,y),Color("#1d3932"))
	ui.draw_rect(ARENA,GRID,false,2.)
	for q in [ARENA.position+Vector2(10,10),ARENA.end-Vector2(10,10),Vector2(ARENA.end.x-10,ARENA.position.y+10),Vector2(ARENA.position.x+10,ARENA.end.y-10)]:
		ui.draw_circle(q,3.,AURA,true,-1,true)
	label(ui,"脉冲方阵",Vector2(61,86),28)
	label(ui,"PULSE GRID  /  CRT",Vector2(214,85),16,MUTED,true)
	label(ui,"波次 %02d/%02d"%[wave,WAVES],Vector2(462,78),17,AURA)
	label(ui,"积分 %05d"%score,Vector2(650,78),17,WARM)
	label(ui,"最佳 %05d"%best,Vector2(822,78),17,MUTED)
	label(ui,"护盾",Vector2(463,103),13,MUTED)
	for i in ARMOR:
		ui.draw_rect(Rect2(507+i*18,91,12,13),AURA if i<shield else GRID)
	label(ui,"冲刺",Vector2(650,103),13,MUTED)
	ui.draw_rect(Rect2(694,95,100,5),GRID)
	ui.draw_rect(Rect2(694,95,(1.-dash_wait/1.45)*100,5),AURA)
	label(ui,"WASD 移动   方向键 / 左键 发脉冲   Shift 冲刺   P 暂停   Backspace 工作台   Esc 离开电脑",Vector2(62,548),16,MUTED)
	if state!=State.ATTRACT:
		for bot in enemies:
			var p:Vector2=bot.p
			var r:float=bot.r
			var hue:=WARM if bot.heavy else (DANGER if bot.tempo else Color("#80b5ff"))
			if bot.wait>0.:
				ui.draw_arc(p,r+5.,0.,TAU,28,hue.darkened(.45),1.4,true)
				continue
			var tilt:=clock*(2. if bot.tempo else .7)+float(bot.id)
			var vertices:=PackedVector2Array()
			var sides:=6 if bot.heavy else (3 if bot.tempo else 4)
			for i in sides:vertices.append(p+Vector2.from_angle(tilt+float(i)*TAU/sides)*r)
			ui.draw_colored_polygon(vertices,hue.darkened(.63))
			vertices.append(vertices[0])
			ui.draw_polyline(vertices,hue,2.1,true)
			ui.draw_circle(p,3.7,hue,true,-1,true)
			if bot.hp>1:ui.draw_circle(p,7.4,hue,false,1.3,true)
		for p in pulses:
			var at:Vector2=p.p
			var direction:=Vector2(p.v).normalized()
			ui.draw_line(at-direction*11.,at,AURA,5.,true)
			ui.draw_circle(at,2.3,BRIGHT,true,-1,true)
		for spark in sparks:
			var light:Color=spark.color
			light.a=clampf(float(spark.life)*3.,0.,.80)
			ui.draw_circle(spark.p,2.,light,true,-1,true)
		var glyph:=PackedVector2Array([position+face*17.,position-face*12.+face.orthogonal()*12.,position-face*7.,position-face*12.-face.orthogonal()*12.])
		ui.draw_colored_polygon(glyph,BRIGHT)
		ui.draw_arc(position,19. if immune>0. else 14.3,0.,TAU,32,AURA if immune>0. else GRID,2.,true)
	if state==State.RUNNING:
		if enemies.is_empty() and intermission>0.:
			label(ui,"下一波准备" if wave<WAVES else "校验完成",Vector2(451,165),21,WARM)
		return
	ui.draw_rect(Rect2(181,170,662,308),Color("#102825fa"))
	ui.draw_rect(Rect2(181,170,662,308),GRID,false,2.)
	label(ui,"CRT 机台   /   05 波",Vector2(216,208),15,AURA,true)
	var title:="让信号通过方阵"
	var note:="用脉冲重新校准故障养护机器人。每过一波回一格护盾。"
	var action:="Enter   开始校验"
	match state:
		State.PAUSED:
			title="机台暂停";note="游戏画面暂停。继续验证，或按 Backspace 返回。";action="Enter   继续"
		State.LOST:
			title="护盾耗尽";note="本局 %05d  /  最佳 %05d。可再开一局。"%[score,best];action="Enter   再玩一次"
		State.WON:
			title="方阵校验完成";note="本局 %05d  /  最佳 %05d。已完成五波。"%[score,best];action="Enter   再玩一次"
	label(ui,title,Vector2(215,278),36)
	label(ui,note,Vector2(215,327),17,MUTED)
	ui.draw_rect(START_BUTTON,AURA)
	label(ui,action,START_BUTTON.position+Vector2(30,35),20,Color("#193429"))
