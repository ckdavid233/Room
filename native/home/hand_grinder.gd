extends Node3D
## Hand-cranked burr grinder. Motion is driven by the user's drag, not a timer.
const ACTION:="home_hand_grinder"
const AT:=Vector3(5.59,.942,-5.18)
const REQUIRED:=TAU*2.0
const DRAG_TO_RAD:=.013
const DRAWER_TRAVEL:=.114
var room
var state:Dictionary
var crank:Node3D
var knob:Node3D
var drawer:Node3D
var pull:Node3D
var beans:Node3D
var powder:MeshInstance3D
var held:=false
var visual_angle:=0.0
var pending_angle:=0.0
var drawer_amount:=0.0
var audio_cooldown:=0.0
var save_after_drag:=false

func setup(game) -> void:
	room=game
	process_priority=-5
	var home:Dictionary=room.s.home
	if not home.get("hand_grinder") is Dictionary:home["hand_grinder"]={}
	state=home["hand_grinder"]
	state.merge({"stage":0,"angle":0.0,"servings":0},false)
	state.stage=clampi(int(state.stage),0,3)
	state.angle=clampf(float(state.angle),0.,REQUIRED)
	state.servings=clampi(int(state.servings),0,8)
	if state.stage==0:state.angle=0.
	if state.stage>=2:state.angle=REQUIRED
	pending_angle=float(state.angle)
	visual_angle=pending_angle
	drawer_amount=1. if int(state.stage)==3 else 0.
	position=AT
	var walnut:Material=room.props.material("51402f",.54)
	var baking:Material=room.props.material("32271f",.77)
	var brass:Material=room.props.material("ae9162",.38,.72)
	var steel:Material=room.props.material("535753",.40,.70)
	var enamel:Material=room.props.material("646e62",.52,.06)
	var brown:Material=room.props.material("3b2418",.82)
	var grounds:Material=room.props.material("41281a",.93)
	var handlewood:Material=room.props.material("433024",.52)
	var parts:Node3D=self
	box(parts,Vector3(.174,.024,.158),Vector3(0,.014,0),walnut)
	box(parts,Vector3(.168,.024,.152),Vector3(0,.100,0),walnut)
	for x in [-.075,.075]:
		box(parts,Vector3(.017,.070,.151),Vector3(x,.057,0),walnut)
		box(parts,Vector3(.014,.006,.140),Vector3(x*.90,.038,0),steel)
	for x in [-.054,.054]:
		for z in [-.050,.050]:
			tube(parts,.012,.013,.005,Vector3(x,.002,z),baking)
	box(parts,Vector3(.137,.067,.012),Vector3(0,.057,-.070),walnut)
	tube(parts,.052,.049,.009,Vector3(0,.115,0),brass)
	tube(parts,.049,.038,.052,Vector3(0,.140,0),enamel)
	ring(parts,.044,.054,Vector3(0,.169,0),brass)
	tube(parts,.043,.042,.004,Vector3(0,.165,0),baking)
	tube(parts,.012,.013,.038,Vector3(0,.177,0),steel)
	tube(parts,.013,.013,.006,Vector3(0,.195,0),brass)
	for i in 4:
		var x:float=-.058+.038*i
		var plate:=box(parts,Vector3(.018,.012,.0018),Vector3(x,.100,.077),brass)
		plate.rotation.z=PI*.25
		box(parts,Vector3(.008,.001,.0021),Vector3(x,.100,.078),steel)
	drawer=Node3D.new()
	add_child(drawer)
	box(drawer,Vector3(.132,.007,.122),Vector3(0,.033,0),walnut)
	box(drawer,Vector3(.142,.040,.010),Vector3(0,.055,.067),walnut)
	box(drawer,Vector3(.130,.021,.009),Vector3(0,.047,-.056),baking)
	for x in [-.063,.063]:
		box(drawer,Vector3(.008,.021,.119),Vector3(x,.047,0),baking)
	pull=Node3D.new()
	drawer.add_child(pull)
	pull.position=Vector3(0,.056,.080)
	box(pull,Vector3(.032,.006,.009),Vector3.ZERO,brass)
	for x in [-.012,.012]:
		box(pull,Vector3(.007,.007,.010),Vector3(x,0.,-.006),brass)
	powder=tube(drawer,.043,.049,.011,Vector3(0,.043,0),grounds)
	crank=Node3D.new()
	add_child(crank)
	crank.position.y=.202
	box(crank,Vector3(.108,.007,.014),Vector3(.042,0,0),steel)
	tube(crank,.009,.010,.005,Vector3(.006,.005,0),brass)
	knob=Node3D.new()
	crank.add_child(knob)
	knob.position=Vector3(.093,.015,0)
	tube(knob,.0055,.0055,.017,Vector3(0,-.007,0),steel)
	tube(knob,.012,.013,.017,Vector3(0,.005,0),handlewood)
	tube(knob,.010,.012,.004,Vector3(0,.015,0),handlewood)
	beans=Node3D.new()
	add_child(beans)
	for i in 10:
		var a:float=i*2.399963
		var spread:float=.008+.0031*i
		var b:=tube(beans,.0047,.0055,.007,Vector3(cos(a)*spread,.170,sin(a)*spread),brown)
		b.scale=Vector3(.89,.67,1.22)
		b.rotation=Vector3(.4,sin(a)*1.7,.8*cos(a))
	var area:=Area3D.new()
	add_child(area)
	area.set_meta("action",ACTION)
	var shape:=BoxShape3D.new()
	shape.size=Vector3(.202,.234,.204)
	room.props.collision(area,shape,Vector3(0,.112,.026))
	refresh()

func box(node:Node3D,size_:Vector3,at:Vector3,mat:Material) -> MeshInstance3D:
	return room.props.visual(node,room.props.box_model(size_),mat,at)

func tube(node:Node3D,top:float,bottom:float,height:float,at:Vector3,mat:Material) -> MeshInstance3D:
	var mesh:=CylinderMesh.new()
	mesh.top_radius=top
	mesh.bottom_radius=bottom
	mesh.height=height
	mesh.radial_segments=20
	return room.props.visual(node,mesh,mat,at)

func ring(node:Node3D,inner:float,outer:float,at:Vector3,mat:Material) -> void:
	var mesh:=TorusMesh.new()
	mesh.inner_radius=inner
	mesh.outer_radius=outer
	mesh.rings=24
	mesh.ring_segments=10
	room.props.visual(node,mesh,mat,at)

func prompt() -> String:
	var count:=int(state.servings)
	var stock:="    /    现磨粉 %d 份"%count
	match int(state.stage):
		0:return ("先冲一杯再续磨" if count>=8 else "E  倒入咖啡豆")+stock
		1:return "按住左键向右拖  %s %d%%%s"%["续磨" if float(state.angle)>.01 else "研磨",floori(float(state.angle)*100./REQUIRED),stock]
		2:return "已磨好    E  拉开粉屉"+stock
		3:return ("先冲一杯再取粉" if count>=8 else "E  取粉，推回粉屉")+stock
	return ""

func reachable() -> bool:
	return room.mode=="play" and not room.props.held and room.camera.global_position.distance_to(to_global(Vector3(0,.13,.07)))<1.05

func use() -> void:
	if not reachable():
		room.hud.tell("走近料理台，空出一只手。")
		return
	match int(state.stage):
		0:
			if int(state.servings)>=8:
				room.hud.tell("现磨粉已存满，先冲一杯。")
				return
			state.stage=1
			state.angle=0.
			pending_angle=0.
			visual_angle=0.
			room.hands.touch_node(self,Vector3(0,.177,.03),"dial",.56)
			room.sfx("tea_leaves",to_global(Vector3(0,.17,0)),-19.)
		1:return
		2:
			state.stage=3
			room.hands.touch_node(pull,Vector3.ZERO,"grip",.61)
			room.sfx("drawer",pull.global_position,-20.)
		3:
			if drawer_amount<.88:return
			if int(state.servings)>=8:
				room.hud.tell("存着八份咖啡粉了，先冲一杯。")
				return
			state.servings+=1
			state.stage=0
			state.angle=0.
			pending_angle=0.
			visual_angle=0.
			room.hands.touch_node(pull,Vector3.ZERO,"dial",.40)
			room.sfx("paper",pull.global_position,-18.)
			room.hud.tell("取出一份现磨粉，现有 %d 份。去滤杯冲，或再倒豆研磨。"%int(state.servings))
	refresh()
	room.save_game()

func pointer(pressed:bool) -> bool:
	if not pressed:
		var was:=held
		end_grip()
		return was
	if room.action_id!=ACTION or not reachable() or int(state.stage)!=1:return false
	if not crank_within_reach():
		room.hud.tell("再靠近一点，手要能跟到曲柄的另一头。")
		return true
	held=true
	return true

func drag(relative:Vector2) -> bool:
	if not held:return false
	# A ratchet permits forward strokes; reset between strokes without giving
	# free progress from animation time or from dragging in the wrong direction.
	if relative.x>0.:
		pending_angle=minf(REQUIRED,minf(visual_angle+.60,pending_angle+minf(relative.x*DRAG_TO_RAD,.42)))
	return true

func end_grip() -> void:
	if not held:return
	held=false
	pending_angle=float(state.angle)
	if save_after_drag:
		save_after_drag=false
		room.save_game()

func shoulder_world() -> Vector3:
	# Looking down turns the head, not the shoulders. Keep the shoulder offset
	# vertical and behind the head in the horizontal walking plane.
	var basis_:Basis=room.camera.global_basis
	var back:=Vector3(basis_.z.x,0.,basis_.z.z).normalized()
	return room.camera.global_position+basis_.x*.178-Vector3.UP*.237+back*.055

func crank_within_reach() -> bool:
	var center:=crank.to_global(Vector3(0.,.023,0.))
	var difference:=center-shoulder_world()
	var furthest:=Vector2(difference.x,difference.z).length()+knob.position.x
	return Vector2(furthest,difference.y).length()<=.82

func grip_world() -> Vector3:
	return knob.to_global(Vector3(0.,.008,0.))

func refresh() -> void:
	if not is_instance_valid(crank):return
	drawer.position.z=DRAWER_TRAVEL*smoothstep(0.,1.,drawer_amount)
	crank.rotation.y=-fposmod(visual_angle,TAU)
	beans.visible=int(state.stage)==1
	beans.scale.y=1.-.65*float(state.angle)/REQUIRED
	beans.position.y=.160*(1.-beans.scale.y)
	powder.visible=int(state.stage)>=2 or (int(state.stage)==1 and float(state.angle)>1.5)
	powder.scale.y=.22+.78*float(state.angle)/REQUIRED

func _process(delta:float) -> void:
	if not room or not room.ready_for_play:return
	if held and (not reachable() or room.action_id!=ACTION or not crank_within_reach()):end_grip()
	tick(delta)

func tick(delta:float) -> void:
	audio_cooldown=maxf(0.,audio_cooldown-delta)
	var goal:=1. if int(state.stage)==3 else 0.
	var next_drawer:=move_toward(drawer_amount,goal,delta*2.9)
	var changed:=not is_equal_approx(next_drawer,drawer_amount)
	drawer_amount=next_drawer
	if held and int(state.stage)==1 and pending_angle>visual_angle:
		var previous:=visual_angle
		visual_angle=move_toward(visual_angle,pending_angle,delta*(5.4-.45*cos(visual_angle*4.)))
		state.angle=visual_angle
		save_after_drag=true
		changed=true
		if floori(visual_angle/(PI*.5))>floori(previous/(PI*.5)) and audio_cooldown<=0.:
			room.sfx("switch",grip_world(),-26.)
			audio_cooldown=.19
		if visual_angle>=REQUIRED:
			state.stage=2
			room.sfx("tea_leaves",pull.global_position,-21.)
			end_grip()
	if changed:refresh()
