extends Node
## A light feather insert follows a triangulated convex shell. The cover's
## secondary deformation is driven by contact speed, grip and compression.
const TITLE:="赤陶纹靠枕"
var room
var body:RigidBody3D
var fabric:MeshInstance3D
var indices:Dictionary={}
var layers:=PackedFloat32Array([0,0,0,0,0])
var impulse:=0.
var bounce:=0.
var compression:=0.
var load_:=-1.
var squeezing:=false
var charge:=0.
var fling:=false
var previous:=Vector3.ZERO
var home:Transform3D
var floor_contact:=false
var tension:=0.
var idle:=0.

func setup(game) -> void:
	room=game
	var original:MeshInstance3D=room.finish.part("羊毛提花靠垫")
	var spot:=Vector3(-.74,.842,-2.11)
	if original:original.hide()
	var model:Node3D=preload("res://bedding/selvedge.glb").instantiate()
	fabric=model.find_child("SelvedgeCushion",true,false)
	var cloud:=ConvexPolygonShape3D.new()
	var pts:=PackedVector3Array()
	# The lightly domed base rests on the duvet, with rounded corners and a
	# narrower piping line at mid-height. The hull is independent of UV seams.
	for j in [-1,0,1]:
		for i in 24:
			var a:=TAU*i/24.
			var x:=signf(cos(a))*pow(absf(cos(a)),.60)
			var z:=signf(sin(a))*pow(absf(sin(a)),.60)
			var scale_:=.76 if j else 1.
			pts.append(Vector3(.246*x*scale_,j*.082,.201*z*scale_))
	pts.append(Vector3.UP*.090)
	pts.append(Vector3.DOWN*.09)
	cloud.points=pts
	body=room.props.body(TITLE,.39,spot,cloud,room.s.props)
	body.set_meta("impact_sound","cushion")
	body.angular_damp=2.25
	body.linear_damp=.95
	body.physics_material_override=PhysicsMaterial.new()
	body.physics_material_override.friction=.82
	body.physics_material_override.bounce=.11
	body.add_child(model)
	home=Transform3D(Basis.from_euler(Vector3(.77,-.19,-.052)),spot)
	if not room.s.props.has(TITLE):
		body.global_transform=home
		body.linear_velocity=Vector3.ZERO
		body.sleeping=true
	for k in ["Compress","Pinch","Palm","Fold","Settle"]:indices[k]=fabric.find_blend_shape_by_name(k)
	body.body_entered.connect(hit)
	body.sleeping_state_changed.connect(wake)
	wake()

func wake() -> void:
	if body and not body.sleeping:
		idle=0.
		set_physics_process(true)

func hit(_other:Node) -> void:
	var speed:=previous.length()
	if speed>.34:
		impulse=clampf(impulse+speed*.21,.0,1.)
		bounce+=speed*1.1
	set_physics_process(true)

func release_hold() -> void:
	if squeezing and charge>.23:
		bounce-=minf(charge,1.)*3.3
		room.sfx("cushion",body.global_position,-18.)
	squeezing=false
	charge=0.
	fling=false
	tension=0.

func input(e:InputEvent) -> bool:
	if room.props.held!=body:return false
	if e is InputEventKey and e.physical_keycode==KEY_G and not e.echo:
		if e.pressed:
			squeezing=true
			set_physics_process(true)
			room.sfx("linen",body.global_position,-18.)
		else:release_hold()
		return true
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
		if e.pressed:
			fling=true
			tension=0.
			set_physics_process(true)
		elif fling:
			var power:=tension
			release_hold()
			room.props.release()
			body.linear_velocity=(-room.camera.global_basis.z*(1.08+power*2.8)+Vector3.UP*(.25+power*.28)+room.player.velocity*.34)
			body.angular_velocity=room.camera.global_basis.x*(1.3+power*2.4)+Vector3.UP*.32
			body.sleeping=false
			room.sfx("linen",body.global_position,-18.)
		return true
	return false

func rest_on_bed() -> void:
	if room.props.held==body:return
	if absf(body.global_position.x+1.07)>.99 or not (-2.63<body.global_position.z and body.global_position.z<-.46):return
	body.freeze=true
	body.global_transform=home
	PhysicsServer3D.body_set_state(body.get_rid(),PhysicsServer3D.BODY_STATE_TRANSFORM,home)
	body.linear_velocity=Vector3.ZERO
	body.angular_velocity=Vector3.ZERO
	body.freeze=false
	body.sleeping=true
	body.reset_physics_interpolation()
	impulse=.32
	set_physics_process(true)

func _physics_process(dt:float) -> void:
	if not body:return
	var held:bool=room.props.held==body
	if not held and (squeezing or fling):release_hold()
	if squeezing:charge=minf(1.,charge+dt*1.75)
	if fling:tension=minf(1.,tension+dt*1.24)
	previous=body.linear_velocity
	impulse=move_toward(impulse,0.,dt*2.45)
	var force:float=maxf(impulse,maxf(charge*.96,tension*.40))
	bounce+=(force-compression)*99.*dt
	bounce*=exp(-dt*9.4)
	compression=clampf(compression+bounce*dt,-.09,1.)
	var target:=PackedFloat32Array([maxf(0.,compression),.78 if held else 0.,charge*.90 if held else impulse*.60,.39*tension+.47*impulse,.30 if body.sleeping else .0])
	var change:=0.
	for j in 5:
		var w:=lerpf(layers[j],target[j],1.-exp(-dt*(16. if held else 9.)))
		change=maxf(change,absf(w-layers[j]))
		if absf(w-layers[j])>.00045:
			layers[j]=w
			fabric.set_blend_shape_value(indices[["Compress","Pinch","Palm","Fold","Settle"][j]],w)
	if body.sleeping and not held and change<.0005 and absf(bounce)<.01:
		idle+=dt
		if idle>.30:set_physics_process(false)
	else:idle=0.
