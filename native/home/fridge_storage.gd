extends Node
## A single independent carton. Its physical pose is saved by RoomProps; a
## checkpoint taken mid-carry falls back to the last safe supporting surface.
const TITLE:="冷藏牛奶"
const RACK_Y:=1.46
const RACK_TOP:=RACK_Y+.033*.5
const SIZE:=Vector3(.076,.164,.075)
const DOCK:=Vector3(9.168,RACK_TOP+SIZE.y*.5+.002,-4.987)
var home
var room
var milk:RigidBody3D
var rest_pose:=Transform3D(Basis.IDENTITY,DOCK)

func setup(h) -> void:
	home=h
	room=home.room
	var shape:=BoxShape3D.new()
	shape.size=SIZE
	milk=room.props.body(TITLE,.50,DOCK,shape,room.s.props)
	if not room.s.props.has(TITLE):
		milk.rotation=Vector3.ZERO
	rest_pose=milk.global_transform
	milk.set_meta("action","home_cold_milk")
	# The right-front panel is the visible grasp, not the carton centre.
	milk.set_meta("grip_point",Vector3(SIZE.x*.5,-.017,.021))
	milk.set_meta("grip_close",.86)
	milk.set_meta("carton_grip",true)
	milk.set_meta("impact_sound","paper")
	var cream:Material=room.props.material("e6dfca",.80)
	var ink:Material=room.props.material("52695a",.83)
	var seam:Material=room.props.material("c7c1ac",.88)
	var cap_color:Material=room.props.material("ece7d8",.64)
	part(Vector3(.073,.124,.072),Vector3(0.,-.020,0.),cream)
	part(Vector3(.074,.028,.073),Vector3(0.,-.044,0.),ink)
	part(Vector3(.074,.005,.073),Vector3(0.,-.076,0.),seam)
	for side in [-1.,1.]:
		var slope:=part(Vector3(.071,.0035,.045),Vector3(0.,.047,.017*side),cream)
		slope.rotation.x=.54*side
		part(Vector3(.003,.019,.068),Vector3(.035*side,.045,0.),seam)
	part(Vector3(.069,.010,.005),Vector3(0.,.064,0.),cream)
	var cap:=room.props.cylinder(.011,.011,.008) as CylinderMesh
	cap.radial_segments=16
	room.props.visual(milk,cap,cap_color,Vector3(.016,.069,.013))
	label("鲜牛奶",Vector3(0.,-.011,.0378),.0012,"3b5145")
	label("鲜乳  500mL",Vector3(0.,-.047,.0379),.00066,"e8e1c8")

func part(size_:Vector3,at:Vector3,mat:Material) -> MeshInstance3D:
	return room.props.visual(milk,room.props.box_model(size_),mat,at)

func label(words:String,at:Vector3,scale_:float,color:String) -> void:
	var face:=Label3D.new()
	face.text=words
	face.font_size=24
	face.pixel_size=scale_
	face.modulate=Color(color)
	face.outline_size=0
	face.shaded=true
	milk.add_child(face)
	face.position=at

func in_cabinet() -> bool:
	var p:=milk.global_position
	return p.x>8.651 and p.x<9.34 and p.z< -4.84 and p.z> -5.48 and p.y<2.22

func prompt() -> String:
	if in_cabinet() and home.frac.fridge<.75:return "先打开冰箱门"
	return "E  拿起冷藏牛奶"

func take() -> void:
	if in_cabinet() and home.frac.fridge<.75:
		room.hud.tell("先打开冰箱门。")
		return
	if not room.props.held and milk.global_position.distance_to(room.camera.global_position)<1.35:
		if supported():rest_pose=milk.global_transform
		room.props.take(milk)
		room.sfx("paper",milk.global_position,-23.)
		room.hud.tell("对准冰箱上层搁板按 F 放回；也可先放到料理台。")

func return_held() -> bool:
	if room.props.held!=milk:return false
	var hit:Dictionary=room.props.hand_ray(room.camera,1.55)
	if hit.is_empty():return false
	var hit_body:StaticBody3D=hit.get("collider") as StaticBody3D
	if not is_instance_valid(hit_body) or not hit_body.has_meta("fridge_shelf"):return false
	if not is_equal_approx(float(hit_body.get_meta("fridge_shelf")),RACK_Y) or hit.normal.y<.85:
		room.hud.tell("对准鸡蛋上方那层搁板的右侧空位。")
		return true
	if home.frac.fridge<.75:
		room.hud.tell("打开冰箱门，再把牛奶放回搁板。")
		return true
	var pose:=Transform3D(Basis.IDENTITY,DOCK)
	var query:=PhysicsShapeQueryParameters3D.new()
	query.shape=milk.get_child(0).shape
	query.transform=pose
	query.exclude=[milk.get_rid(),room.player.get_rid()]
	if not milk.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():
		room.hud.tell("搁板上的空位被挡住了。")
		return true
	room.props.put_down(milk,pose)
	rest_pose=pose
	room.sfx("paper",milk.global_position,-20.)
	room.hud.tell("冷藏牛奶已经放回上层搁板。")
	room.save_game()
	return true

func supported() -> bool:
	return milk.sleeping or (milk.get_contact_count()>0 and milk.linear_velocity.length_squared()<.018)

func remember_placed(placed:RigidBody3D) -> void:
	# Generic F commits a supported pose before the next physics tick.
	# Remember that explicit placement immediately, even if contacts lag.
	if placed==milk:rest_pose=milk.global_transform

func persist_carry(snapshot:Dictionary) -> void:
	if not is_instance_valid(milk):return
	if room.props.held!=milk and supported():rest_pose=milk.global_transform
	snapshot[TITLE]=[rest_pose.origin,rest_pose.basis.get_euler()]
