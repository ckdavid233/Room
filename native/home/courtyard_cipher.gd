extends Node3D
## Original courtyard puzzle. Cogito inspired the separate inspect/use component;
## this module contains no borrowed assets or implementation.
const KEY_PREFIX:="cipher_"
const BOARD:=Vector3(14.71,1.20,.365)
const CLUE_AT:=[Vector3(.14,1.27,-2.68),Vector3(9.434,1.24,.12),Vector3(17.02,.88,-3.207)]
const CLUE_NORMAL:=[Vector3.FORWARD*-1.,Vector3.LEFT,Vector3.BACK]
const CLUE_WHERE:=["卧室北墙","客厅电视柜左端上方","院里长凳"]
const CLUE_TEXT:=["月亮偏要待在燕子的右边。","燕子的左邻，挨着它的那扇，留给屋瓦。","今天是晴天，三扇窗里都没有云。"]
const FIGURES:=["云","燕","月","瓦"]
const ANSWER:=[3,1,2]
const FINAL:="燕子回到屋瓦上了。［里层刻着：晚归的人，也有一扇为他亮着的窗。］"
var home
var room
var record:Dictionary
var rack:Node3D
var badge:Node3D
var reveal:Node3D
var positions:Array[Array]=[]
var dial_frames:Array[Node3D]=[]
var dial_tweens:Array[Tween]=[]
var unit_box:=BoxMesh.new()
var notice:Label3D
var wood:StandardMaterial3D
var bronze:StandardMaterial3D
var chalk:StandardMaterial3D
var ink:StandardMaterial3D
var paper:StandardMaterial3D

func setup(h) -> void:
	home=h
	room=h.room
	if not home.d.get("courtyard_cipher") is Dictionary:home.d.courtyard_cipher={}
	record=home.d.courtyard_cipher
	var saved:Variant=record.get("dials")
	var dials:Array[int]=[0,0,0]
	if saved is Array and saved.size()==3:
		for i in 3:
			if saved[i] is int:dials[i]=posmod(saved[i],FIGURES.size())
	record.dials=dials
	var known:Variant=record.get("known",0)
	record.known=int(known)&7 if known is int else 0
	record.solved=record.get("solved",false)==true and dials==ANSWER
	wood=room.props.material("392f25",.76)
	bronze=room.props.material("ac7641",.35,.48)
	chalk=room.props.material("ecd1a0",.69)
	chalk.emission_enabled=true
	chalk.emission=Color("#c7a97d")
	chalk.emission_energy_multiplier=.22
	ink=room.props.material("292018",.88)
	paper=room.props.material("c5ab82",.83)
	build_board()
	for i in 3:build_clue(i)
	refresh()

func box(parent:Node3D,at:Vector3,sz:Vector3,mat:Material) -> MeshInstance3D:
	var m:=BoxMesh.new()
	m.size=sz
	return room.props.visual(parent,m,mat,at)

func label_at(parent:Node3D,at:Vector3,text_:String,scale_:float,tint:Color) -> Label3D:
	var label:=Label3D.new()
	label.text=text_
	label.font_size=46
	label.modulate=tint
	label.outline_size=2
	label.outline_modulate=Color("#191815")
	label.pixel_size=scale_/46.
	label.position=at
	parent.add_child(label)
	return label

func area(parent:Node3D,at:Vector3,sz:Vector3,suffix:String) -> Area3D:
	var hit:Area3D=home.hit(parent.to_global(at),sz,KEY_PREFIX+suffix)
	hit.global_basis=parent.global_basis
	return hit

func build_board() -> void:
	rack=Node3D.new()
	add_child(rack)
	rack.position=BOARD
	rack.rotation.y=PI
	home.block(BOARD+Vector3(0.,-.30,.09),Vector3(1.10,1.80,.15))
	box(rack,Vector3(0.,-.12,-.07),Vector3(1.18,.82,.116),wood)
	for x in [-.46,.46]:
		box(rack,Vector3(x,-.61,-.067),Vector3(.073,1.18,.10),wood)
	for y in [-.53,.29]:
		box(rack,Vector3(0.,y,-.006),Vector3(1.20,.026,.028),bronze)
	label_at(rack,Vector3(0.,.19,.006),"归巢窗格",.055,Color("#eed4a5"))
	for i in 3:
		var x:float=(i-1)*.318
		var dial:=Node3D.new()
		rack.add_child(dial)
		dial.position=Vector3(x,-.068,.03)
		dial_frames.append(dial)
		dial_tweens.append(null)
		box(dial,Vector3.ZERO,Vector3(.253,.251,.050),bronze)
		box(dial,Vector3(0.,0.,.029),Vector3(.217,.208,.023),ink)
		var tiles:Array[Node3D]=[]
		for f in FIGURES.size():
			var tile:=Node3D.new()
			dial.add_child(tile)
			tile.position=Vector3(0.,.008,.049)
			draw_motif(tile,f,.70,chalk)
			tiles.append(tile)
		positions.append(tiles)
		label_at(rack,Vector3(x,-.235,.02),str(i+1),.044,Color("#d2b98e"))
		area(rack,Vector3(x,-.063,.053),Vector3(.267,.265,.095),"dial"+str(i))
	reveal=Node3D.new()
	rack.add_child(reveal)
	reveal.position=Vector3(0.,-.390,.018)
	box(reveal,Vector3.ZERO,Vector3(.82,.151,.025),bronze)
	box(reveal,Vector3(0.,0.,.016),Vector3(.79,.115,.011),wood)
	notice=label_at(reveal,Vector3(-.036,0.,.025),"试一试窗闩",.049,Color("#eed4a5"))
	box(reveal,Vector3(.354,0.,.028),Vector3(.039,.043,.037),bronze)
	area(rack,Vector3(0.,-.39,.049),Vector3(.86,.171,.110),"latch")
	area(rack,Vector3(0.,.195,.046),Vector3(.77,.153,.091),"guide")
	badge=Node3D.new()
	rack.add_child(badge)
	badge.position=Vector3(.413,.31,.032)
	draw_motif(badge,1,1.50,bronze)
	badge.rotate_z(.15)
	badge.hide()

func build_clue(i:int) -> void:
	var card:=Node3D.new()
	add_child(card)
	card.position=CLUE_AT[i]
	var normal:Vector3=CLUE_NORMAL[i]
	card.rotation.y=atan2(normal.x,normal.z)
	card.rotation.z=deg_to_rad(4. if i==1 else -5.)
	box(card,Vector3.ZERO,Vector3(.235,.154,.016),paper)
	box(card,Vector3(0.,.071,.004),Vector3(.110,.023,.021),bronze)
	label_at(card,Vector3(0.,-.007,.011),"归巢札记",.034,Color("#251c13"))
	label_at(card,Vector3(0.,-.048,.013),["一","二","三"][i],.029,Color("#3c291b"))
	area(card,Vector3(0.,0.,.022),Vector3(.249,.167,.069),"clue"+str(i))

func draw_motif(parent:Node3D,which:int,scale_:float,mat:Material) -> void:
	var shapes:Array=[
		[[-8,-3],[-10,0],[-8,3],[-5,4],[-3,8],[0,8],[3,5],[7,5],[10,2],[9,-2],[6,-3],[-8,-3]],
		[[-12,6],[-6,4],[-2,0],[0,2],[2,0],[8,6],[12,7],[6,1],[2,-2],[1,-5],[-3,-7],[-2,-3],[-6,-1],[-12,6]],
		[[6,7],[1,8],[-4,6],[-7,2],[-7,-2],[-4,-6],[1,-8],[6,-6],[3,-4],[1,-1],[1,2],[3,5],[6,7]],
		[[-11,1],[0,8],[11,1],[7,1],[7,-6],[-7,-6],[-7,1],[-11,1]]
	]
	var path:Array=shapes[which]
	var batch:=SurfaceTool.new()
	batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	unit_box.size=Vector3.ONE
	for i in path.size()-1:
		var a:=Vector2(path[i][0],path[i][1])*scale_*.011
		var b:=Vector2(path[i+1][0],path[i+1][1])*scale_*.011
		var delta:=b-a
		var at:=(a+b)*.5
		var width:=.010*scale_
		var dimensions:=Vector3(delta.length()+width*.3,width,.010)
		var pose:=Transform3D(Basis(Vector3.BACK,delta.angle())*Basis.from_scale(dimensions),Vector3(at.x,at.y,.006))
		batch.append_from(unit_box,0,pose)
	room.props.visual(parent,batch.commit(),mat,Vector3.ZERO)

func refresh() -> void:
	for i in 3:
		for f in FIGURES.size():positions[i][f].visible=int(record.dials[i])==f
	badge.visible=record.solved
	notice.text="窗已归巢 · 读背面" if record.solved else "试一试窗闩"

func clue_count() -> int:
	return int(bool(int(record.known)&1))+int(bool(int(record.known)&2))+int(bool(int(record.known)&4))

func prompt(key:String) -> String:
	var use_key:=key.trim_prefix(KEY_PREFIX)
	if use_key=="guide":return "E   查看归巢窗格的题签"
	if use_key=="latch":return "E   "+("读归巢窗格背面的刻字" if record.solved else "试一试窗闩")
	if use_key.begins_with("clue"):return "E   读一张归巢札记   ·   %d/3"%clue_count()
	if use_key.begins_with("dial"):
		var i:=int(use_key.right(1))
		if record.solved:return "归巢窗格   ·   第 %d 扇：%s"%[i+1,FIGURES[record.dials[i]]]
		return "E / R   正拨 / 反拨第 %d 扇   ·   当前：%s"%[i+1,FIGURES[record.dials[i]]]
	return ""

func use(key:String,alternate:bool) -> void:
	var use_key:=key.trim_prefix(KEY_PREFIX)
	if use_key.begins_with("dial"):
		if record.solved:return
		var i:=int(use_key.right(1))
		record.dials[i]=posmod(int(record.dials[i])+(-1 if alternate else 1),FIGURES.size())
		refresh()
		if dial_tweens[i]!=null and dial_tweens[i].is_valid():dial_tweens[i].kill()
		dial_frames[i].rotation.y=-.33 if alternate else .33
		dial_tweens[i]=create_tween()
		dial_tweens[i].tween_property(dial_frames[i],"rotation:y",0.,.20).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		room.save_game()
		return
	if alternate:return
	if use_key=="guide":
		var line:="三扇窗不重复，从左往右。札记留在卧室北墙、电视柜左端上方、院里长凳。"
		if record.known==7:line="从左往右：月在燕右，瓦紧挨燕左，没有云。拨好后试窗闩。"
		room.hud.tell(line)
	elif use_key.begins_with("clue"):
		var i:=int(use_key.right(1))
		record.known=int(record.known)|(1<<i)
		room.save_game()
		room.hud.tell("札记 %s：%s   已读 %d/3。" %[CLUE_WHERE[i],CLUE_TEXT[i],clue_count()])
	elif use_key=="latch":
		if record.solved:
			room.hud.tell(FINAL)
		elif record.dials!=ANSWER:
			room.hud.tell("窗闩只动了一下。再想想三张札记，拨盘不会重置。")
		else:
			record.solved=true
			refresh()
			badge.position.y=.24
			create_tween().tween_property(badge,"position:y",.31,.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			room.save_game()
			room.hud.tell(FINAL)
