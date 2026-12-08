extends Node3D
## Playable field station. Coordinates follow the exterior model's doorway contract.
signal message(text_:String)
const DOOR_X:=60.833
const DOOR_Z:=-1.635
const FLOOR:=.65
const HANDLE:=Vector3(61.693,1.66,DOOR_Z+.044)
const BOOK:=Vector3(61.54,1.444,-4.23)
const LAMP:=Vector3(62.02,1.56,-4.37)
const BODY_WIDTH:=.960
var visit
var room
var gateway:AnimatableBody3D
var door_open:=false
var door_move:Tween
var chart:CanvasLayer
var notebook:=false
var ledger_seen:=false
var lamp_on:=true
var lantern:OmniLight3D
var wick:StandardMaterial3D
var pine:StandardMaterial3D
var grain:StandardMaterial3D
var metal:StandardMaterial3D

func setup(owner_) -> void:
	visit=owner_
	room=visit.game
	pine=finish(Color("#867255"),.83)
	pine.albedo_texture=preload("res://forest/cabin_plank.webp")
	pine.uv1_scale=Vector3(1.23,1.23,1.)
	grain=finish(Color("#665039"),.79)
	metal=finish(Color("#645d50"),.43,.49)
	build_door()
	build_approach()
	build_room()
	build_notebook()

func finish(c:Color,rough:float,metallic:=0.) -> StandardMaterial3D:
	var ret:=StandardMaterial3D.new()
	ret.albedo_color=c
	ret.roughness=rough
	ret.metallic=metallic
	return ret

func block(parent:Node3D,p:Vector3,s:Vector3,m:Material) -> MeshInstance3D:
	var instance:=MeshInstance3D.new()
	var mesh_:=BoxMesh.new()
	mesh_.size=s
	instance.mesh=mesh_
	instance.material_override=m
	parent.add_child(instance)
	instance.position=p
	return instance

func shape(parent:CollisionObject3D,at:Vector3,s:Vector3) -> void:
	var part:=CollisionShape3D.new()
	var body_shape:=BoxShape3D.new()
	body_shape.size=s
	part.shape=body_shape
	parent.add_child(part)
	part.position=at

func target(at:Vector3,s:Vector3,key:String) -> Area3D:
	var area:=Area3D.new()
	add_child(area)
	area.position=at
	area.set_meta("action",key)
	shape(area,Vector3.ZERO,s)
	return area

func tag(at:Vector3,word:String,tint:Color,scale_:float) -> Label3D:
	var label_:=Label3D.new()
	label_.text=word
	label_.font_size=48
	label_.outline_size=2
	label_.outline_modulate=Color("#251d17")
	label_.modulate=tint
	label_.pixel_size=scale_/48.
	add_child(label_)
	label_.position=at
	return label_

func build_door() -> void:
	gateway=AnimatableBody3D.new()
	gateway.set_meta("action","forest_cabin_door")
	gateway.sync_to_physics=false
	add_child(gateway)
	gateway.position=Vector3(DOOR_X,(FLOOR+2.59)*.5,DOOR_Z)
	var height:=1.904
	shape(gateway,Vector3(BODY_WIDTH*.5,0.,0.),Vector3(BODY_WIDTH,height,.094))
	var stave:=Vector3(BODY_WIDTH*.5,0.,0.)
	block(gateway,stave,Vector3(BODY_WIDTH,height,.077),grain)
	for i in 6:
		var x:=.080+i*.158
		block(gateway,Vector3(x,0.,.039),Vector3(.151,height-.026,.019),pine)
	for y in [-.646,.596]:
		block(gateway,Vector3(.471,y,-.048),Vector3(.898,.083,.024),grain)
		block(gateway,Vector3(.216,y,.054),Vector3(.386,.037,.019),metal)
	for side in [-1.,1.]:
		block(gateway,Vector3(.851,.040,side*.058),Vector3(.120,.042,.054),metal)
		block(gateway,Vector3(.893,.072,side*.048),Vector3(.078,.141,.023),metal)
	var plaque:=block(self,Vector3(61.32,2.714,-1.504),Vector3(.840,.122,.058),grain)
	plaque.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tag(Vector3(61.32,2.713,-1.472),"林  溪  值  守  屋",Color("#ead6af"),.063)

func build_approach() -> void:
	# A physical low footboard bridges the wet path to the porch with no jump.
	var board:=StaticBody3D.new()
	add_child(board)
	board.position=Vector3(61.32,.495,.035)
	board.rotation.x=.164
	shape(board,Vector3.ZERO,Vector3(1.19,.058,1.125))
	block(board,Vector3.ZERO,Vector3(1.19,.058,1.125),grain)
	for z in [-.46,-.33,-.20,-.07,.06,.19,.32,.45]:
		block(board,Vector3(0.,.029,z),Vector3(1.16,.012,.010),pine)

func build_room() -> void:
	var table:=Vector3(61.66,1.307,-4.39)
	block(self,table,Vector3(1.228,.081,.576),pine)
	for x in [-.526,.526]:
		for z in [-.227,.227]:
			block(self,table+Vector3(x,-.345,z),Vector3(.061,.660,.067),grain)
	var barrier:=StaticBody3D.new()
	add_child(barrier)
	barrier.position=table+Vector3(0.,-.308,0.)
	shape(barrier,Vector3.ZERO,Vector3(1.23,.69,.56))
	var book:=Vector3(BOOK.x,1.362,BOOK.z)
	var envelope:=finish(Color("#82694a"),.87)
	var paper:=finish(Color("#d5c5a0"),.87)
	var edge:=finish(Color("#aa7650"),.80)
	for x in [-.091,.091]:
		block(self,book+Vector3(x,0.,0.),Vector3(.177,.018,.252),envelope)
		block(self,book+Vector3(x,.014,0.),Vector3(.165,.013,.235),paper)
		for i in 6:
			block(self,book+Vector3(x,.022,-.080+.026*i),Vector3(.113,.0018,.003),edge)
	var title:=tag(BOOK+Vector3(0.,-.051,0.),"巡溪簿",Color("#4d392b"),.041)
	title.rotation.x=-PI*.5
	target(BOOK,Vector3(.40,.22,.30),"forest_cabin_book")
	var base:=Vector3(LAMP.x,1.381,LAMP.z)
	wick=finish(Color("#ffce83"),.47)
	wick.emission_enabled=true
	wick.emission=Color("#ffc771")
	wick.emission_energy_multiplier=1.10
	block(self,base,Vector3(.132,.033,.132),metal)
	block(self,base+Vector3.UP*.086,Vector3(.085,.134,.086),wick)
	block(self,base+Vector3.UP*.163,Vector3(.135,.023,.132),metal)
	for x in [-.053,.053]:
		for z in [-.053,.053]:
			block(self,base+Vector3(x,.087,z),Vector3(.013,.149,.013),metal)
	target(LAMP,Vector3(.22,.36,.25),"forest_cabin_lamp")
	lantern=OmniLight3D.new()
	lantern.light_color=Color("#fbc579")
	lantern.light_energy=1.26
	lantern.omni_range=4.45
	lantern.omni_attenuation=1.40
	lantern.shadow_enabled=false
	add_child(lantern)
	lantern.position=LAMP+Vector3(-.10,.11,.10)
	# Optional plain props mark a lookout, but stay outside the walking route.
	var bench:=Vector3(59.38,1.13,-4.74)
	block(self,bench,Vector3(.63,.062,.879),pine)
	for z in [-.35,.35]:
		block(self,bench+Vector3(0.,-.237,z),Vector3(.495,.46,.072),grain)

func build_notebook() -> void:
	chart=CanvasLayer.new()
	chart.layer=19
	add_child(chart)
	chart.hide()
	var shade:=ColorRect.new()
	shade.color=Color("#171b18da")
	chart.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var paper:=PanelContainer.new()
	shade.add_child(paper)
	paper.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	paper.offset_left=-286
	paper.offset_right=286
	paper.offset_top=-166
	paper.offset_bottom=166
	var background:=StyleBoxFlat.new()
	background.bg_color=Color("#ddc5a0")
	background.border_width_left=3
	background.border_width_right=3
	background.border_width_top=3
	background.border_width_bottom=3
	background.border_color=Color("#988267")
	background.content_margin_left=25
	background.content_margin_right=25
	background.content_margin_top=21
	background.content_margin_bottom=21
	paper.add_theme_stylebox_override("panel",background)
	var stack:=VBoxContainer.new()
	stack.add_theme_constant_override("separation",19)
	paper.add_child(stack)
	var title:=Label.new()
	title.text="巡溪簿    /    第十七页"
	title.add_theme_font_override("font",preload("res://guide/fonts/MaShanZheng-Regular.ttf"))
	title.add_theme_font_size_override("font_size",34)
	title.add_theme_color_override("font_color",Color("#3a2e25"))
	stack.add_child(title)
	var prose:=Label.new()
	prose.text="午后，浅水漫上桥边的白石。没有封桥，只在松树下留了一盏灯。\n\n如果你走到这里，欢迎在屋里坐一会儿。雨停了，沿石径走回去；不要把林子带走，把它记住就好。"
	prose.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	prose.add_theme_font_size_override("font_size",20)
	prose.add_theme_color_override("font_color",Color("#3a2e25"))
	stack.add_child(prose)
	var close_label:=Label.new()
	close_label.text="E / Esc    合上巡溪簿"
	close_label.add_theme_font_size_override("font_size",17)
	close_label.add_theme_color_override("font_color",Color("#5c4a3a"))
	stack.add_child(close_label)

func prompt(action:String) -> String:
	match action:
		"forest_cabin_door":return "E   "+("掩上值守屋的门" if door_open else "推开值守屋的门")
		"forest_cabin_book":return "E   翻开巡溪簿"
		"forest_cabin_lamp":return "E   "+("熄灭桌灯" if lamp_on else "点亮桌灯")
	return ""

func use(action:String) -> void:
	match action:
		"forest_cabin_door":
			if door_move and door_move.is_running():return
			var p:Vector3=room.player.position
			if door_open and p.x>60.64 and p.x<62.03 and p.z> -2.81 and p.z< -1.32:
				message.emit("先离开门扇摆动的位置，再把门合上。")
				return
			door_open=not door_open
			door_move=create_tween()
			door_move.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
			door_move.tween_property(gateway,"rotation:y",PI*.53 if door_open else 0.,.43).set_trans(Tween.TRANS_CUBIC)
			room.sfx("wood",HANDLE,-16.)
		"forest_cabin_book":
			ledger_seen=true
			notebook=true
			room.player.velocity=Vector3.ZERO
			room.in_transition=true
			chart.show()
		"forest_cabin_lamp":
			lamp_on=not lamp_on
			lantern.visible=lamp_on
			wick.emission_energy_multiplier=1.10 if lamp_on else .0
			room.sfx("switch",LAMP,-17.)

func close_book() -> void:
	notebook=false
	chart.hide()
	room.in_transition=false
	room.player.velocity=Vector3.ZERO
	message.emit("合上巡溪簿。门外的石径仍通向前院。")
