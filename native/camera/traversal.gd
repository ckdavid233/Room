extends RefCounted
## A normal ballistic jump plus authored, collision-checked mantles.
## Anchor metadata belongs only on real, broad, outdoor solid tops.
const JUMP_VELOCITY:=3.72
const COYOTE:=.083
const BUFFER:=.105
const MAX_RISE:=.86
const MIN_RISE:=.25
const REACH:=1.18
const ANCHOR:=&"mantle_anchor"
const LABEL:=&"mantle_label"
const SUPPORT:=[Vector2.ZERO,Vector2(.16,0.),Vector2(-.16,0.),Vector2(0.,.16),Vector2(0.,-.16)]
var room
var body:CharacterBody3D
var hint_body:StaticBody3D
var hint_due:=0.
var jump_due:=0.
var floor_grace:=0.
var requested_mantle:=false
var mantle_points:=PackedVector3Array()
var segment:=0
var elapsed:=0.
var jump_count:=0
var mantle_count:=0

func setup(game) -> void:
	room=game
	body=room.player

func can_control() -> bool:
	return room.ready_for_play and room.mode=="play" and not room.in_transition and not room.saving_photo and not room.props.held and room.linen.grabbed<0 and room.drapes.grabbed<0 and not room.shade.grabbed and not room.task_light.grab

func can_mantle() -> bool:
	return can_control() and not Input.is_physical_key_pressed(KEY_C) and (room.forest_visit.active or (room.home.courtyard and room.home.courtyard.contains(body.position)))

func queue_jump() -> void:
	if can_control() and mantle_points.is_empty() and not Input.is_physical_key_pressed(KEY_C):jump_due=BUFFER

func queue_mantle() -> bool:
	if not can_mantle() or not body.is_on_floor() or not is_instance_valid(hint_body) or not mantle_points.is_empty():return false
	requested_mantle=true
	return true

func hint() -> String:
	if not can_mantle() or not is_instance_valid(hint_body) or not mantle_points.is_empty():return ""
	return "E   攀上"+str(hint_body.get_meta(LABEL,"岩阶"))+"   /   空格  跳跃"

func mantling() -> bool:
	return not mantle_points.is_empty()

func cancel() -> void:
	hint_body=null
	jump_due=0.
	floor_grace=0.
	requested_mantle=false
	mantle_points.clear()

func trace(a:Vector3,b:Vector3) -> Dictionary:
	var query:=PhysicsRayQueryParameters3D.create(a,b,body.collision_mask,[body.get_rid()])
	return body.get_world_3d().direct_space_state.intersect_ray(query)

func detect() -> StaticBody3D:
	var eye:=body.global_position
	var forward:=Vector3.FORWARD.rotated(Vector3.UP,room.yaw)
	for height in [.30,.52]:
		var a:=eye+Vector3.UP*float(height)
		var hit:=trace(a,a+forward*REACH)
		var surface=hit.get("collider")
		if not surface is StaticBody3D or not surface.has_meta(ANCHOR):continue
		var local=surface.get_meta(ANCHOR)
		if not local is Vector3 or not local.is_finite():continue
		var destination:Vector3=surface.to_global(local)
		var off:=destination-eye
		var horizontal:=Vector3(off.x,0.,off.z)
		var needed:=horizontal.length()
		if off.y>=MIN_RISE-.04 and off.y<=MAX_RISE+.04 and needed<=1.95 and needed>=.28 and forward.dot(horizontal/needed)>.61:return surface
	return null

func refresh_hint(delta:float) -> void:
	if not can_mantle() or not body.is_on_floor() or not mantle_points.is_empty():
		hint_body=null
		hint_due=0.
		return
	hint_due-=delta
	if hint_due>0.:return
	hint_due=.105
	hint_body=detect()

func jump_y(dt:float) -> float:
	if not can_control():
		jump_due=0.
		floor_grace=0.
		return -.36 if body.is_on_floor() else maxf(-12.,body.velocity.y-9.81*dt)
	floor_grace=COYOTE if body.is_on_floor() else maxf(0.,floor_grace-dt)
	if jump_due>0.:
		jump_due=maxf(0.,jump_due-dt)
		if floor_grace>0. and not Input.is_physical_key_pressed(KEY_C) and not body.test_move(body.global_transform,Vector3.UP*.15):
			jump_due=0.
			floor_grace=0.
			jump_count+=1
			return JUMP_VELOCITY
	return -.36 if body.is_on_floor() else maxf(-12.,body.velocity.y-9.81*dt)

func clear_path(a:Vector3,b:Vector3) -> bool:
	return not body.test_move(Transform3D(body.global_basis,a),b-a)

func plan(surface:StaticBody3D) -> PackedVector3Array:
	var point:Vector3=surface.to_global(surface.get_meta(ANCHOR))
	var support_y:=point.y
	for i in SUPPORT.size():
		var sample:Vector2=SUPPORT[i]
		var aim:=point+Vector3(sample.x,0.,sample.y)
		var hit:=trace(aim+Vector3.UP*.20,aim-Vector3.UP*.27)
		if hit.is_empty() or hit.collider!=surface or Vector3(hit.normal).y<.77:return PackedVector3Array()
		if i==0:support_y=hit.position.y
		elif absf(float(hit.position.y)-support_y)>.09:return PackedVector3Array()
	var start:=body.global_position
	var rise:=support_y-start.y
	if rise<MIN_RISE or rise>MAX_RISE:return PackedVector3Array()
	var landing:=Vector3(point.x,support_y+.044,point.z)
	var raised:=Vector3(start.x,support_y+.125,start.z)
	var cross:=Vector3(point.x,raised.y,point.z)
	if not clear_path(start,raised) or not clear_path(raised,cross) or not clear_path(cross,landing):return PackedVector3Array()
	return PackedVector3Array([start,raised,cross,landing])

func advance(delta:float) -> bool:
	if requested_mantle:
		requested_mantle=false
		if can_mantle() and body.is_on_floor():
			var surface:=detect()
			if surface:
				mantle_points=plan(surface)
				if mantle_points.size()==4:
					segment=0
					elapsed=0.
					jump_due=0.
					body.velocity=Vector3.ZERO
					hint_body=null
				else:room.hud.tell("上方或落脚处不够宽。")
	if mantle_points.is_empty():return false
	if not can_mantle():
		cancel()
		return false
	var timings:=[.22,.28,.12]
	elapsed+=delta
	var portion:=clampf(elapsed/float(timings[segment]),0.,1.)
	var position:=mantle_points[segment].lerp(mantle_points[segment+1],smoothstep(0.,1.,portion))
	if body.move_and_collide(position-body.global_position):
		cancel()
		return true
	if portion>=1.:
		segment+=1
		elapsed=0.
		if segment>=3:
			mantle_points.clear()
			mantle_count+=1
	return true
