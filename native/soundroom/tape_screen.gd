extends RefCounted
## The PC's tape editor. Its strip and VU data are measured from each WAV.
const INK:=Color("#202f2d")
const PAPER:=Color("#ded9c6")
const PALE:=Color("#b5b6a2")
const GREEN:=Color("#264a40")
const LIT:=Color("#96b899")
const CUT:=Color("#c6815c")
var edge:="in"
var focus_time:=-1.

func tab(term,direction:int) -> void:
	term.tape.move_selection(direction)
	focus_time=-1.

func play(term) -> void:
	var tape=term.tape
	var row:Dictionary=tape.current()
	if row.is_empty():return
	if tape.player.playing:tape.stop_playback()
	else:tape.cue(row.file,focus_time)

func key(term,code:int) -> void:
	var tape=term.tape
	match code:
		KEY_LEFT,KEY_A:tab(term,-1)
		KEY_RIGHT,KEY_D:tab(term,1)
		KEY_SPACE:play(term)
		KEY_TAB:edge="out" if edge=="in" else "in"
		KEY_DOWN,KEY_MINUS:tape.trim(edge,-.25)
		KEY_UP,KEY_EQUAL:tape.trim(edge,.25)
		KEY_ENTER,KEY_KP_ENTER:tape.soundtrack()
	term._refresh()

func pointer(term,p:Vector2) -> void:
	var tape=term.tape
	var row:Dictionary=tape.current()
	if Rect2(52,486,104,43).has_point(p):term._set_page(term.Page.DESKTOP)
	elif Rect2(51,158,55,68).has_point(p):tab(term,-1)
	elif Rect2(915,158,55,68).has_point(p):tab(term,1)
	elif Rect2(51,412,171,45).has_point(p):play(term)
	elif Rect2(250,412,147,45).has_point(p):edge="out" if edge=="in" else "in"
	elif Rect2(411,412,79,45).has_point(p):tape.trim(edge,-.25)
	elif Rect2(501,412,79,45).has_point(p):tape.trim(edge,.25)
	elif Rect2(733,412,236,45).has_point(p):tape.soundtrack()
	elif Rect2(60,259,901,124).has_point(p) and not row.is_empty():
		focus_time=clampf((p.x-60.)/901.*row.seconds,row["in"],row["out"]-.03)
		if tape.player.playing:tape.cue(row.file,focus_time)
	term._refresh()

func button(t,rect:Rect2,label:String,filled:=false) -> void:
	t._rounded(rect,3,GREEN if filled else Color("#c7c7b3"))
	t.draw_rect(rect,Color("#8c9983"),false,1)
	t.draw_string(t.regular,rect.position+Vector2(0,rect.size.y*.65),label,HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,17,PAPER if filled else INK)

func draw(t) -> void:
	var tape=t.tape
	t.draw_rect(Rect2(0,41,1024,535),PAPER)
	t.draw_rect(Rect2(0,41,12,535),GREEN)
	t._label("声音工作台",53,106,43,INK,t.serif)
	t._label("FIELD 07    /    TAPE LIBRARY",576,93,18,GREEN,t.mono)
	t.draw_line(Vector2(53,132),Vector2(969,132),Color("#7c897b"))
	var row:Dictionary=tape.current() if tape else {}
	button(t,Rect2(53,487,104,39),"工作台")
	if row.is_empty():
		t._label("磁带架还是空的",69,219,31,INK,t.serif)
		t._label("门旁搁板上有一台录音机。拿起来，按 V 开始，再按 V 收带。",70,280,21,GREEN)
		t._label("可以录下一阵穿窗雨、一面黑胶，或整理房间时的声音。",70,321,19,GREEN)
		return
	var idx:int=tape.selected+1
	button(t,Rect2(53,167,48,53),"‹")
	button(t,Rect2(919,167,48,53),"›")
	t._label("TAPE   %02d / %02d"%( [idx,tape.room.s.takes.size()] ),128,176,17,GREEN,t.mono)
	t._label(row.title,126,222,36,INK,t.serif)
	t._label("DAY %02d    %s"%[row.day,tape.room.state.TIMES[row.hour]],664,188,19,GREEN,t.mono)
	t._label("%.2f s    /    STEREO"%row.seconds,664,216,16,GREEN,t.mono)
	var area:=Rect2(61,258,902,122)
	t.draw_rect(area,Color("#233732"))
	for i in range(1,10):
		var x:=area.position.x+i*area.size.x/10.
		t.draw_line(Vector2(x,area.position.y+4),Vector2(x,area.end.y-4),Color("#334740"))
	var base:=area.get_center().y
	t.draw_line(Vector2(62,base),Vector2(961,base),Color("#657668"))
	var wave:PackedFloat32Array=row.wave
	var peak:=.007
	for sample in wave:peak=maxf(peak,sample)
	var a:float=row["in"]/row.seconds
	var b:float=row["out"]/row.seconds
	for i in wave.size():
		var u:float=(i+.5)/wave.size()
		var h:=maxf(1.3,pow(wave[i]/peak,.71)*46.)
		var x:=area.position.x+area.size.x*u
		t.draw_line(Vector2(x,base-h),Vector2(x,base+h),Color("#a5c9a1") if u>=a and u<=b else Color("#59665b"),4,true)
	for u in [a,b]:
		var x:float=area.position.x+area.size.x*u
		t.draw_line(Vector2(x,area.position.y),Vector2(x,area.end.y),CUT,2)
		t.draw_rect(Rect2(x-3,area.position.y,6,8),CUT)
	var pos:float=tape.player.get_playback_position() if tape.player.playing else maxf(row["in"],focus_time)
	var marker:float=area.position.x+clampf(pos/row.seconds,0,1)*area.size.x
	t.draw_line(Vector2(marker,area.position.y+1),Vector2(marker,area.end.y-1),Color("#f4ebc8"),1.5)
	t._label("IN  %05.2f      OUT  %05.2f"%[row["in"],row["out"]],65,401,15,GREEN,t.mono)
	button(t,Rect2(53,413,169,43),"停止   SPACE" if tape.player.playing else "试听   SPACE",true)
	button(t,Rect2(249,413,148,43),"剪辑   "+edge.to_upper())
	button(t,Rect2(411,413,79,43),"− ¼ s")
	button(t,Rect2(501,413,79,43),"+ ¼ s")
	var assigned:bool=tape.room.s.score_file==row.file
	button(t,Rect2(733,413,234,43),"移除展览配乐" if assigned else "选为展览配乐",assigned)
	t._label("← → 换带    Tab 切换入 / 出点    ↑ ↓ 剪辑    点击波形定位",187,514,16,GREEN)
