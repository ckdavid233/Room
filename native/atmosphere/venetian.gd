extends Node3D
## Real cambered timber slats share one instanced mesh. Lift and tilt are
## mechanically independent. The ladder tapes always end at the bottom rail.
const COUNT:=23
const TOP:=2.586
const CENTER:=Vector3(-3.058,0.,-.075)
const CHAIN_Z:=.79
var room
var state:Dictionary
var blades:MultiMesh
var tapes:MultiMesh
var links:MultiMesh
var rail:MeshInstance3D
var bead:MultiMesh
var handle:StaticBody3D
var wand:MeshInstance3D
var grabbed:=false
var amount:=0.
var tilt:=.0
var angular:=0.
var last_tilt:=-8.
var special:=false
var pull:=0.
var moving:=false
var first:=true
var ticking:=false

func instanced(label:String,mesh:Mesh,mat:Material,count:int) -> MultiMesh:
	var batch:=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.mesh=mesh
	batch.instance_count=count
	var part:=MultiMeshInstance3D.new()
	part.name=label
	part.multimesh=batch
	part.material_override=mat
	add_child(part)
	return batch

func curved_veneer() -> Mesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for face in [-1,1]:
		for j in 8:
			var quad:Array[Vector3]=[]
			var uv:Array[Vector2]=[]
			for corner in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,1)]:
				var u:float=(j+corner.x)/8.
				var x:=lerpf(-.040,.040,u)
				var y:float=.0045*(1.-pow(2.*u-1.,2))+.0014*float(face)
				quad.append(Vector3(x,y,lerpf(-1.54,1.54,corner.y)))
				uv.append(Vector2(corner.y*3.6+.20,u*.089+.31))
			for k in ([0,1,2,0,2,3] if face==1 else [0,2,1,0,3,2]):
				st.set_uv(uv[k])
				st.add_vertex(quad[k])
	st.generate_normals()
	st.generate_tangents()
	st.index()
	return st.commit()

func setup(game) -> void:
	room=game
	for i in range(35,64):
		var old:=room.room_model.find_child("Mesh%03d"%i,true,false) as MeshInstance3D
		if old:old.hide()
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=Color("#c9ad85")
	mat.albedo_texture=preload("res://desk_details/table_albedo.jpg")
	mat.roughness=.57
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	var webbing:StandardMaterial3D=room.props.material("a68e68",.88)
	var brass:StandardMaterial3D=room.props.material("b99d6c",.33,.66)
	var thread:StandardMaterial3D=room.props.material("6c614d",.91)
	blades=instanced("QuarterSawnSlats",curved_veneer(),mat,COUNT)
	tapes=instanced("CottonLadderTape",room.props.box_model(Vector3(.002,1.,.015)),webbing,6)
	links=instanced("LadderRungs",room.props.box_model(Vector3(.078,.0015,.003)),thread,COUNT*3)
	rail=room.props.visual(self,room.props.box_model(Vector3(.075,.017,3.095)),mat,Vector3.ZERO)
	var sphere:=SphereMesh.new()
	sphere.radius=.0035
	sphere.height=.007
	sphere.radial_segments=8
	sphere.rings=3
	bead=instanced("ContinuousBrassBeadChain",sphere,brass,272)
	handle=StaticBody3D.new()
	add_child(handle)
	handle.position=Vector3(-2.842,1.59,CHAIN_Z)
	handle.set_meta("action","blind_chain")
	var shape:=BoxShape3D.new()
	shape.size=Vector3(.080,.45,.082)
	room.props.collision(handle,shape,Vector3.ZERO)
	room.props.visual(self,room.props.box_model(Vector3(.214,.011,.026)),brass,Vector3(-2.948,2.608,CHAIN_Z))
	for s in [-1,1]:
		var wire:MeshInstance3D=room.props.visual(self,room.props.cylinder(.0013,.0013,1.164),thread,Vector3(-2.842,2.008,CHAIN_Z+s*.012))
		wire.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wand=room.props.visual(handle,room.props.cylinder(.007,.0085,.175),brass,Vector3(.002,-.118,0))
	wand.rotation.z=.015
	state=room.s.shade
	amount=clampf(float(state.get("lift",float(room.s.blinds))),0,1)
	special=bool(state.get("manual",false))
	tilt=clampf(float(state.get("tilt",1.24 if room.s.blinds else -.055)),-1.31,1.31)
	room.poses.blinds=amount
	room.goals.blinds=amount
	apply(amount)
	set_physics_process(false)

func openness() -> float:
	return lerpf(1.,.48,amount*pow(absf(sin(tilt)),.82))

func apply(f:float) -> void:
	if not blades:return
	amount=clampf(f,0,1)
	if not special:tilt=lerpf(-.055,1.24,amount)
	var drop:=lerpf(.285,1.735,amount)
	var rotation_:=Basis(Vector3.BACK,tilt)
	var below:=TOP-drop
	for i in COUNT:
		var y:=TOP-(i+.5)*drop/COUNT
		blades.set_instance_transform(i,Transform3D(rotation_,CENTER+Vector3.UP*y))
		for k in 3:
			var z:float=[-1.25,.018,1.10][k]
			links.set_instance_transform(i*3+k,Transform3D(rotation_,Vector3(CENTER.x,y-.004,z)))
	rail.position=CENTER+Vector3.UP*below
	for k in 3:
		for s in 2:
			var side:=2.*s-1.
			var extent:=.037*cos(tilt)
			var height:=drop+side*.037*sin(tilt)
			tapes.set_instance_transform(k*2+s,Transform3D(Basis.from_scale(Vector3(1,height,1)),Vector3(CENTER.x+extent*side,TOP-height*.5,[-1.25,.018,1.10][k])))
	if first or not is_equal_approx(tilt,last_tilt) or grabbed:
		var straight:=1.160
		var arc:=PI*.012
		var loop:=straight*2.+arc*2.
		var phase:=fposmod(amount*.49+tilt*.057,loop)
		for j in bead.instance_count:
			var t:=fposmod(phase+loop*j/bead.instance_count,loop)
			var y:=2.59-t
			var z:float=CHAIN_Z-.012
			if t>=straight and t<straight+arc:
				var a:float=(t-straight)/.012
				y=2.59-straight-.012*sin(a)
				z=CHAIN_Z-.012*cos(a)
			elif t>=straight+arc and t<2.*straight+arc:
				y=2.59-straight+(t-straight-arc)
				z=CHAIN_Z+.012
			elif t>=2.*straight+arc:
				var a:float=(t-2.*straight-arc)/.012
				y=2.59+.012*sin(a)
				z=CHAIN_Z+.012*cos(a)
			bead.set_instance_transform(j,Transform3D(Basis.IDENTITY,Vector3(-2.842,y,z)))
		first=false
	last_tilt=tilt

func preset() -> void:
	special=false
	state.manual=false
	state.lift=float(room.s.blinds)

func remember() -> void:
	state.lift=amount
	state.tilt=tilt
	state.manual=special

func release() -> void:
	if not grabbed:return
	grabbed=false
	remember()
	room.reflection_due=.46
	room.save_game()

func input(e:InputEvent) -> bool:
	var near:bool=room.action_id in ["blind_chain","blinds"]
	if near and e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		special=true
		tilt=clampf(tilt+(.13 if e.button_index==MOUSE_BUTTON_WHEEL_UP else -.13),-1.31,1.31)
		apply(amount)
		wand.rotation.y=tilt*3.9
		room.update_fills()
		room.sfx("dial",handle.global_position,-20.)
		remember()
		room.reflection_due=.5
		room.save_game()
		return true
	if e is InputEventMouseMotion and grabbed:
		var delta:float=e.relative.y*.0031
		if absf(delta)>.0001:
			if pull<.001:room.sfx("blinds",handle.global_position,-18.)
			pull+=absf(delta)
			special=true
			amount=clampf(amount+delta,0,1)
			room.poses.blinds=amount
			room.goals.blinds=amount
			room.s.blinds=amount>.50
			apply(amount)
			room.update_fills()
		return true
	var mouse:bool=e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT
	var grip:bool=e is InputEventKey and e.physical_keycode==KEY_G and not e.echo
	if mouse or grip:
		if e.pressed and near:
			grabbed=true
			pull=0.
			return true
		if not e.pressed and grabbed:release();return true
	return false
