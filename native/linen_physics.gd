extends Node
## A small position-based cloth cage skins the imported high-resolution duvet,
## piping, turn-down and wool throw. The solver sleeps when the cloth settles.
const GRID_FILE="res://assets/duvet_cage.json"
const STEP:=1.0/60.0
var room
var rig:Skeleton3D
var cols:int
var rows:int
var bones:=PackedInt32Array()
var loose:=PackedVector3Array()
var made:=PackedVector3Array()
var rest:=PackedVector3Array()
var points:=PackedVector3Array()
var last:=PackedVector3Array()
var crease:=PackedVector3Array()
var edge_a:=PackedInt32Array()
var edge_b:=PackedInt32Array()
var compliance:=PackedFloat32Array()
var lengths:=PackedFloat32Array()
var multiplier:=PackedFloat32Array()
var inv_mass:=PackedFloat32Array()
var grabbed:=-1
var target:=Vector3.ZERO
var origin:=Vector3.ZERO
var settled:=true
var elapsed:=0.
var current_pose:=-1.
var ready_rig:=false
var max_stretch:=0.

func setup(game) -> void:
	room=game
	for skeleton in room.room_model.find_children("*","Skeleton3D",true,false):
		if skeleton.find_bone("Linen_00")!=-1:
			rig=skeleton
			break
	if not rig:return
	var raw=JSON.parse_string(FileAccess.get_file_as_string(GRID_FILE))
	if not raw is Dictionary:return
	cols=raw.columns
	rows=raw.rows
	for i in raw.loose.size():
		var joint:=rig.find_bone("Linen_%02d"%i)
		if joint<0:return
		bones.append(joint)
		loose.append(room.vec(raw.loose[i]))
		made.append(room.vec(raw.made[i]))
		inv_mass.append(.60 if i<cols else 1.)
	for v in rows:
		for u in cols:
			var a:=v*cols+u
			for entry in [[1,0,.000013],[0,1,.000013],[1,1,.000095],[-1,1,.000095],[2,0,.0013],[0,2,.0013]]:
				var x:int=u+entry[0]
				var z:int=v+entry[1]
				if x>=0 and x<cols and z<rows:
					edge_a.append(a)
					edge_b.append(z*cols+x)
					compliance.append(entry[2])
	multiplier.resize(edge_a.size())
	lengths.resize(edge_a.size())
	ready_rig=true
	reset(false)
	var offsets:Variant=room.s.get("cloth",[])
	if offsets is Array and offsets.size()==bones.size():
		for i in bones.size():
			if offsets[i] is Vector3 and offsets[i].is_finite():
				crease[i]=offsets[i].limit_length(.53)
				points[i]=rest[i]+crease[i]
		last=points.duplicate()
		apply_joints()
	set_physics_process(false)

func sync_rest() -> void:
	current_pose=room.poses.bed
	rest.resize(loose.size())
	for i in loose.size():rest[i]=loose[i].lerp(made[i],current_pose)
	for i in edge_a.size():lengths[i]=rest[edge_a[i]].distance_to(rest[edge_b[i]])

func reset(clear_save:=true) -> void:
	if not ready_rig:return
	grabbed=-1
	sync_rest()
	points=rest.duplicate()
	last=rest.duplicate()
	crease.resize(rest.size())
	crease.fill(Vector3.ZERO)
	apply_joints()
	settled=true
	elapsed=0
	set_physics_process(false)
	if clear_save:room.s.cloth=[]

func pinch() -> bool:
	if not ready_rig or room.in_transition or room.mode!="play" or room.props.held or room.action_id!="bed":return false
	if absf(room.poses.bed-room.goals.bed)>.015:return false
	if not is_equal_approx(current_pose,room.poses.bed):reset(false)
	var eye:Vector3=room.camera.global_position
	var direction:Vector3=-room.camera.global_basis.z
	var best:=.26
	var chosen:=-1
	for i in points.size():
		var p:=rig.to_global(points[i])
		var distance:float=(p-eye).dot(direction)
		if distance<.10 or distance>2.5:continue
		var off:=p.distance_to(eye+direction*distance)
		if off<best:
			chosen=i
			best=off
	if chosen<0:return false
	grabbed=chosen
	target=points[chosen]
	origin=target
	elapsed=0
	settled=false
	set_physics_process(true)
	room.sfx("linen",rig.to_global(target))
	return true

func drag(delta:Vector2) -> void:
	if grabbed<0:return
	var distance:float=room.camera.global_position.distance_to(rig.to_global(points[grabbed]))
	var height:float=maxf(1.,room.get_viewport().get_visible_rect().size.y)
	var metres:=2.*distance*tan(deg_to_rad(room.camera.fov*.5))/height
	var offset:Vector3=(room.camera.global_basis.x*delta.x-room.camera.global_basis.y*delta.y)*metres*1.55
	target+=rig.global_basis.inverse()*offset
	bound_target()

func depth(direction:float) -> void:
	if grabbed<0:return
	target-=rig.global_basis.inverse()*room.camera.global_basis.z*direction*.065
	bound_target()

func bound_target() -> void:
	target=origin+(target-origin).limit_length(.68)
	target=target.clamp(Vector3(-2.35,.25,-2.55),Vector3(.25,1.48,-.17))
	target.y=maxf(target.y,mattress(target))

func release() -> void:
	if grabbed<0:return
	for i in points.size():
		var disp:=points[i]-rest[i]
		crease[i]=Vector3(disp.x*.81,disp.y*.31,disp.z*.81).limit_length(.48)
	grabbed=-1
	elapsed=0
	room.sfx("linen",rig.to_global(target))
	save_offsets()

func save_offsets() -> void:
	var result:Array=[]
	for i in points.size():result.append((points[i]-rest[i]).snapped(Vector3.ONE*.001))
	room.s.cloth=result
	room.save_game()

func mattress(p:Vector3) -> float:
	var side:=absf(p.x+1.07)-.961
	var end:=maxf(p.z+.43,-2.63-p.z)
	var edge:=maxf(side,end)
	return .657-.37*smoothstep(-.008,.115,edge)

func _physics_process(delta:float) -> void:
	if not ready_rig or settled:return
	elapsed+=delta
	var dt:=minf(delta,STEP*1.45)
	var max_v:=0.
	for i in points.size():
		var old:=points[i]
		var v:Vector3=(old-last[i])*.955
		last[i]=old
		var goal:Vector3=rest[i]+crease[i]
		var follow:=7.5 if grabbed>=0 else 13.
		# Rest already contains gravity from the offline cloth solve. Only the
		# newly lifted fabric has gravitational potential to dissipate.
		var fall:=minf(9.81,maxf(0.,old.y-goal.y)*31.)
		var displacement:=v+((goal-old)*follow+Vector3.DOWN*fall)*dt*dt
		points[i]+=displacement
	multiplier.fill(0)
	max_stretch=0
	for iteration in 5:
		if grabbed>=0:points[grabbed]=points[grabbed].lerp(target,.76)
		for e in edge_a.size():
			var a:=edge_a[e]
			var b:=edge_b[e]
			var span:=points[b]-points[a]
			var len:=span.length()
			if len<.0001:continue
			var wa:=.032 if a==grabbed else inv_mass[a]
			var wb:=.032 if b==grabbed else inv_mass[b]
			var alpha:=compliance[e]/(dt*dt)
			var impulse:=(-(len-lengths[e])-alpha*multiplier[e])/(wa+wb+alpha)
			multiplier[e]+=impulse
			var step:=span*(impulse/len)
			points[a]-=step*wa
			points[b]+=step*wb
			if iteration==4:max_stretch=maxf(max_stretch,absf(len-lengths[e]))
		for i in points.size():
			var p:=points[i]
			var surface:=mattress(p)+.003
			var rest_support:=mattress(rest[i])
			if rest[i].y<rest_support:surface-=rest_support-rest[i].y
			surface=maxf(surface,rest[i].y-.034)
			if p.y<surface:
				p.y=surface
				p.x=lerpf(p.x,last[i].x,.20)
				p.z=lerpf(p.z,last[i].z,.20)
			points[i]=p
	for i in points.size():max_v=maxf(max_v,last[i].distance_squared_to(points[i]))
	apply_joints()
	if grabbed<0 and (elapsed>3.2 or (elapsed>.45 and max_v<.0000013)):
		settled=true
		set_physics_process(false)
		save_offsets()

func surface_normal(p:PackedVector3Array,i:int) -> Vector3:
	var x:=i%cols
	var z:=i/cols
	var across:=p[z*cols+mini(cols-1,x+1)]-p[z*cols+maxi(0,x-1)]
	var down:=p[mini(rows-1,z+1)*cols+x]-p[maxi(0,z-1)*cols+x]
	return down.cross(across).normalized()

func apply_joints() -> void:
	for i in bones.size():
		rig.set_bone_pose_position(bones[i],loose[i]+points[i]-rest[i])
		var a:=surface_normal(rest,i)
		var b:=surface_normal(points,i)
		if a.length_squared()>.90 and b.length_squared()>.90:
			var q:=Quaternion(a,b)
			rig.set_bone_pose_rotation(bones[i],Quaternion.IDENTITY.slerp(q,.64))
