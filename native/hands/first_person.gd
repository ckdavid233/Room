extends Node3D
## The wrist is positioned from a measured fingertip/contact point. The sleeve
## extends along the original forearm axis to meet a point below the camera.
const ARM:=Vector3(-.050956,-.244210,.968383)
const PINCH:=Vector3(-.047169,-.036441,-.119018)
const HOLD:=Vector3(0,-.034,-.077)
var room
var model:Node3D
var hand:MeshInstance3D
var upper:MeshInstance3D
var pinch_index:=-1
var hold_index:=-1
var last_wrist:=Vector3.ZERO
var engaged:=false
var kind:=""
var impulse_at:=Vector3.ZERO
var impulse_time:=0.
var impulse_duration:=0.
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
	hide()

func elbow_for(shoulder:Vector3,wrist:Vector3) -> Vector3:
	var span:=wrist-shoulder
	var distance:=maxf(.10,span.length())
	var axis:=span/distance
	var fore:=.314
	var arm:=maxf(.325,distance-fore+.005)
	var projection:=clampf((arm*arm-fore*fore+distance*distance)/(2.*distance),0,distance)
	var pole:Vector3=room.camera.global_basis.x*.73*(-1. if room.mode=="tea" else 1.)-room.camera.global_basis.y*.92+room.camera.global_basis.z*.15
	pole=(pole-pole.dot(axis)*axis).normalized()
	return shoulder+axis*projection+pole*sqrt(maxf(0.,arm*arm-projection*projection))

func touch(at:Vector3,how:="tap",duration:=.40) -> void:
	if room.mode!="play" or room.camera.global_position.distance_to(at)>1.60:return
	impulse_at=at
	kind=how
	impulse_time=0.
	impulse_duration=duration

func _process(delta:float) -> void:
	if not hand or not upper or not room.ready_for_play:return
	var holds_tea:bool=room.tea.drinking or room.tea.seated_cup
	var at_kettle:bool=room.mode=="tea" and (room.tea.holding or room.tea.tilt>.05)
	var at_lamp:bool=room.task_light.grab
	var at_letter:bool=room.mode=="post_insert" and room.post.insertion<.76
	if (room.mode!="play" and not (holds_tea and room.mode=="seat") and not at_kettle and not at_lamp and not at_letter) or not bool(room.s.hand):
		hide()
		engaged=false
		impulse_duration=0
		fade=0
		return
	var aiming:=false
	var target:=Vector3.ZERO
	var pin:=0.
	var grip:=0.
	var side:float=-1. if at_kettle else 1.
	model.scale=Vector3(side,1,1)
	var arm_axis:=Vector3(ARM.x*side,ARM.y,ARM.z).normalized()
	var exit_point:Vector3=room.camera.to_global(Vector3(.34*side,-.38,.025))
	var shoulder:Vector3=room.camera.to_global(Vector3(.194*side,-.212,.082))
	if at_lamp:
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
		var radius:=.039 if item.name=="黄铜镇纸" else .048
		target=item.global_position+room.camera.global_basis.x*radius
		if item.name=="靛蓝速写本":target+=room.camera.global_basis.x*.022
		if item==room.cushion.body:
			target=item.to_global(Vector3(.154,.040,.034))
			pin=.65+room.cushion.charge*.27
		aiming=true
		grip=1.
	elif impulse_time<impulse_duration:
		impulse_time+=delta
		var t:=clampf(impulse_time/impulse_duration,0,1)
		var ramp:=smoothstep(0,.30,t)*(1.-smoothstep(.59,1.,t))
		target=room.camera.to_global(Vector3(.24,-.22,-.28)).lerp(impulse_at,ramp)
		grip=.52*ramp
		pin=(.84 if kind=="dial" else .32)*ramp
		aiming=true
	var desired:=1. if aiming else 0.
	fade=move_toward(fade,desired,delta*(8.0 if aiming else 6.))
	if fade<.001:
		hide()
		engaged=false
		return
	if not aiming:target=last_wrist
	show()
	if aiming:
		var local_anchor:=PINCH.lerp(HOLD,grip)
		var to:Vector3=target-exit_point
		if to.length_squared()<.001:return
		var up:Vector3=room.camera.global_basis.y
		var correct:=Basis(Quaternion(arm_axis,Vector3.BACK))
		var world_basis:=Basis.looking_at(to.normalized(),up)*correct
		var wrist:Vector3=target-world_basis*local_anchor
		to=wrist-exit_point
		if to.length_squared()>.0001:
			world_basis=Basis.looking_at(to.normalized(),up)*correct
			wrist=target-world_basis*local_anchor
		var elbow:=elbow_for(shoulder,wrist)
		if wrist.distance_squared_to(elbow)>.0001:
			world_basis=Basis.looking_at((wrist-elbow).normalized(),up)*correct
			wrist=target-world_basis*local_anchor
		var rot_ratio:=1.-exp(-delta*28)
		if not engaged:
			global_basis=world_basis
			last_wrist=wrist
		else:
			global_basis=Basis(global_basis.get_rotation_quaternion().slerp(world_basis.get_rotation_quaternion(),rot_ratio))
			last_wrist=last_wrist.lerp(wrist,rot_ratio)
		hand.set_blend_shape_value(pinch_index,lerpf(hand.get_blend_shape_value(pinch_index),pin,rot_ratio))
		hand.set_blend_shape_value(hold_index,lerpf(hand.get_blend_shape_value(hold_index),grip,rot_ratio))
	global_position=last_wrist.lerp(exit_point,1.-smoothstep(0,1,fade))
	var joint:=global_position+global_basis*arm_axis*.314
	var arm_span:=joint-shoulder
	if arm_span.length_squared()>.0001:
		var bind:=Basis(Quaternion(arm_axis,Vector3.BACK))
		upper.global_transform=Transform3D(Basis.looking_at(arm_span.normalized(),room.camera.global_basis.y)*bind,joint)
	engaged=true
