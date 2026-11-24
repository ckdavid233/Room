extends Node3D
const Kit=preload("res://boatyard/model.gd")
const NAMES:=["柚木甲板","客舱围壁","驾驶室","遮雨篷","烟囱","前桅与支索"]
const ENGLISH:=["TEAK DECK","SALOON","WHEELHOUSE","CANOPY","FUNNEL","FOREMAST"]
const START:=[Vector2(.057,.079),Vector2(-.067,.086),Vector2(.087,.065),Vector2(-.056,.089),Vector2(.081,.071),Vector2(.079,.057)]
const ANGLES:=[-30,45,-45,30,60,-30]
const TOP:=[.017,.041,.029,.012,.040,.109]
const SHELF:=Vector3(1.840,1.998,-2.675)
const WORK:=Vector3(2.225,.729,-1.730)
var room
var state:Dictionary
var model:Node3D
var pieces:Array[MeshInstance3D]=[]
var rests:Array[Transform3D]=[]
var board:Node3D
var gantry:Node3D
var slider:Node3D
var nut:Node3D
var collet:Node3D
var cover:Node3D
var rail:MeshInstance3D
var screw:MeshInstance3D
var guides:Array[MeshInstance3D]=[]
var marks:Array[MeshInstance3D]=[]
var body:StaticBody3D
var led:=SpotLight3D.new()
var active:=false
var gripping:=false
var pressing:=false
var plan_view:=false
var help:=true
var clamp_time:=0.
var last_pt:=Vector2.ZERO
var pickup:=Vector3.ZERO
var pose:Transform3D
var view_width:=64.
var in_transit:=false
var status:=""
var page_time:=0.
var theta:=0.
var offset:=Vector2.ZERO
var lift:=.026

func setup(game) -> void:
	room=game
	position=SHELF
	model=Kit.ASSET.instantiate()
	add_child(model)
	for name_:String in Kit.COMPONENTS:
		var piece:=model.find_child(name_,true,false) as MeshInstance3D
		pieces.append(piece)
		rests.append(piece.transform)
	board=model.find_child("SlipwayBoard",true,false)
	gantry=model.find_child("BenchGantry",true,false)
	slider=model.find_child("SlidingHead",true,false)
	nut=model.find_child("TravelNut",true,false)
	collet=model.find_child("Collet",true,false)
	cover=model.find_child("KitBox",true,false)
	cover.position=Vector3(0,.069,-.086)
	cover.rotation.x=1.32
	state=room.s.boatyard
	state.fitted=clampi(int(state.get("fitted",0)),0,6)
	state.paint=clampi(int(state.get("paint",0)),0,2)
	reset_loose()
	if state.get("loose") is Array and state.loose.size()==4 and int(state.fitted)<6:
		offset=Vector2(clampf(float(state.loose[0]),-.16,.16),clampf(float(state.loose[1]),-.13,.13))
		theta=wrapf(float(state.loose[2]),-PI,PI)
		lift=clampf(float(state.loose[3]),0.,.085)
	Kit.paint(model,state.paint)
	var metal:StandardMaterial3D=room.props.material("b0a38e",.25,.80)
	rail=room.props.visual(self,room.props.box_model(Vector3(.005,.005,1.)),metal,Vector3.ZERO)
	screw=room.props.visual(self,room.props.cylinder(.0019,.0019,1.),metal,Vector3.ZERO)
	for sign_ in [-1,1]:
		var support:MeshInstance3D=room.props.visual(room,room.props.box_model(Vector3(.013,.016,.53)),metal,WORK+Vector3(sign_*.235,-.040,-.205))
		guides.append(support)
	var lime:StandardMaterial3D=room.props.material("d9ce79",.60,.12)
	for i in 2:marks.append(room.props.visual(self,room.props.box_model(Vector3(.015 if i==0 else .0009,.0007,.0009 if i==0 else .015)),lime,Vector3.ZERO))
	body=StaticBody3D.new()
	room.add_child(body)
	body.global_position=SHELF+Vector3(0,.069,0)
	body.set_meta("action","boatyard")
	var hit:=BoxShape3D.new()
	hit.size=Vector3(.424,.162,.164)
	room.props.collision(body,hit,Vector3.ZERO)
	room.add_child(led)
	led.global_position=Vector3(2.225,1.939,-2.577)
	led.look_at(WORK)
	led.light_color=Color("#ffe4b8")
	led.spot_range=2.8
	led.light_energy=1.18
	led.spot_angle=43.
	led.light_size=.085
	led.shadow_enabled=true
	led.shadow_bias=.023
	fitted_mode(false)
	set_process(false)

func reset_loose() -> void:
	var i:=mini(5,int(state.fitted))
	offset=START[i]
	theta=deg_to_rad(ANGLES[i])
	lift=.028

func persist() -> void:
	remember()
	room.save_game()

func remember() -> void:
	state.loose=[offset.x,offset.y,theta,lift] if int(state.fitted)<6 else []

func fitted_mode(work:bool) -> void:
	var next:=int(state.fitted)
	board.visible=work
	gantry.visible=work and next<6
	cover.visible=not work and next<6
	led.visible=work
	for runner in guides:runner.visible=work
	for node in [slider,nut,collet,screw,rail]:node.visible=work and next<6
	for j in 6:
		pieces[j].visible=j<next or (work and j==next)
		pieces[j].transform=rests[j]
	for note in marks:note.visible=work and next<6
	if work and next<6:move_fixture()

func move_fixture() -> void:
	var i:=int(state.fitted)
	if i>=6:return
	var at:=rests[i].origin+Vector3(offset.x,lift,offset.y)
	pieces[i].transform=Transform3D(Basis(Vector3.UP,theta)*rests[i].basis,at)
	var y_top:float=at.y+TOP[i]
	# Each axis terminates at the same measured attachment on the model.
	slider.position=Vector3(at.x,.222,-.111)
	nut.position=Vector3(at.x,.222,at.z)
	rail.position=(slider.position+nut.position)*.5
	rail.scale.z=maxf(.001,absf(at.z+.111))
	collet.position=Vector3(at.x,y_top+.0035,at.z)
	collet.rotation.y=clamp_time*TAU*2.7
	screw.position=Vector3(at.x,(y_top+.009+.222)*.5,at.z)
	screw.scale.y=maxf(.001,.222-y_top-.009)
	for mark in marks:mark.position=rests[i].origin+Vector3.UP*.0011
	pickup=to_global(nut.position)

func open() -> void:
	if room.mode!="play" or active:return
	room.set_mode("boatyard")
	active=true
	in_transit=true
	help=true
	plan_view=false
	gripping=false
	pressing=false
	clamp_time=0.
	pose=room.camera.transform
	view_width=room.camera.fov
	room.hud.notice=""
	fitted_mode(true)
	set_process(true)
	room.sfx("drawer",WORK,-13.)
	var origin_pose:Transform3D=room.camera.transform
	var look:=view_pose(false)
	var start:=global_position
	var tween:=create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_method(func(x:float):
		global_position=start.lerp(WORK,x)+Vector3.BACK*.14*sin(x*PI)
		room.camera.transform=origin_pose.interpolate_with(look,x)
		room.camera.fov=lerpf(view_width,34.,x),0.,1.,.55)
	await tween.finished
	in_transit=false

func view_pose(top:bool) -> Transform3D:
	var goal:=WORK+Vector3(-.002,.063,.016)
	var eye:=WORK+Vector3(.014,.742,.041) if top else WORK+Vector3(.097,.404,.502)
	return Transform3D(Basis.IDENTITY,eye).looking_at(goal,Vector3.FORWARD if top else Vector3.UP)

func close() -> void:
	if in_transit:return
	active=false
	pressing=false
	gripping=false
	in_transit=true
	persist()
	var start:Transform3D=room.camera.transform
	var tween:=create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_method(func(x:float):
		global_position=WORK.lerp(SHELF,x)+Vector3.BACK*.11*sin(x*PI)
		room.camera.transform=start.interpolate_with(pose,x)
		room.camera.fov=lerpf(34.,view_width,x),0.,1.,.39)
	await tween.finished
	fitted_mode(false)
	in_transit=false
	set_process(false)
	room.set_mode("play")

func cursor(p:Vector2) -> Vector2:
	var origin:Vector3=to_local(room.camera.project_ray_origin(p))
	var ray:Vector3=global_basis.inverse()*room.camera.project_ray_normal(p)
	if absf(ray.y)<.0001:return Vector2(INF,INF)
	var h:float=rests[mini(5,int(state.fitted))].origin.y+lift
	var pos:=origin+ray*((h-origin.y)/ray.y)
	return Vector2(pos.x,pos.z)

func nudge(xz:Vector2) -> void:
	offset=(offset+xz).clamp(Vector2(-.145,-.128),Vector2(.145,.128))
	clamp_time=0.
	move_fixture()

func aligned() -> bool:
	return offset.length()<=.005 and absf(angle_difference(theta,0.))<deg_to_rad(3.5) and lift<.0036

func feedback(text_:String) -> void:
	status=text_
	page_time=2.6
	room.hud.queue_redraw()

func finish_part() -> void:
	var i:=int(state.fitted)
	state.fitted=i+1
	gripping=false
	pressing=false
	clamp_time=0.
	room.sfx("peg",pickup,-12.)
	reset_loose()
	fitted_mode(true)
	persist()
	if state.fitted==6:
		feedback("青鳞号已组装。选择涂装后，可以到房内电脑试航。")
		update_harbour()
	else:feedback(NAMES[i]+"已就位")

func update_harbour() -> void:
	if not room.terminal.harbour.scene:return
	if room.terminal.harbour.scene.is_inside_tree():room.terminal.harbour.scene.fit_launch(int(state.paint))

func color(i:int) -> void:
	state.paint=i
	Kit.paint(model,i)
	if int(state.fitted)==6:update_harbour()
	feedback("船厂涂装   /   "+Kit.FINISH[i])
	persist()

func input(e:InputEvent) -> void:
	if in_transit:return
	var i:=int(state.fitted)
	if e is InputEventKey and not e.echo and e.physical_keycode==KEY_SPACE:
		if i<6:
			pressing=e.pressed and aligned()
			if e.pressed and not pressing:feedback("对齐两道中心线、调正方向，再把零件降到定位销。")
			if not e.pressed:clamp_time=0.
		return
	if e is InputEventKey and e.pressed and (not e.echo or e.physical_keycode in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]):
		var step:=.0006 if e.shift_pressed else .0030
		match e.physical_keycode:
			KEY_ESCAPE:close();return
			KEY_H:help=not help;return
			KEY_TAB:
				plan_view=not plan_view
				room.camera.transform=view_pose(plan_view)
				return
			KEY_1,KEY_2,KEY_3:color(e.physical_keycode-KEY_1);return
		if i>=6:return
		match e.physical_keycode:
			KEY_Q,KEY_E:
				theta=wrapf(theta+deg_to_rad(-15 if e.physical_keycode==KEY_Q else 15),-PI,PI)
				clamp_time=0.
				move_fixture()
			KEY_LEFT:nudge(Vector2(-step,0))
			KEY_RIGHT:nudge(Vector2(step,0))
			KEY_UP:nudge(Vector2(0,-step))
			KEY_DOWN:nudge(Vector2(0,step))
			KEY_R:
				lift=0. if offset.length()<.01 else minf(lift,.011)
				move_fixture()
	if i>=6:return
	if e is InputEventMouseButton:
		if e.button_index==MOUSE_BUTTON_LEFT:
			gripping=e.pressed
			last_pt=cursor(e.position)
			if not e.pressed:persist()
		elif e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			lift=clampf(lift+(.0025 if e.button_index==MOUSE_BUTTON_WHEEL_UP else -.0025)*(0.25 if e.shift_pressed else 1.),0,.085)
			clamp_time=0.
			move_fixture()
	if e is InputEventMouseMotion and gripping:
		var p:=cursor(e.position)
		if p.is_finite() and last_pt.is_finite():nudge((p-last_pt)*(.23 if e.shift_pressed else 1.))
		last_pt=p

func _process(dt:float) -> void:
	if page_time>0.:page_time=maxf(0.,page_time-dt)
	if not active or in_transit:return
	if pressing and aligned():
		clamp_time+=minf(dt,.12)
		collet.rotation.y=clamp_time*TAU*2.7
		if clamp_time>=.70:finish_part()

func draw(ui) -> void:
	if in_transit:return
	var v:Vector2=ui.size
	var i:=int(state.fitted)
	ui.draw_texture_rect(ui.fade_top,Rect2(0,0,v.x,132),false)
	ui.draw_texture_rect(ui.fade_bottom,Rect2(0,v.y-135,v.x,135),false)
	ui.line_text(Vector2(33,41),"青鳞号   /   "+("船厂验收" if i==6 else NAMES[i]),23,ui.IVORY,ui.serif)
	ui.line_text(Vector2(35,69),"AOI MODEL WORKS     S–07   /   1 : 40",14,ui.PALE,ui.mono)
	ui.line_text(Vector2(v.x-285,42),"%02d / 06   ·   %s"%[i,Kit.FINISH[int(state.paint)]],18,ui.IVORY,ui.sans,250,HORIZONTAL_ALIGNMENT_RIGHT)
	if i<6:
		var gauge:="X  %+.1f mm     Z  %+.1f mm     净空  %.1f mm     转角  %+.0f°"%[offset.x*1000.,offset.y*1000.,lift*1000.,rad_to_deg(theta)]
		ui.line_text(Vector2(34,v.y-87),gauge,19,ui.IVORY,ui.mono)
		if help:
			ui.line_text(Vector2(34,v.y-55),"拖动夹具　 方向键微调　 Shift 精调　 Q / E 旋转　 滚轮升降　 R 轻放",16)
			ui.line_text(Vector2(34,v.y-27),"Tab 俯视　 按住空格压合　 1–3 试色　 H 收起说明　 Esc 放回书架",16,ui.PALE)
		var p:Vector2=room.camera.unproject_position(to_global(rests[i].origin))
		ui.draw_arc(p,12.,0.,TAU,28,Color("#e7d39e88"),1.3,true)
		if aligned():
			ui.line_text(p+Vector2(15,-8),"压合  %02d%%"%roundi(clamp_time/.70*100.),15,ui.IVORY)
	else:
		ui.line_text(Vector2(34,v.y-61),"1 海松绿     2 铁锈红     3 群青蓝     Tab 换个角度     Esc 放回书架",17)
		ui.line_text(Vector2(35,v.y-31),"到房内电脑按 N，装好的这艘船会出现在航线上。",16,ui.PALE)
	if page_time>0.:ui.line_text(Vector2(35,99),status,16)
