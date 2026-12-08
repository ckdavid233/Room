extends Node3D
## The wrist is positioned from a measured fingertip/contact point. The sleeve
## extends along the original forearm axis to meet a point below the camera.
const ARM:=Vector3(-.050956,-.244210,.968383)
const PINCH:=Vector3(-.047169,-.036441,-.119018)
const HOLD:=Vector3(0,-.034,-.077)
const POINT:=Vector3(-.033304,-.015680,-.165027)
const FOREARM:=.287
const UPPER_ARM:=.285
var room
var model:Node3D
var hand:MeshInstance3D
var upper:MeshInstance3D
var pinch_index:=-1
var hold_index:=-1
var point_index:=-1
var last_wrist:=Vector3.ZERO
var world_wrist:=Transform3D.IDENTITY
var grip_kind:=""
var left:=false
var contact_error:=0.0
var contact_distance:=0.0
var engaged:=false
var kind:=""
var impulse_at:=Vector3.ZERO
var impulse_time:=0.
var impulse_duration:=0.
var impulse_node:Node3D
var impulse_local:=Vector3.ZERO
var fade:=0.
var resting:=false

func setup(game) -> void:
	room=game
	model=preload("res://hands/field-hand.glb").instantiate()
	add_child(model)
	for part in model.find_children("*","MeshInstance3D",true,false):
		part.layers=1<<7
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		part.extra_cull_margin=1.35
		if part.find_blend_shape_by_name("Pinch")>=0:hand=part
		if part.name=="UpperSleeve":upper=part
	if hand:
		pinch_index=hand.find_blend_shape_by_name("Pinch")
		hold_index=hand.find_blend_shape_by_name("Hold")
		point_index=hand.find_blend_shape_by_name("Point")
	hide()

func elbow_for(shoulder:Vector3,wrist:Vector3,side:float) -> Vector3:
	var span:=wrist-shoulder
	var distance:=maxf(.10,span.length())
	var axis:=span/distance
	var arm:=UPPER_ARM
	var fore:=FOREARM
	var projection:=clampf((arm*arm-fore*fore+distance*distance)/(2.*distance),0.,arm)
	var pole:Vector3=room.camera.global_basis.x*.64*side-room.camera.global_basis.y*.89+room.camera.global_basis.z*.23
	pole=(pole-pole.dot(axis)*axis).normalized()
	return shoulder+axis*projection+pole*sqrt(maxf(0.,arm*arm-projection*projection))

func touch(at:Vector3,how:="tap",duration:=.40) -> void:
	if room.mode!="play" or room.camera.global_position.distance_to(at)>1.16:return
	impulse_node=null
	impulse_at=at
	kind=how
	impulse_time=0.
	impulse_duration=duration

func touch_node(node:Node3D,local:Vector3,how:="grip",duration:=.60) -> void:
	var point:=node.to_global(local)
	touch(point,how,duration)
	if impulse_time==0.0 and impulse_at.is_equal_approx(point):
		impulse_node=node
		impulse_local=local

func contact_basis(toward:Vector3,up:Vector3,axis:Vector3) -> Basis:
	var direction:=toward.normalized()
	if absf(direction.dot(up))>.96:
		up=room.camera.global_basis.x
	return Basis.looking_at(direction,up)*Basis(Quaternion(axis,Vector3.BACK))

func _process(delta:float) -> void:
	if not hand or not upper or not room.ready_for_play:return
	var holds_tea:bool=room.tea.drinking or room.tea.seated_cup
	var at_kettle:bool=room.mode=="tea" and (room.tea.holding or room.tea.tilt>.05)
	var at_lamp:bool=room.task_light.grab
	var at_letter:bool=room.mode=="post_insert" and room.post.insertion<.76
	var on_mirror:bool=room.mode=="mirror" and room.mirror.finger is Vector3
	var coffee=room.home.household.coffee
	var at_coffee:bool=room.mode=="play" and (coffee.pouring or coffee.pose>.11)
	var at_grinder:bool=room.mode=="play" and is_instance_valid(room.hand_grinder) and room.hand_grinder.held
	if (room.mode!="play" and not (holds_tea and room.mode=="seat") and not at_kettle and not at_lamp and not at_letter and not on_mirror and not (engaged and room.mode=="mirror")) or not bool(room.s.hand):
		hide()
		engaged=false
		impulse_duration=0
		fade=0
		return
	var aiming:=false
	var target:=Vector3.ZERO
	var pin:=0.
	var grip:=0.
	var point:=0.
	var has_mug_handle:=false
	var has_carton_grip:=false
	var carton_up:=Vector3.UP
	var side:float=-1. if at_kettle else 1.
	left=side<0.
	model.scale=Vector3(side,1,1)
	var arm_axis:=Vector3(ARM.x*side,ARM.y,ARM.z).normalized()
	var exit_point:Vector3=room.camera.to_global(Vector3(.27*side,-.37,.004))
	var shoulder:Vector3=room.camera.to_global(Vector3(.178*side,-.237,.075))
	if on_mirror:
		target=room.mirror.finger
		point=1.
		aiming=true
	elif at_grinder:
		target=room.hand_grinder.grip_world()
		shoulder=room.hand_grinder.shoulder_world()
		aiming=true
		grip=.90
	elif at_coffee:
		target=coffee.grip_world()
		aiming=true
		grip=.92
	elif at_lamp:
		target=room.task_light.last_shade
		aiming=target.distance_to(room.camera.global_position)<1.5
		grip=.72
	elif at_letter:
		target=room.post.mail.to_global(Vector3(.065,-.025,.001))
		aiming=true
		pin=1.
	elif at_kettle:
		target=room.tea.kettle.to_global(Vector3(-.117,.077,.001))
		aiming=true
		grip=1.
	elif room.shade.grabbed:
		target=room.shade.handle.global_position
		aiming=target.distance_to(room.camera.global_position)<1.27
		pin=1.
	elif room.drapes.grabbed>=0:
		target=room.drapes.grips[room.drapes.grabbed].global_position
		aiming=target.distance_to(room.camera.global_position)<1.13
		pin=1.
	elif room.linen.grabbed>=0:
		target=room.linen.rig.to_global(room.linen.points[room.linen.grabbed])
		aiming=target.distance_to(room.camera.global_position)<1.14
		pin=1.
	elif room.props.held or holds_tea:
		var item:RigidBody3D=room.tea.cup if holds_tea else room.props.held
		target=item.to_global(item.get_meta("grip_point",Vector3(.043,0.,0.)))
		has_mug_handle=bool(item.get_meta("mug_handle",false))
		has_carton_grip=bool(item.get_meta("carton_grip",false))
		if has_carton_grip:carton_up=item.global_basis.y.normalized()
		if item==room.cushion.body:
			target=item.to_global(Vector3(.154,.040,.034))
			pin=.65+room.cushion.charge*.27
		aiming=true
		grip=float(item.get_meta("grip_close",.83))
	elif impulse_time<impulse_duration:
		impulse_time+=delta
		var t:=clampf(impulse_time/impulse_duration,0,1)
		var ramp:=smoothstep(0,.30,t)*(1.-smoothstep(.59,1.,t))
		var contact:=impulse_node.to_global(impulse_local) if is_instance_valid(impulse_node) else impulse_at
		target=room.camera.to_global(Vector3(.24,-.26,-.30)).lerp(contact,ramp)
		if kind=="grip":grip=.88*ramp
		elif kind=="dial":pin=.84*ramp
		else:point=ramp
		aiming=true
	# Extended reach stays bounded. Distant commands still operate their
	# targets, while the model only reaches for geometry within arm's length.
	var reach_limit:=1.13 if room.linen.grabbed>=0 or room.drapes.grabbed>=0 else .83
	contact_distance=shoulder.distance_to(target)
	if aiming and contact_distance>reach_limit:
		aiming=false
	var desired:=1. if aiming else 0.
	fade=move_toward(fade,desired,delta*(8.0 if aiming else 6.))
	if fade<.001:
		hide()
		engaged=false
		grip_kind=""
		return
	if not aiming:target=last_wrist
	show()
	if aiming:
		var local_anchor:=POINT if point>.15 else (PINCH if pin>.26 and grip<.75 else HOLD)
		local_anchor.x*=side
		var to:Vector3=target-exit_point
		if to.length_squared()<.001:return
		var up:Vector3=Vector3.UP if has_mug_handle or at_grinder else room.camera.global_basis.y
		# Roll the wrist with the carton panel, rather than with camera pitch.
		if has_carton_grip:up=carton_up
		var world_basis:=contact_basis(to,up,arm_axis)
		var wrist:Vector3=target-world_basis*local_anchor
		for refinement in 2:
			var elbow:=elbow_for(shoulder,wrist,side)
			if wrist.distance_squared_to(elbow)<.0001:break
			world_basis=contact_basis(wrist-elbow,up,arm_axis)
			wrist=target-world_basis*local_anchor
		var rot_ratio:=1.-exp(-delta*35)
		if not engaged:
			global_basis=world_basis
			last_wrist=wrist
		else:
			global_basis=Basis(global_basis.get_rotation_quaternion().slerp(world_basis.get_rotation_quaternion(),rot_ratio))
			last_wrist=target-global_basis*local_anchor if has_mug_handle or at_grinder or has_carton_grip else wrist
		var thumb:=pin*(1.-grip)*(1.-point)
		hand.set_blend_shape_value(pinch_index,lerpf(hand.get_blend_shape_value(pinch_index),thumb,rot_ratio))
		hand.set_blend_shape_value(hold_index,lerpf(hand.get_blend_shape_value(hold_index),grip*(1.-point),rot_ratio))
		if point_index>=0:hand.set_blend_shape_value(point_index,lerpf(hand.get_blend_shape_value(point_index),point,rot_ratio))
		grip_kind="point" if point>.15 else ("pinch" if pin>.26 and grip<.75 else "grip")
	global_position=last_wrist.lerp(exit_point,1.-smoothstep(0,1,fade))
	if aiming:
		var anchor:=POINT if point>.15 else (PINCH if pin>.26 and grip<.75 else HOLD)
		anchor.x*=side
		contact_error=(to_global(anchor)).distance_to(target)
	var joint:=global_position+global_basis*arm_axis*FOREARM
	var arm_span:=joint-shoulder
	if arm_span.length_squared()>.0001:
		upper.global_transform=Transform3D(contact_basis(arm_span,room.camera.global_basis.y,arm_axis),joint)
	world_wrist=global_transform
	engaged=true
