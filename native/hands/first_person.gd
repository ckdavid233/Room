extends Node3D
## The wrist is positioned from a measured fingertip/contact point. The sleeve
## extends along the original forearm axis to meet a point below the camera.
const ARM:=Vector3(-.050956,-.244210,.968383)
const PINCH:=Vector3(-.047169,-.036441,-.119018)
const HOLD:=Vector3(0,-.034,-.077)
const POINT:=Vector3(-.033304,-.015680,-.165027)
const FOREARM:=.287
const UPPER_ARM:=.285
const UPPER_CUT:=.37
const GLASS_PAD:=.014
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
var release_local:=Vector3.ZERO
var upper_span:=0.
var mirror_clearance:=0.
var cloth_wrist_clearance:=0.
var cloth_elbow_clearance:=0.
var active_contact:=false
var materials:Array=[]
var last_fill:=Vector4.ZERO
var stable_hand:=false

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
		# Full path re-samples moving hand pixels and the history cannot keep
		# up. Use the engine's opaque diffuse viewmodel fill in those tiers.
		for i in part.mesh.get_surface_count():
			var source:=part.mesh.surface_get_material(i) as StandardMaterial3D
			if not source:continue
			var fill:=source.duplicate() as StandardMaterial3D
			fill.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
			fill.normal_enabled=false
			materials.append([part,i,fill,source.albedo_color])
	if hand:
		pinch_index=hand.find_blend_shape_by_name("Pinch")
		hold_index=hand.find_blend_shape_by_name("Hold")
		point_index=hand.find_blend_shape_by_name("Point")
	hide()

func refresh_materials() -> void:
	var use_fill:bool=room.quality_in_use>=2
	if use_fill!=stable_hand:
		stable_hand=use_fill
		for entry in materials:entry[0].set_surface_override_material(entry[1],entry[2] if use_fill else null)
	if not use_fill:return
	var ambient:Color=room.env.ambient_light_color
	var luma:=clampf(room.env.ambient_light_energy,.12,.76)
	var fill:=Vector4(ambient.r,ambient.g,ambient.b,luma)
	if fill.distance_squared_to(last_fill)<.00008:return
	var tone:=Color.WHITE.lerp(ambient,.25) * lerpf(.53,.86,smoothstep(.12,.76,luma))
	tone.a=1.
	for entry in materials:entry[2].albedo_color=entry[3]*tone
	last_fill=fill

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
	var on_linen:bool=room.mode=="play" and room.linen.grabbed>=0
	var cloth_normal:=Vector3.UP
	var cloth_contact:=Vector3.ZERO
	var coffee=room.home.household.coffee
	var at_coffee:bool=room.mode=="play" and (coffee.pouring or coffee.pose>.11)
	var at_grinder:bool=room.mode=="play" and is_instance_valid(room.hand_grinder) and room.hand_grinder.held
	if (room.mode!="play" and not (holds_tea and room.mode=="seat") and not at_kettle and not at_lamp and not at_letter and not on_mirror and not (engaged and room.mode=="mirror")) or not bool(room.s.hand):
		hide()
		engaged=false
		impulse_duration=0
		fade=0
		active_contact=false
		return
	var aiming:=false
	var target:=Vector3.ZERO
	var pin:=0.
	var grip:=0.
	var point:=0.
	var has_mug_handle:=false
	var has_carton_grip:=false
	var carton_up:=Vector3.UP
	var carry_grip:=false
	var side:float=-1. if at_kettle else 1.
	left=side<0.
	model.scale=Vector3(side,1,1)
	var arm_axis:=Vector3(ARM.x*side,ARM.y,ARM.z).normalized()
	var exit_point:Vector3=room.camera.to_global(Vector3(.32*side,-.48,-.09))
	var shoulder:Vector3=room.camera.to_global(Vector3(.178*side,-.237,.075))
	# Consume tap time even if a held object or another live grip takes
	# priority. A released object must never replay an old reach animation.
	var impulse_live:=impulse_time<impulse_duration
	if impulse_live:impulse_time+=delta
	if on_mirror:
		var glass:Vector3=room.mirror.finger
		var outward:Vector3=room.mirror.optical_basis().z.normalized()
		if outward.dot(room.camera.global_position-glass)<0.:outward=-outward
		target=glass+outward*GLASS_PAD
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
	elif on_linen:
		var linen=room.linen
		cloth_contact=linen.rig.to_global(linen.points[linen.grabbed])
		var local_normal:Vector3=linen.surface_normal(linen.points,linen.grabbed)
		var fold_normal:Vector3=(linen.rig.global_basis*local_normal).normalized()
		if fold_normal.dot(Vector3.UP)<0.:fold_normal=-fold_normal
		# A sharply creased coarse cell is not a reliable full-face normal.
		# Let it tilt the wrist a little without letting the elbow go under.
		cloth_normal=Vector3.UP.lerp(fold_normal,.30).normalized()
		target=cloth_contact+cloth_normal*.024
		aiming=target.distance_to(room.camera.global_position)<1.14
		pin=1.
	elif room.props.held or holds_tea:
		var item:RigidBody3D=room.tea.cup if holds_tea else room.props.held
		carry_grip=true
		var back_:Vector3=room.camera.global_basis.z
		var flat_back:=Vector3(back_.x,0.,back_.z).normalized()
		shoulder=room.camera.global_position+room.camera.global_basis.x*(.178*side)-Vector3.UP*.237+flat_back*.057
		target=item.to_global(item.get_meta("grip_point",Vector3(.043,0.,0.)))
		has_mug_handle=bool(item.get_meta("mug_handle",false))
		has_carton_grip=bool(item.get_meta("carton_grip",false))
		if has_carton_grip:carton_up=item.global_basis.y.normalized()
		if item==room.cushion.body:
			target=item.to_global(Vector3(.154,.040,.034))
			pin=.65+room.cushion.charge*.27
		aiming=true
		grip=float(item.get_meta("grip_close",.83))
	elif impulse_live:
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
	fade=move_toward(fade,desired,delta*(14.5 if aiming else 10.))
	if fade<.001:
		active_contact=false
		hide()
		engaged=false
		grip_kind=""
		return
	active_contact=aiming
	refresh_materials()
	show()
	if aiming:
		var local_anchor:=POINT if point>.15 else (PINCH if pin>.26 and grip<.75 else HOLD)
		local_anchor.x*=side
		var to:Vector3=target-exit_point
		if to.length_squared()<.001:to=-room.camera.global_basis.z*.08
		var up:Vector3=Vector3.UP if has_mug_handle or at_grinder else room.camera.global_basis.y
		# Roll the wrist with the carton panel, rather than with camera pitch.
		if has_carton_grip:up=carton_up
		if on_linen:
			var across:=to-to.dot(cloth_normal)*cloth_normal
			if across.length_squared()<.002:across=-room.camera.global_basis.z
			# Keep a downward pinch, but let the elbow return sideways across
			# the view rather than grow from a sleeve immediately at the lens.
			var outer:Vector3=room.camera.global_basis.x*side
			var from_outer:=across.normalized().lerp(-outer,.55)
			from_outer=(from_outer-cloth_normal*from_outer.dot(cloth_normal)).normalized()
			to=from_outer*.91-cloth_normal*.415
			up=cloth_normal
			shoulder=room.camera.to_global(Vector3(.39*side,-.44,-.25))
		var world_basis:=contact_basis(to,up,arm_axis)
		var wrist:Vector3=target-world_basis*local_anchor
		# For diffuse fabric contacts take the upper approach. A free elbow
		# solve pursues a crease sideways and can swing the sleeve underneath.
		for refinement in (0 if on_linen else 2):
			var elbow:=elbow_for(shoulder,wrist,side)
			if wrist.distance_squared_to(elbow)<.0001:break
			world_basis=contact_basis(wrist-elbow,up,arm_axis)
			wrist=target-world_basis*local_anchor
		var rot_ratio:=1.-exp(-delta*(55. if carry_grip else 44.))
		if not engaged:
			global_basis=world_basis
			last_wrist=wrist
		else:
			global_basis=Basis(global_basis.get_rotation_quaternion().slerp(world_basis.get_rotation_quaternion(),rot_ratio))
			# Contact follows the wrist transform actually used by rendering,
			# not the unsmoothed pose requested a fraction of a frame earlier.
			last_wrist=target-global_basis*local_anchor
		# Close the fingers as the palm nears contact instead of forming
		# the complete grip back at the shoulder. Never move the anchor.
		var closure:=smoothstep(.16,.78,fade)
		var thumb:=pin*(1.-grip)*(1.-point)*closure
		hand.set_blend_shape_value(pinch_index,lerpf(hand.get_blend_shape_value(pinch_index),thumb,rot_ratio))
		hand.set_blend_shape_value(hold_index,lerpf(hand.get_blend_shape_value(hold_index),grip*(1.-point)*closure,rot_ratio))
		if point_index>=0:hand.set_blend_shape_value(point_index,lerpf(hand.get_blend_shape_value(point_index),point,rot_ratio))
		grip_kind="point" if point>.15 else ("pinch" if pin>.26 and grip<.75 else "grip")
	else:
		var loosen:=1.-exp(-delta*39.)
		hand.set_blend_shape_value(pinch_index,lerpf(hand.get_blend_shape_value(pinch_index),0.,loosen))
		hand.set_blend_shape_value(hold_index,lerpf(hand.get_blend_shape_value(hold_index),0.,loosen))
		if point_index>=0:hand.set_blend_shape_value(point_index,lerpf(hand.get_blend_shape_value(point_index),0.,loosen))
	if aiming:release_local=room.camera.to_local(last_wrist)
	# The hand should retract with the player instead of dragging a
	# previous world-space wrist through furniture while the camera turns.
	var wrist_goal:Vector3=last_wrist if aiming else room.camera.to_global(release_local)
	var travel:=1.-smoothstep(0.,1.,fade)
	global_position=wrist_goal.lerp(exit_point,travel)-room.camera.global_basis.y*(.10*sin(PI*travel))
	if aiming:
		var anchor:=POINT if point>.15 else (PINCH if pin>.26 and grip<.75 else HOLD)
		anchor.x*=side
		contact_error=(to_global(anchor)).distance_to(target)
	var joint:=global_position+global_basis*arm_axis*FOREARM
	var arm_span:=joint-shoulder
	upper_span=arm_span.length()
	if upper_span>.01:
		# The garment is authored along ARM. Fit only that longitudinal axis,
		# retaining wrist/cuff radii instead of stretching the whole arm.
		var local_axis:=Basis(Quaternion(arm_axis,Vector3.BACK))
		var cut:=clampf((upper_span+.016)/UPPER_CUT,.44,1.24)
		var girth:=.91
		if on_linen:
			var elbow_depth:float=-room.camera.to_local(joint).z
			girth=lerpf(.61,.84,smoothstep(.18,.48,elbow_depth))
		var sleeve:=local_axis.inverse()*Basis.from_scale(Vector3(girth,girth,cut))*local_axis
		upper.global_transform=Transform3D(contact_basis(arm_span,room.camera.global_basis.y,arm_axis)*sleeve,joint)
	cloth_wrist_clearance=cloth_normal.dot(global_position-cloth_contact) if on_linen else 0.
	cloth_elbow_clearance=cloth_normal.dot(joint-cloth_contact) if on_linen else 0.
	mirror_clearance=0.
	if on_mirror:
		var glass:Vector3=room.mirror.finger
		var n:Vector3=room.mirror.optical_basis().z.normalized()
		if n.dot(room.camera.global_position-glass)<0.:n=-n
		mirror_clearance=n.dot(to_global(Vector3(POINT.x*side,POINT.y,POINT.z))-glass)
	world_wrist=global_transform
	engaged=true
