extends Node3D

var loose: Dictionary = {}
var held: RigidBody3D
var player: CharacterBody3D
signal impact(kind:String,at:Vector3,speed:float)
var speeds:Dictionary={}
var last_impact:Dictionary={}
var distance:=.76
var orienting:=false
var aim_rotation:=Quaternion.IDENTITY
var keep_rotation:=false
# Reused to avoid allocating the query each grabbed frame.
var carry_query:=PhysicsShapeQueryParameters3D.new()

func material(color: String, roughness: float = 0.6, metallic: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color)
	m.roughness = roughness
	m.metallic = metallic
	return m

func visual(parent: Node3D, model: Mesh, mat: Material, at: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = model
	node.material_override = mat
	parent.add_child(node)
	node.position = at
	return node

func ring_profile(profile: PackedVector2Array, divisions: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in range(profile.size()-1):
		for i in divisions:
			for corner in [[0,0],[1,1],[1,0],[0,0],[0,1],[1,1]]:
				var p := profile[j + int(corner[1])]
				var angle := TAU * (i+int(corner[0]))/divisions
				st.add_vertex(Vector3(p.x*cos(angle),p.y,p.x*sin(angle)))
	st.generate_normals()
	st.index()
	return st.commit()

func box_model(size_: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size_
	return mesh

func cylinder(top: float, bottom: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 48
	return mesh

func collision(parent: CollisionObject3D, shape: Shape3D, offset := Vector3.ZERO) -> void:
	var node := CollisionShape3D.new()
	node.shape = shape
	node.position = offset
	parent.add_child(node)

func body(title: String, mass_: float, at: Vector3, shape: Shape3D, saved: Dictionary) -> RigidBody3D:
	var b := RigidBody3D.new()
	b.name = title
	b.mass = mass_
	b.continuous_cd = true
	b.contact_monitor=true
	b.max_contacts_reported=3
	b.linear_damp = 0.22
	b.angular_damp = 0.65
	add_child(b)
	b.position = at
	collision(b,shape)
	var pose = saved.get(title,[])
	if pose is Array and pose.size()==2 and pose[0] is Vector3 and pose[1] is Vector3:
		var p:Vector3 = pose[0]
		if p.is_finite() and preload("res://home/floorplan.gd").contains(p,.045) and p.y>0 and p.y<2.9:
			b.position = p
			b.rotation = pose[1]
	b.set_meta("action","prop")
	loose[title] = b
	b.body_entered.connect(func(_other):
		var now:=Time.get_ticks_msec()
		var speed:float=speeds.get(title,0.)
		if b!=held and speed>.49 and now-int(last_impact.get(title,-500))>165:
			last_impact[title]=now
			impact.emit(b.get_meta("impact_sound",{"黄铜镇纸":"brass_hit","靛蓝速写本":"book_hit"}.get(title,"ceramic")),b.global_position,speed))
	return b

func _physics_process(_delta:float) -> void:
	for title in loose:
		var b:RigidBody3D=loose[title]
		speeds[title]=0.0 if b.sleeping else b.linear_velocity.length()

func setup(saved: Dictionary, person: CharacterBody3D) -> void:
	player = person
	var walnut := material("6d4633")
	var brass := material("c39558",.25,.87)
	var woodtop := material("a7754d",.46)
	var center := Vector3(-2.15,0,1.42)
	var table := StaticBody3D.new()
	add_child(table)
	table.position = center
	visual(table,cylinder(.375,.36,.043),woodtop,Vector3.UP*.504)
	var surface := CylinderShape3D.new()
	surface.radius=.369
	surface.height=.045
	collision(table,surface,Vector3.UP*.505)
	for i in 3:
		var dir := Vector3(cos(i*TAU/3),0,sin(i*TAU/3))
		var leg := visual(table,cylinder(.026,.019,.5),walnut,dir*.235+Vector3.UP*.248)
		leg.rotation = Vector3(dir.z*.13,0,-dir.x*.13)
		var leg_shape := CapsuleShape3D.new()
		leg_shape.radius=.026
		leg_shape.height=.49
		collision(table,leg_shape,leg.position)
	var cup_shape:=CylinderShape3D.new()
	cup_shape.height=.122
	cup_shape.radius=.058
	var mug:=body("青釉杯",.27,center+Vector3(-.13,.59,-.04),cup_shape,saved)
	var glaze:=material("839d90",.24)
	glaze.cull_mode=BaseMaterial3D.CULL_DISABLED
	visual(mug,ring_profile(PackedVector2Array([Vector2(0,-.06),Vector2(.044,-.06),Vector2(.050,-.046),Vector2(.057,.052),Vector2(.055,.061),Vector2(.05,.058),Vector2(.041,-.043),Vector2(0,-.044)]),48),glaze,Vector3.ZERO)
	var handle:=TorusMesh.new()
	handle.inner_radius=.024
	handle.outer_radius=.039
	var h:=visual(mug,handle,glaze,Vector3(.054,0,0))
	h.rotation.x=PI/2
	# Two rounded pieces approximate the visible handle without filling the finger hole.
	for y:float in [-.018,.018]:
		var knuckle:=SphereShape3D.new()
		knuckle.radius=.019
		collision(mug,knuckle,Vector3(.075,y,0.))
	# Centre of the torus cross-section at the outer edge of the handle.
	mug.set_meta("grip_point",Vector3(.0855,0.,0.))
	mug.set_meta("grip_close",.94)
	mug.set_meta("mug_handle",true)
	var book_shape:=BoxShape3D.new()
	book_shape.size=Vector3(.167,.033,.235)
	var book:=body("靛蓝速写本",.32,center+Vector3(.11,.548,.055),book_shape,saved)
	book.set_meta("grip_point",Vector3(.080,0.,.065))
	book.set_meta("grip_close",.60)
	visual(book,box_model(Vector3(.163,.026,.23)),material("e0d6bb"),Vector3.ZERO)
	var cloth:=material("283c4a",.94)
	for side in [-1,1]:
		visual(book,box_model(Vector3(.17,.004,.236)),cloth,Vector3.UP*.015*side)
	for i in 4:
		visual(book,box_model(Vector3(.002,.001,.032+.01*i)),brass,Vector3(-.043+.01*i,.0175,-.043))
	var ballshape:=SphereShape3D.new()
	ballshape.radius=.044
	var weight:=body("黄铜镇纸",.21,center+Vector3(-.02,.575,-.19),ballshape,saved)
	var orb:=SphereMesh.new()
	orb.radius=.044
	orb.height=.088
	visual(weight,orb,brass,Vector3.ZERO)

func take(b:RigidBody3D) -> void:
	release()
	held=b
	distance=.65
	orienting=false
	keep_rotation=false
	aim_rotation=b.global_basis.get_rotation_quaternion()
	held.gravity_scale=0
	held.sleeping=false
	held.add_collision_exception_with(player)

func release() -> void:
	if is_instance_valid(held):
		held.gravity_scale=1
		held.remove_collision_exception_with(player)
		held=null
		orienting=false
		keep_rotation=false

func put_down(b:RigidBody3D,pose:Transform3D) -> void:
	release()
	b.linear_velocity=Vector3.ZERO
	b.angular_velocity=Vector3.ZERO
	b.global_transform=pose
	# Jolt may still be synchronizing the previous hand pose when F is
	# handled between physics ticks. Commit the placement on both sides.
	PhysicsServer3D.body_set_state(b.get_rid(),PhysicsServer3D.BODY_STATE_TRANSFORM,pose)
	PhysicsServer3D.body_set_state(b.get_rid(),PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY,Vector3.ZERO)
	PhysicsServer3D.body_set_state(b.get_rid(),PhysicsServer3D.BODY_STATE_ANGULAR_VELOCITY,Vector3.ZERO)
	b.reset_physics_interpolation()
	b.sleeping=false

func rotate_hand(delta:Vector2,camera:Camera3D) -> void:
	if not held:return
	if not keep_rotation:aim_rotation=held.global_basis.get_rotation_quaternion()
	keep_rotation=true
	var horizontal:=Quaternion(camera.global_basis.y,-delta.x*.008)
	var vertical:=Quaternion(camera.global_basis.x,-delta.y*.008)
	aim_rotation=(horizontal*vertical*aim_rotation).normalized()

func hand_ray(camera:Camera3D,reach:float,view_offset:=Vector3.ZERO) -> Dictionary:
	var q:=PhysicsRayQueryParameters3D.create(camera.global_position,camera.global_position-camera.global_basis.z*reach+view_offset)
	q.exclude=[held.get_rid(),player.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q)

func world_clearance(at:Transform3D) -> bool:
	var space:=get_world_3d().direct_space_state
	carry_query.exclude=[held.get_rid(),player.get_rid()]
	carry_query.collision_mask=held.collision_mask
	carry_query.margin=.001
	for node in held.get_children():
		if node is not CollisionShape3D or node.disabled or node.shape==null:continue
		carry_query.shape=node.shape
		carry_query.transform=at*node.transform
		if not space.intersect_shape(carry_query,1).is_empty():return false
	return true

func sweep_fraction(from:Transform3D,motion:Vector3) -> float:
	if motion.length_squared()<.0000005:return 1.
	var space:=get_world_3d().direct_space_state
	var fraction:=1.0
	carry_query.exclude=[held.get_rid(),player.get_rid()]
	carry_query.collision_mask=held.collision_mask
	carry_query.margin=.002
	carry_query.motion=motion
	for node in held.get_children():
		if node is not CollisionShape3D or node.disabled or node.shape==null:continue
		carry_query.shape=node.shape
		carry_query.transform=from*node.transform
		var travel:=space.cast_motion(carry_query)
		if travel.size()==2:fraction=minf(fraction,travel[0])
	carry_query.motion=Vector3.ZERO
	return fraction

func support_width(shape:Shape3D) -> Vector2:
	if shape is CylinderShape3D or shape is SphereShape3D:return Vector2.ONE*maxf(.008,shape.radius*.38)
	if shape is BoxShape3D:return Vector2(shape.size.x,shape.size.z)*.21
	if shape is ConvexPolygonShape3D:
		var ext:=Vector2.ZERO
		for pt:Vector3 in shape.points:ext=ext.max(Vector2(absf(pt.x),absf(pt.z)))
		return ext*.36
	return Vector2(.02,.02)

func stable_support(point:Vector3,basis:Basis,width:Vector2) -> bool:
	var rays:=get_world_3d().direct_space_state
	var valid:=0
	for local:Vector3 in [Vector3(width.x,0.,0.),Vector3(-width.x,0.,0.),Vector3(0.,0.,width.y),Vector3(0.,0.,-width.y)]:
		var s:=point+basis*local
		var ray:=PhysicsRayQueryParameters3D.create(s+Vector3.UP*.034,s-Vector3.UP*.035,held.collision_mask,[held.get_rid(),player.get_rid()])
		var hit:=rays.intersect_ray(ray)
		if not hit.is_empty() and hit.normal.y>.78 and absf(hit.position.y-point.y)<.028:valid+=1
	return valid>=3

func place_on_surface(camera:Camera3D) -> bool:
	if not held:return false
	var hit:=hand_ray(camera,2.25)
	if hit.is_empty() or hit.normal.y<.80:return false
	var shape:Shape3D=held.get_child(0).shape
	var offset:float
	if shape is CylinderShape3D:offset=shape.height*.5
	elif shape is SphereShape3D:offset=shape.radius
	elif shape is ConvexPolygonShape3D:
		offset=0.
		for point:Vector3 in shape.points:offset=maxf(offset,-point.y)
	else:offset=shape.size.y*.5
	# The ceramic foot is only 1 mm above the bottom of its cylinder.
	# Leave 2 mm of clearance to the collider to avoid a visible drop on F.
	var clearance:=.002 if held.get_meta("mug_handle",false) else .008
	var pose:=Transform3D(Basis(Vector3.UP,held.rotation.y),hit.position+Vector3.UP*(offset+clearance))
	if not world_clearance(pose) or not stable_support(hit.position,pose.basis,support_width(shape)):return false
	var b:=held
	put_down(b,pose)
	return true

func follow(camera:Camera3D,delta:float) -> void:
	if held:
		var reach:=distance
		var mug:bool=held.get_meta("mug_handle",false)
		var view_offset:=Vector3.ZERO
		if held.has_meta("carry_view_offset"):
			var slip:Vector2=held.get_meta("carry_view_offset")
			view_offset=camera.global_basis.x*slip.x+Vector3.UP*slip.y
		if mug:
			# Keep the mug below the crosshair and its handle on the right;
			# use world up so a glance down does not tip the cup.
			view_offset=camera.global_basis.x*.02-Vector3.UP*.13
			if not keep_rotation:
				var right:=camera.global_basis.x
				right.y=0.
				right=right.normalized()
				var handle:=right.rotated(Vector3.UP,-.30)
				aim_rotation=Basis(handle,Vector3.UP,handle.cross(Vector3.UP)).get_rotation_quaternion()
		var obstacle:=hand_ray(camera,reach+.10,view_offset)
		if not obstacle.is_empty():
			var obstacle_depth:float=(camera.global_position-obstacle.position).dot(camera.global_basis.z)
			reach=maxf(.20,minf(reach,obstacle_depth-.11))
		var target:=camera.global_position-camera.global_basis.z*reach+view_offset
		target.y=clampf(target.y,.11,2.87)
		var barrier:=hand_ray(camera,reach,view_offset)
		if not barrier.is_empty():target=barrier.position+barrier.normal*.075
		# Slightly stiffer, time-based tracking: the item stays physical and
		# collidable, but catches up promptly after a small camera move.
		var velocity:Vector3=((target-held.global_position)*17.).limit_length(3.2)
		var eased:=held.linear_velocity.lerp(velocity,1.-exp(-32.*delta))
		# Trace the entire held object for the next tick, including the mug handle.
		# An obstruction stops motion without teleporting or releasing the prop.
		held.linear_velocity=eased*sweep_fraction(held.global_transform,eased*delta)
		if keep_rotation or mug:
			var turn:Quaternion=(aim_rotation*held.global_basis.get_rotation_quaternion().inverse()).normalized()
			if turn.w<0:turn=-turn
			var angle:=turn.get_angle()
			var spin:=turn.get_axis()*minf(angle*12.,6.) if angle>.003 else Vector3.ZERO
			var eased_spin:=held.angular_velocity.lerp(spin,1.-exp(-18.*delta))
			if eased_spin.length_squared()>.001:
				var step:=Quaternion(eased_spin.normalized(),eased_spin.length()*delta)
				var next_pose:=Transform3D(Basis(step)*held.global_basis,held.global_position)
				if not world_clearance(next_pose):eased_spin=Vector3.ZERO
			held.angular_velocity=eased_spin
		else:held.angular_velocity*=.86
		if held.position.distance_to(player.position)>2.4:
			release()

func snapshot() -> Dictionary:
	var out:={}
	for key in loose:
		var b:RigidBody3D=loose[key]
		out[key]=[b.position,b.rotation]
	return out

