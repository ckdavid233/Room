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
var cells:=PackedInt32Array()
var cell_axes:=PackedVector3Array()
var cell_floors:=PackedFloat32Array()
var grabbed:=-1
var target:=Vector3.ZERO
var origin:=Vector3.ZERO
var settled:=true
var elapsed:=0.
var current_pose:=-1.
var ready_rig:=false
var max_stretch:=0.
var alignment:=0
var align_side:=-1
var align_hint_ready:=false
var making:=false
var make_offsets:=PackedVector3Array()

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
	for v in rows-1:
		for u in cols-1:
			var a:=v*cols+u
			cells.append_array(PackedInt32Array([a,a+1,a+cols,a+cols,a+1,a+cols+1]))
	cell_axes.resize(cells.size()/3)
	cell_floors.resize(cells.size()/3)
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
	alignment=0 if room.s.made else clampi(room.s.linen_alignment,0,2)
	for side in 2:
		if (alignment&(1<<side))!=0:soften_corner(side,true)
	if alignment!=0:
		last=points.duplicate()
		apply_joints()
	set_physics_process(false)

func sync_rest() -> void:
	current_pose=room.poses.bed
	rest.resize(loose.size())
	for i in loose.size():rest[i]=loose[i].lerp(made[i],current_pose)
	for i in edge_a.size():lengths[i]=rest[edge_a[i]].distance_to(rest[edge_b[i]])
	for i in cell_axes.size():
		var j:=i*3
		var a:=rest[cells[j]]
		var cross:=(rest[cells[j+1]]-a).cross(rest[cells[j+2]]-a)
		cell_axes[i]=cross.normalized()
		cell_floors[i]=cross.length()*.14

func reset(clear_save:=true) -> void:
	if not ready_rig:return
	grabbed=-1
	align_side=-1
	align_hint_ready=false
	making=false
	make_offsets.clear()
	sync_rest()
	points=rest.duplicate()
	last=rest.duplicate()
	crease.resize(rest.size())
	crease.fill(Vector3.ZERO)
	apply_joints()
	settled=true
	elapsed=0
	set_physics_process(false)
	if clear_save:
		room.s.cloth=[]
		room.s.linen_alignment=0
		alignment=0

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
	align_side=corner_side(chosen) if not room.s.made else -1
	align_hint_ready=false
	if align_side>=0:
		if (alignment&(1<<align_side))!=0:
			room.hud.tell("这一角已经对齐。")
		else:
			room.hud.tell("抓住被角往床头拉，到位后松手。")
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

# Just the outer particles of the head hem participate in optional making.
func corner_side(index:int) -> int:
	if index<0 or index>=2*cols:return -1
	var column:=index%cols
	if column<=1:return 0
	if column>=cols-2:return 1
	return -1

func near_alignment() -> bool:
	if align_side<0 or grabbed<0:return false
	var end:=made[grabbed]
	var direction:=end-origin
	direction.y=0.
	var gap:=direction.length()
	# The other half can move the current corner closer before it is gripped.
	# Measure from the actual pickup point, with a short deliberate correction.
	if gap<.02:
		direction=end-loose[grabbed]
		direction.y=0.
	if direction.length_squared()<.00006:return false
	var travel:=target-origin
	travel.y=0.
	var remainder:=end-target
	remainder.y=0.
	var followed:=target-points[grabbed]
	followed.y=0.
	return travel.dot(direction.normalized())>=clampf(gap*.54,.013,.048) and remainder.length()<clampf(gap*.66,.034,.076) and followed.length()<.085

func soften_corner(side:int, restore_points:=false) -> void:
	for i in points.size():
		var column:=i%cols
		var row:=i/cols
		var across:=column if side==0 else cols-1-column
		if row>2 or across>2:continue
		var blend:=pow(1.0-float(row)/3.0,2)*pow(1.0-float(across)/3.0,2)
		crease[i]=(made[i]-rest[i])*blend
		if restore_points:points[i]=rest[i]+crease[i]

func begin_making() -> void:
	make_offsets.resize(points.size())
	for i in points.size():make_offsets[i]=points[i]-rest[i]
	making=true
	room.s.made=true
	room.s.linen_alignment=0
	alignment=0
	room.s.cloth=[]
	room.goals.bed=1.0
	room.cushion.rest_on_bed()
	room.refresh_audio()
	room.update_fills()
	room.hud.tell("两边都拉齐了，被面正在落平。")
	room.save_game()

func follow_making() -> void:
	var pose:float=room.poses.bed
	var blend:=smoothstep(0.,1.,pose)
	current_pose=pose
	for i in points.size():
		rest[i]=loose[i].lerp(made[i],blend)
		points[i]=rest[i]+make_offsets[i]*(1.0-blend)
	apply_joints()
	if pose>=1.0:
		reset(false)
		room.hud.tell("铺平了。")

func release(allow_alignment:=true) -> void:
	if grabbed<0:return
	var side:=align_side
	var aligned:=allow_alignment and near_alignment()
	var moved_corner:=target.distance_to(origin)>.073
	for i in points.size():
		var disp:=points[i]-rest[i]
		crease[i]=Vector3(disp.x*.81,disp.y*.31,disp.z*.81).limit_length(.48)
	grabbed=-1
	align_side=-1
	align_hint_ready=false
	elapsed=0
	room.sfx("linen",rig.to_global(target))
	if aligned:
		alignment|=1<<side
		room.s.linen_alignment=alignment
		if alignment==3:
			begin_making()
			return
		soften_corner(side)
		room.hud.tell("这一角对齐了，再拉床头另一侧。")
	elif side>=0 and allow_alignment:
		if moved_corner and (alignment&(1<<side))!=0:
			alignment&=~(1<<side)
			room.s.linen_alignment=alignment
			room.hud.tell("这一角松开了，可以重新拉齐。")
		elif (alignment&(1<<side))==0:
			room.hud.tell("还差一点，向床头拉，等提示后再松手。")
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

# A distance-only cage can compress a cell through itself when the picked
# corner moves nearly parallel to the mattress. The duvet, piping and throw
# then shear in opposite directions around the crease. Preserve a little of
# the authored signed area, leaving room for folds and compressible cloth.
func prevent_inverted_cells() -> void:
	for i in cell_axes.size():
		if cell_floors[i]<.00001:continue
		var j:=i*3
		var a:=cells[j]
		var b:=cells[j+1]
		var c:=cells[j+2]
		var n:=cell_axes[i]
		var ab:=points[b]-points[a]
		var ac:=points[c]-points[a]
		var missing:=cell_floors[i]-n.dot(ab.cross(ac))
		if missing<=0.:continue
		var gb:=ac.cross(n)
		var gc:=n.cross(ab)
		var ga:=-gb-gc
		var wa:=.032 if a==grabbed else inv_mass[a]
		var wb:=.032 if b==grabbed else inv_mass[b]
		var wc:=.032 if c==grabbed else inv_mass[c]
		var correction:=missing/maxf(.000001,wa*ga.length_squared()+wb*gb.length_squared()+wc*gc.length_squared())
		points[a]+=(ga*(correction*wa)).limit_length(.06)
		points[b]+=(gb*(correction*wb)).limit_length(.06)
		points[c]+=(gc*(correction*wc)).limit_length(.06)

func inverted_cells() -> int:
	var count:=0
	for i in cell_axes.size():
		if cell_floors[i]<.00001:continue
		var j:=i*3
		var a:=points[cells[j]]
		if cell_axes[i].dot((points[cells[j+1]]-a).cross(points[cells[j+2]]-a))<0.:
			count+=1
	return count

func _physics_process(delta:float) -> void:
	if making:
		follow_making()
		return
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
		prevent_inverted_cells()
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
	if align_side>=0 and (alignment&(1<<align_side))==0 and not align_hint_ready and near_alignment():
		align_hint_ready=true
		room.hud.tell("被角到位，松手。")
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
