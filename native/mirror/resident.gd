extends Node3D
const LAYER:=1<<13
const FIRST_PERSON_LAYER:=1<<14
const BODY_SCENE:="res://mirror/resident.glb"
const ROCKETBOX_SCENE:="res://mirror/rocketbox_male04.glb"
const ROCKETBOX_PORTRAIT_SCENE:="res://mirror/rocketbox_male04_portrait.glb"
const PORTRAIT_ROUGH=preload("res://mirror/rocketbox-portrait-skin-rough.png")
var body_scene:=BODY_SCENE
var rocketbox_shell:MeshInstance3D
var rocketbox_blinks:Dictionary={}
# Directions measured between front/rear sole vertex centroids of the
# original skinned Boots GLB. The rig has no separate toe bone.
const SOLE_AXIS:={"R":Vector3(.025516,0.,.151906),"L":Vector3(-.025516,0.,.151906)}
# Rocketbox bind geometry is different: heel/toe centroids from each
# half of the bottom WardrobeLower-Rocketbox shoe surface (Y < .047 m).
const ROCKETBOX_SOLE_AXIS:={"R":Vector3(-.043240,0.,.178456),"L":Vector3(.043213,0.,.178456)}
var room
var skeleton:Skeleton3D
var ids:Dictionary={}
var rests:Dictionary={}
var axes:Dictionary={}
var palms:Dictionary={}
var wrist_binding:Dictionary={}
var body_yaw:=0.
var pace:=0.
var travel_heading:=Vector3.ZERO
var crouch:=0.
var idle:=0.
var active:=false
var avatar:Node3D
var lower_meshes:Array[MeshInstance3D]=[]
var lower_instances:Array[RID]=[]
var lower_visible:=false
var wet_cloth:ShaderMaterial
var wet_overlay_on:=false
var requested:=false
var pelvis_rest:=Vector3.ZERO
var blink_due:=3.65
var blink_phase:=-1.0
var blink_amount:=0.0
var groom:MeshInstance3D
var glance_weight:=0.
var glance_point:=Vector3.ZERO

func portrait_enabled() -> bool:
	return body_scene==ROCKETBOX_PORTRAIT_SCENE

func uses_rocketbox() -> bool:
	return body_scene in [ROCKETBOX_SCENE,ROCKETBOX_PORTRAIT_SCENE]

func setup(game) -> void:
	room=game
	if (room.s.rocketbox_avatar or "--rocketbox-resident" in OS.get_cmdline_user_args()) and ResourceLoader.exists(ROCKETBOX_SCENE):
		var baseline:bool=OS.get_environment("AFTERLIGHT_ROCKETBOX_PORTRAIT_BEFORE")=="1" or "--rocketbox-portrait-before" in OS.get_cmdline_user_args()
		body_scene=ROCKETBOX_PORTRAIT_SCENE if not baseline and ResourceLoader.exists(ROCKETBOX_PORTRAIT_SCENE) else ROCKETBOX_SCENE
	room.camera.cull_mask&=~LAYER
	if DisplayServer.get_name()!="headless":
		requested=ResourceLoader.load_threaded_request(body_scene)==OK

func load_body() -> bool:
	if avatar:return true
	var packed:PackedScene
	if requested:
		var status:=ResourceLoader.load_threaded_get_status(body_scene)
		if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS:return false
		requested=false
		if status==ResourceLoader.THREAD_LOAD_LOADED:
			packed=ResourceLoader.load_threaded_get(body_scene)
	if not packed:packed=load(body_scene)
	if not packed:return false
	avatar=packed.instantiate()
	add_child(avatar)
	for part:MeshInstance3D in avatar.find_children("*","MeshInstance3D",true,false):
		part.layers=LAYER
		part.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		if str(part.name).begins_with("RocketboxShell"):
			rocketbox_shell=part
			for i in part.get_blend_shape_count():
				var key:String=part.mesh.get_blend_shape_name(i)
				if "EyeBlink" in key:rocketbox_blinks[key]=i
			for j in part.mesh.get_surface_count():
				var original:=part.get_active_material(j) as StandardMaterial3D
				if original and original.resource_name.contains("opacity"):
					var hair:=original.duplicate() as StandardMaterial3D
					hair.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
					hair.alpha_scissor_threshold=.39
					hair.cull_mode=BaseMaterial3D.CULL_DISABLED
					hair.metallic_specular=.035
					hair.roughness=.92
					hair.roughness_texture=null
					if portrait_enabled():
						hair.alpha_scissor_threshold=.44
						hair.anisotropy_enabled=true
						hair.anisotropy=.24
						hair.roughness=.86
						hair.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
					part.set_surface_override_material(j,hair)
				elif original and original.resource_name.ends_with("_head"):
					var face:=original.duplicate() as StandardMaterial3D
					face.roughness_texture=null
					face.roughness=.64
					face.metallic_specular=.20
					face.subsurf_scatter_enabled=true
					face.subsurf_scatter_strength=.11
					if portrait_enabled():
						face.roughness_texture=PORTRAIT_ROUGH
						face.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
						face.roughness=1.
						face.metallic_specular=.25
						face.normal_scale=.46
						face.subsurf_scatter_strength=.095
						face.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
					part.set_surface_override_material(j,face)
				elif original and original.resource_name.ends_with("_body") and portrait_enabled():
					var fabric:=original.duplicate() as StandardMaterial3D
					fabric.normal_scale=.49
					fabric.roughness=.82
					fabric.metallic=0.
					fabric.metallic_specular=.19
					fabric.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
					part.set_surface_override_material(j,fabric)
		if str(part.name).begins_with("WardrobeLower"):
			part.hide()
			lower_meshes.append(part)
		elif str(part.name).begins_with("Boots"):
			lower_meshes.append(part)
		if "Hair" in str(part.name) or "Brows" in str(part.name):
			var m:StandardMaterial3D=part.get_active_material(0).duplicate()
			m.cull_mode=BaseMaterial3D.CULL_DISABLED
			if str(part.name).begins_with("HairStrands"):
				groom=part
				m.anisotropy_enabled=true
				m.anisotropy=.48
				m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				m.alpha_scissor_threshold=.22
			else:
				m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				m.alpha_scissor_threshold=.36
				if str(part.name).begins_with("Brows"):
					m.metallic_specular=.22
			part.material_override=m
		elif str(part.name).begins_with("Eyes"):
			var cornea:StandardMaterial3D=part.get_active_material(0).duplicate()
			cornea.metallic_specular=.37
			cornea.roughness=.36
			cornea.clearcoat=.055
			part.material_override=cornea
		elif str(part.name).begins_with("ResidentSkin"):
			var skin:StandardMaterial3D=part.get_active_material(0).duplicate()
			skin.metallic_specular=.25
			skin.subsurf_scatter_enabled=true
			skin.subsurf_scatter_strength=.19
			part.material_override=skin
	skeleton=avatar.find_children("*","Skeleton3D",true,false)[0]
	for i in skeleton.get_bone_count():
		var bone:=skeleton.get_bone_name(i).replace(".","_")
		ids[bone]=i
		rests[bone]=skeleton.get_bone_rest(i).basis.get_rotation_quaternion()
		axes[bone]=skeleton.get_bone_global_rest(i).basis.get_rotation_quaternion()
	pelvis_rest=skeleton.get_bone_rest(ids.root).origin
	for side in ["R","L"]:
		var wrist:=skeleton.get_bone_global_rest(ids["wrist_"+side])
		var index:=skeleton.get_bone_global_rest(ids["finger2-1_"+side]).origin
		var middle:=skeleton.get_bone_global_rest(ids["finger3-1_"+side]).origin
		var little:=skeleton.get_bone_global_rest(ids["finger5-1_"+side]).origin
		var forward:=(middle-wrist.origin).normalized()
		var across:=(little-index)*(1. if side=="R" else -1.)
		across=(across-forward*across.dot(forward)).normalized()
		var palm:=Basis(across,across.cross(forward).normalized(),-forward)
		palms[side]=palm
		wrist_binding[side]=palm.inverse()*wrist.basis
	body_yaw=room.yaw+PI
	skeleton.reset_bone_poses()
	return true

func update_wet_overlay(floor_y:float) -> void:
	var wade=room.forest_visit.wade
	var damp:float=wade.moisture if wade else 0.
	var want:=damp>.004
	if want:
		if not wet_cloth:
			wet_cloth=ShaderMaterial.new()
			wet_cloth.shader=preload("res://forest/wade_cloth.gdshader")
			wet_cloth.render_priority=3
		wet_cloth.set_shader_parameter("amount",damp)
		wet_cloth.set_shader_parameter("hem",wade.soaked_height)
		wet_cloth.set_shader_parameter("sole_y",floor_y)
	if want==wet_overlay_on:return
	wet_overlay_on=want
	for mesh in lower_meshes:mesh.material_overlay=wet_cloth if want else null
	if rocketbox_shell:rocketbox_shell.material_overlay=wet_cloth if want else null
	var rid:=wet_cloth.get_rid() if want else RID()
	for instance in lower_instances:RenderingServer.instance_geometry_set_material_overlay(instance,rid)

func render_lower(want:bool) -> void:
	if not want:
		if lower_visible:
			for instance in lower_instances:RenderingServer.instance_set_visible(instance,false)
		lower_visible=false
		return
	if not avatar:return
	if lower_instances.is_empty():
		var scenario:RID=room.get_world_3d().scenario
		for mesh in lower_meshes:
			var skin:=mesh.get_skin_reference()
			var instance:=RenderingServer.instance_create2(mesh.get_base(),scenario)
			RenderingServer.instance_set_layer_mask(instance,FIRST_PERSON_LAYER)
			RenderingServer.instance_geometry_set_cast_shadows_setting(instance,RenderingServer.SHADOW_CASTING_SETTING_OFF)
			if skin:RenderingServer.instance_attach_skeleton(instance,skin.get_skeleton())
			if wet_overlay_on:RenderingServer.instance_geometry_set_material_overlay(instance,wet_cloth.get_rid())
			lower_instances.append(instance)
	for index in lower_instances.size():
		var instance:=lower_instances[index]
		var first_person_pose:=lower_meshes[index].global_transform
		var alignment:=Basis(Vector3.UP,angle_difference(body_yaw,room.yaw+PI))
		first_person_pose.origin=global_position+alignment*(first_person_pose.origin-global_position)
		first_person_pose.basis=alignment*first_person_pose.basis
		first_person_pose.origin+=Vector3.BACK.rotated(Vector3.UP,room.yaw)*.145
		RenderingServer.instance_set_transform(instance,first_person_pose)
		if not lower_visible:RenderingServer.instance_set_visible(instance,true)
	lower_visible=true

func _exit_tree() -> void:
	if requested:
		var status:=ResourceLoader.load_threaded_get_status(body_scene)
		if status in [ResourceLoader.THREAD_LOAD_IN_PROGRESS,ResourceLoader.THREAD_LOAD_LOADED]:
			ResourceLoader.load_threaded_get(body_scene)
	for instance in lower_instances:RenderingServer.free_rid(instance)
	lower_instances.clear()

func rotate_rest(bone:String,axis:Vector3,a:float,roll:=0.,yaw:=0.) -> void:
	if not ids.has(bone):return
	var binding:Quaternion=axes[bone]
	var bend:=Quaternion(axis,a)
	if absf(roll)>.001:bend=Quaternion(Vector3.BACK,roll)*bend
	if absf(yaw)>.001:bend=Quaternion(Vector3.UP,yaw)*bend
	skeleton.set_bone_pose_rotation(ids[bone],rests[bone]*binding.inverse()*bend*binding)

func reach(bone:String,child_bone:String,direction:Vector3) -> void:
	if not ids.has(bone) or not ids.has(child_bone):return
	var i:int=ids[bone]
	var transform_:Transform3D=skeleton.get_bone_global_pose(i)
	var next:=skeleton.get_bone_global_pose(ids[child_bone]).origin
	var old:=(next-transform_.origin).normalized()
	if direction.length_squared()<.00002 or old.is_zero_approx():return
	var corrected:=Quaternion(old,direction.normalized())*transform_.basis.get_rotation_quaternion()
	var parent:=skeleton.get_bone_parent(i)
	var pre:=skeleton.get_bone_global_pose(parent).basis.get_rotation_quaternion() if parent>=0 else Quaternion.IDENTITY
	skeleton.set_bone_pose_rotation(i,(pre.inverse()*corrected).normalized())

func solve_limb(root:String,joint:String,tip:String,target:Vector3,pole:Vector3) -> void:
	var start:=skeleton.get_bone_global_pose(ids[root]).origin
	var middle:=skeleton.get_bone_global_pose(ids[joint]).origin
	var end:=skeleton.get_bone_global_pose(ids[tip]).origin
	var offset:=target-start
	var d:=offset.length()
	if d<.08:return
	var a:=start.distance_to(middle)
	var b:=middle.distance_to(end)
	var span:=clampf(d,absf(a-b)+.012,a+b-.004)
	var direction:=offset/d
	pole=(pole-direction*pole.dot(direction)).normalized()
	var advance:=(a*a-b*b+span*span)/(2.*span)
	var desired:=start+direction*advance+pole*sqrt(maxf(0.,a*a-advance*advance))
	reach(root,joint,desired-start)
	middle=skeleton.get_bone_global_pose(ids[joint]).origin
	reach(joint,tip,start+direction*span-middle)

func set_orientation(name_:String,basis_:Basis) -> void:
	var i:int=ids[name_]
	var parent:=skeleton.get_bone_global_pose(skeleton.get_bone_parent(i)).basis
	skeleton.set_bone_pose_rotation(i,(parent.inverse()*basis_).orthonormalized().get_rotation_quaternion())

func fingers(side:String,pose_:String,closure:=1.) -> void:
	var palm:Basis=palms[side]
	for digit in range(1,6):
		for joint in range(1,4):
			# Stagger each joint rather than curling all fingers as a comb.
			var open_bend:float=[.125,.205,.12][joint-1]*(.72+.10*digit)
			var bend:=open_bend
			if pose_=="grip":bend=[.71,.94,.61][joint-1] if digit>1 else .24
			elif pose_=="pinch":bend=.48 if digit<=2 else .35
			elif pose_=="point":
				bend=[.16,.29,.15][joint-1] if digit==1 else ([.045,.073,.043][joint-1] if digit==2 else [.73,1.04,.58][joint-1]*(.75+.055*digit))
			rotate_rest("finger%d-%d_%s"%[digit,joint,side],palm.x,-lerpf(open_bend,bend,closure))

func match_hand() -> void:
	var hand=room.hands
	if not hand.engaged or hand.grip_kind=="":return
	var side:="L" if hand.left else "R"
	var pose_:Transform3D=skeleton.global_transform.affine_inverse()*hand.world_wrist
	var wrist:="wrist_"+side
	var elbow:="lowerarm01_"+side
	var upper:="upperarm01_"+side
	var start:=skeleton.get_bone_global_pose(ids[upper]).origin
	var pose_weight:=smoothstep(.13,.89,float(hand.fade))
	var old_wrist:=skeleton.get_bone_global_pose(ids[wrist])
	var reach_weight:=smoothstep(.28,.54,pose_.origin.distance_to(start))*pose_weight
	var signed_side:=-1. if hand.left else 1.
	# Let the shoulder lead a long reach. The wrist still resolves to the
	# same physical contact transform used in the first-person view.
	rotate_rest("clavicle_"+side,Vector3.RIGHT,-.09*reach_weight,0.,signed_side*.18*reach_weight)
	solve_limb(upper,elbow,wrist,old_wrist.origin.lerp(pose_.origin,pose_weight),Vector3(.85 if hand.left else -.85,-1.,.24))
	# The imported skeleton carries tiny nonuniform scale. Blend rotations
	# on their orthonormal bases, not on a scaled pose basis.
	var want:Basis=(pose_.basis*wrist_binding[side]).orthonormalized()
	var palm:Basis=old_wrist.basis.orthonormalized().slerp(want,pose_weight)
	var before:=skeleton.get_bone_global_pose(ids[wrist])
	var axis:=(before.origin-skeleton.get_bone_global_pose(ids[elbow]).origin).normalized()
	var roll:=(palm.get_rotation_quaternion()*before.basis.get_rotation_quaternion().inverse()).normalized()
	if roll.w<0.:roll=-roll
	if roll.get_angle()>.009:
		var auxiliary:="lowerarm02_"+side
		var fore:Basis=skeleton.get_bone_global_pose(ids[auxiliary]).basis
		var amount:=clampf(roll.get_axis().dot(axis)*roll.get_angle()*.39,-.50,.50)
		set_orientation(auxiliary,Basis(axis,amount)*fore)
	set_orientation(wrist,palm)
	fingers(side,hand.grip_kind,smoothstep(.16,.78,float(hand.fade)))

func mirror_eye_target() -> Vector3:
	# The two eyes share the reflection of the player's optical centre.
	# Targeting the glass itself would make a near mirror look cross-eyed.
	var eye:Vector3=room.camera.global_position
	var n:Vector3=room.mirror.optical_basis().z.normalized()
	var glass:Vector3=room.mirror.optical_center()
	return eye-n*(2.*n.dot(eye-glass))

func mirror_focus_target() -> Vector3:
	return mirror_eye_target().lerp(glance_point,.92*glance_weight)

func settle_eye(eye:String,target:Vector3,dt:float) -> void:
	var index:int=ids[eye]
	var parent:=skeleton.get_bone_global_pose(skeleton.get_bone_parent(index))
	var parent_q:=parent.basis.get_rotation_quaternion()
	var rest_q:Quaternion=rests[eye]
	var rest_axis:Quaternion=axes[eye]
	var neutral_axis:Vector3=rest_axis.inverse()*Vector3.BACK
	var forward:=((parent_q*rest_q)*neutral_axis).normalized()
	var from:Vector3=parent*skeleton.get_bone_pose_position(index)
	var toward:=(target-from).normalized()
	if toward.is_zero_approx():return
	var swing:=Quaternion(forward,toward).normalized()
	if swing.w<0.:swing=-swing
	# Keep the correction anatomical and do not rotate the iris to the
	# side of its globe when the camera crosses the actor during approach.
	var angle:=swing.get_angle()
	var safe:=Quaternion.IDENTITY.slerp(swing,minf(1.,.23/maxf(.001,angle)))
	var goal:=(parent_q.inverse()*safe*parent_q*rest_q).normalized()
	var last:=skeleton.get_bone_pose_rotation(index)
	skeleton.set_bone_pose_rotation(index,last.slerp(goal,1.-exp(-maxf(0.,dt)*17.)).normalized())

func gaze_error_degrees(side:String) -> float:
	var eye:="eye_"+side
	if not skeleton or not ids.has(eye):return 180.
	var pose_:=skeleton.get_bone_global_pose(ids[eye])
	var axis:Quaternion=axes[eye]
	var actual:=(pose_.basis*(axis.inverse()*Vector3.BACK)).normalized()
	var expected:=(skeleton.to_local(mirror_eye_target())-pose_.origin).normalized()
	return rad_to_deg(actual.angle_to(expected))

func face_motion(dt:float,turn:float,look_pitch:float) -> void:
	if blink_phase<0. and idle>=blink_due:
		blink_phase=0.
	if blink_phase>=0.:
		blink_phase+=dt
		if blink_phase>=.225:
			blink_phase=-1.
			blink_due=idle+3.35+1.65*(.5+.5*sin(idle*1.72))
	blink_amount=smoothstep(0.,.085,blink_phase)*(1.-smoothstep(.109,.225,blink_phase)) if blink_phase>=0. else 0.
	var saccade:=sin(floorf(idle*2.3)*2.39)*.019
	# Eyelids track a fraction of the vertical gaze only while open.
	var lid_follow:=clampf(-look_pitch,-.55,.55)*(1.-blink_amount)
	var inspecting:bool=room.mode=="mirror" or (room.mirror.vanity_active and absf(turn)<.50)
	# An idle face rests slightly inward of the fully open lid. Interpolate to
	# the original closed pose for blinks rather than adding over-travel.
	var engagement:=smoothstep(.02,.44,absf(look_pitch))*.018
	var relaxed_upper:=.126-engagement+.008*sin(idle*1.04)
	var relaxed_lower:=-.052+engagement*.4
	var focal:=skeleton.to_local(mirror_focus_target()) if inspecting else Vector3.ZERO
	for side in ["R","L"]:
		var eye:String="eye_"+side
		if not ids.has(eye):continue
		if inspecting:
			settle_eye(eye,focal,dt)
		else:
			var sign_:=1. if side=="R" else -1.
			rotate_rest(eye,Vector3.UP,clampf(turn,-.22,.22)*.31+saccade+sign_*.018)
			var rotation_:=skeleton.get_bone_pose_rotation(ids[eye])
			var axis:Quaternion=axes[eye]
			skeleton.set_bone_pose_rotation(ids[eye],rotation_*axis.inverse()*Quaternion(Vector3.RIGHT,-look_pitch*.095)*axis)
		var key:="AK_09_EyeBlinkLeft" if side=="L" else "AK_10_EyeBlinkRight"
		if rocketbox_shell and rocketbox_blinks.has(key):
			rocketbox_shell.set_blend_shape_value(rocketbox_blinks[key],lerpf(.09,1.,blink_amount))
		else:
			rotate_rest("orbicularis03_"+side,Vector3.RIGHT,lerpf(relaxed_upper,.595,blink_amount)+lid_follow*.046)
			rotate_rest("orbicularis04_"+side,Vector3.RIGHT,lerpf(relaxed_lower,-.362,blink_amount)+lid_follow*.023)

func stride_advance(cycle:float) -> float:
	var support:=.60
	var stride_length:=float(room.view_motion.STEP_LENGTH)*2.
	if cycle<support:return (.5*support-cycle)*stride_length
	var progress:=(cycle-support)/(1.-support)
	return lerpf(-.5*support,.5*support,smoothstep(0.,1.,progress))*stride_length

func planted_step(side:String,direction:Vector3,cycle:float) -> void:
	var name_:="foot_"+side
	var rest:=skeleton.get_bone_global_rest(ids[name_])
	var support:=.60
	var advance:=stride_advance(cycle)
	var lift:=0.
	var rock:=0.
	if cycle<support:
		# Roll down from the heel, support the body with a flat sole,
		# then roll onto the toe before lifting.
		rock=-.112*(1.-smoothstep(0.,.115,cycle))+.21*smoothstep(.425,support,cycle)
	else:
		var swing:=(cycle-support)/(1.-support)
		lift=sin(PI*swing)*.104
		rock=.21*(1.-smoothstep(0.,.59,swing))-.112*smoothstep(.52,1.,swing)
	rock*=pace*(1.-.55*crouch)*maxf(.28,absf(direction.z))
	var outer:=signf(rest.origin.x)
	var foot_travel:=direction*advance*pace
	# The original bind pose has roughly 44 cm between ankles. Author
	# walking lanes independently instead of scaling that splayed bind pose.
	var lane:=lerpf(.119,.104,pace)+.018*crouch
	var step:=rest.origin+Vector3(0.,lift*pace,foot_travel.z)
	step.x=outer*maxf(.061,lane+foot_travel.x*outer*.26)
	# Preserve the lower contact edge while the sole rocks instead of
	# rotating the shoe through the floor at toe-off.
	step.y+=.355*crouch+maxf(0.,sin(rock))*.142+maxf(0.,-sin(rock))*.045
	step.z+=.050*crouch
	var knee_axis:=Vector3(clampf(direction.x*.31,-.24,.24)+outer*.032,.12,1.)
	solve_limb("upperleg01_"+side,"lowerleg01_"+side,name_,step,knee_axis)
	var sole:=sole_axis(side)
	var bind_heading:=atan2(sole.x,sole.z)
	var travel_turn:=clampf(atan2(direction.x,maxf(.22,absf(direction.z))),-.20,.20)*pace
	var desired_yaw:=outer*deg_to_rad(3.5)+travel_turn*.42
	var foot_basis:=Basis(Vector3.UP,desired_yaw-bind_heading)*Basis(Vector3.RIGHT,rock)*rest.basis
	set_orientation(name_,foot_basis)

func swing_arm(side:String,cycle:float,direction:Vector3) -> void:
	var side_mix:=smoothstep(.03,.74,pace)
	if side_mix<.002:return
	var outer:=-1. if side=="R" else 1.
	# As the same-side leg advances, this shoulder swings back. The
	# opposite arm naturally leads; the elbow flexes when moving forward.
	var opposed:=clampf(-stride_advance(cycle)/.36,-1.,1.)
	var forward_gain:=lerpf(.43,1.,absf(direction.z))
	var upper:="upperarm01_"+side
	var elbow:="lowerarm01_"+side
	var wrist:="wrist_"+side
	var start:=skeleton.get_bone_global_pose(ids[upper]).origin
	var old:=skeleton.get_bone_global_pose(ids[wrist]).origin
	var requested_offset:=Vector3(outer*(.072+.013*absf(opposed)),
		-.436+.057*maxf(0.,opposed),
		.028+.163*opposed*forward_gain)
	var goal:=old.lerp(start+requested_offset,side_mix*(1.-.70*crouch))
	solve_limb(upper,elbow,wrist,goal,Vector3(outer*.48,.08,-.84))
	rotate_rest(wrist,Vector3.RIGHT,-.08*opposed*side_mix,0.,outer*.067*side_mix)

func sole_axis(side:String) -> Vector3:
	return ROCKETBOX_SOLE_AXIS[side] if rocketbox_shell else SOLE_AXIS[side]

func sole_yaw_degrees(side:String) -> float:
	var i:int=ids["foot_"+side]
	var bind:=skeleton.get_bone_global_rest(i)
	var current:=skeleton.get_bone_global_pose(i)
	var source:=sole_axis(side)
	var heading:=current.basis*(bind.basis.inverse()*source)
	return rad_to_deg(atan2(heading.x,heading.z))

func ankle_span() -> float:
	var right:=skeleton.get_bone_global_pose(ids.foot_R).origin
	var left_:=skeleton.get_bone_global_pose(ids.foot_L).origin
	return absf(left_.x-right.x)

func pose(dt:float) -> void:
	if not load_body():return
	active=true
	var seated:bool=room.reading.active
	var resting:bool=room.bed_rest.active
	var player:Vector3=room.view_motion.feet() if room.view_motion.initialized else room.player.global_position
	var turn:float=room.yaw+PI
	if room.mode=="mirror":
		player=room.mirror.stance
		turn=PI*.5
	if seated:
		player=Vector3(room.reading.position.x,0.,room.reading.position.z)
		turn=room.reading.base_yaw+PI
	if resting:
		player=Vector3(-1.19,.69,-1.45)
		turn=PI
	var angle:=angle_difference(body_yaw,turn)
	if absf(angle)>.62 or room.mode=="mirror" or room.player.velocity.length_squared()>.28:
		body_yaw=lerp_angle(body_yaw,turn,1.-exp(-dt*11.))
	var down:=clampf((1.59-float(room.head_height))/.58,0.,1.)
	crouch=lerpf(crouch,down if not seated else 1.,1.-exp(-dt*12.))
	idle+=dt
	var travel:Vector3=room.view_motion.actual_velocity if room.mode in ["play","photo"] and not seated and not resting else Vector3.ZERO
	var walking:=clampf(travel.length()/1.65,0.,1.)
	pace=lerpf(pace,walking,1.-exp(-dt*(11. if walking>pace else 16.)))
	# Hold the last travel direction as the foot settles instead of snapping
	# its target to its rest position on the first zero-velocity frame.
	if travel.length_squared()>.0064:
		travel_heading=travel_heading.lerp(travel.normalized(),1.-exp(-dt*14.))
	elif pace<.01:
		travel_heading=Vector3.ZERO
	var phase:float=room.foot_phase
	var wave:=sin(phase)*pace
	var load_side:=-sin(phase)*pace*(1.-.72*crouch)
	var support_drop:=-.032*pace*(.5+.5*cos(2.*phase-.46))
	global_position=player+Vector3.UP*(-.011-.355*crouch)
	update_wet_overlay(player.y)
	global_rotation=Vector3(-PI*.48 if resting else 0.,body_yaw,0.)
	var weight_shift:=(.22+.62*sin(idle*.61))*(1.-pace)*(1.-crouch)
	skeleton.set_bone_pose_position(ids.root,pelvis_rest+Vector3(.016*weight_shift+.039*load_side,support_drop,0.))
	rotate_rest("root",Vector3.UP,-.064*wave,.038*load_side)
	rotate_rest("spine03",Vector3.RIGHT,.15*crouch+.016*sin(idle*1.72)+.026*pace)
	rotate_rest("spine02",Vector3.UP,.112*wave)
	rotate_rest("spine01",Vector3.BACK,-.028*weight_shift-.047*load_side)
	var in_glass:bool=room.mode=="mirror"
	var writing:bool=in_glass and room.mirror.finger is Vector3
	if writing:glance_point=room.mirror.finger
	glance_weight=lerpf(glance_weight,float(writing),1.-exp(-dt*(10.5 if writing else 8.8))) if in_glass else 0.
	var head_yaw:=0.
	var gaze_pitch:float=room.camera.rotation.x if in_glass else room.pitch
	if glance_weight>.01:
		var head_position:=skeleton.to_global(skeleton.get_bone_global_pose(ids.head).origin)
		var offset:=global_basis.inverse()*(glance_point-head_position)
		head_yaw=clampf(atan2(offset.x,maxf(.12,offset.z)),-.42,.42)*glance_weight
		var hand_pitch:=atan2(offset.y,maxf(.12,Vector2(offset.x,offset.z).length()))
		gaze_pitch=lerpf(gaze_pitch,clampf(hand_pitch,-.67,.60),glance_weight*.82)
	rotate_rest("neck01",Vector3.UP,clampf(angle,-.6,.6)*.65+head_yaw*.27)
	rotate_rest("head",Vector3.RIGHT,-clampf(gaze_pitch,-.83,.75)*.69+.010*sin(idle*.83),0.,head_yaw*.65)
	face_motion(dt,angle,gaze_pitch)
	var direction:=travel_heading.rotated(Vector3.UP,-body_yaw)
	for side in ["R","L"]:
		var s:=1. if side=="R" else -1.
		rotate_rest("upperleg01_"+side,Vector3.RIGHT,(-1.20 if seated else -.98)*crouch+s*wave*.51)
		rotate_rest("lowerleg01_"+side,Vector3.RIGHT,(1.72 if seated else 1.85)*crouch+maxf(-s*wave,0.)*.51)
		rotate_rest("foot_"+side,Vector3.RIGHT,-.81*crouch)
		# Keep resting fingers just clear of the coat, with slightly relaxed,
		# asymmetric elbows. The active hand still solves to its physical target.
		var hang:float=-s*(.046+.010*weight_shift*s)*(1.-.66*pace)*(1.-.82*crouch)
		rotate_rest("clavicle_"+side,Vector3.RIGHT,.025*s*wave)
		rotate_rest("upperarm01_"+side,Vector3.RIGHT,.063*crouch+.015*sin(idle*1.31+s),hang)
		rotate_rest("lowerarm01_"+side,Vector3.RIGHT,-.093-.46*crouch-.018*s*(1.-pace))
		rotate_rest("lowerarm02_"+side,Vector3.RIGHT,0.)
		rotate_rest("wrist_"+side,Vector3.RIGHT,0.)
		fingers(side,"")
		if not seated and not resting:
			var cycle:=fposmod(phase/TAU+(.5 if side=="L" else 0.),1.)
			planted_step(side,direction,cycle)
			swing_arm(side,cycle,direction)
	match_hand()
