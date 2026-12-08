extends Node3D
const LAYER:=1<<13
const FIRST_PERSON_LAYER:=1<<14
const BODY_SCENE:="res://mirror/resident.glb"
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
var requested:=false
var pelvis_rest:=Vector3.ZERO
var blink_due:=3.65
var blink_phase:=-1.0
var blink_amount:=0.0
var groom:MeshInstance3D

func setup(game) -> void:
	room=game
	room.camera.cull_mask&=~LAYER
	if DisplayServer.get_name()!="headless":
		requested=ResourceLoader.load_threaded_request(BODY_SCENE)==OK

func load_body() -> bool:
	if avatar:return true
	var packed:PackedScene
	if requested:
		var status:=ResourceLoader.load_threaded_get_status(BODY_SCENE)
		if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS:return false
		requested=false
		if status==ResourceLoader.THREAD_LOAD_LOADED:
			packed=ResourceLoader.load_threaded_get(BODY_SCENE)
	if not packed:packed=load(BODY_SCENE)
	if not packed:return false
	avatar=packed.instantiate()
	add_child(avatar)
	for part:MeshInstance3D in avatar.find_children("*","MeshInstance3D",true,false):
		part.layers=LAYER
		part.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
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
			part.material_override=m
		elif str(part.name).begins_with("ResidentSkin"):
			var skin:StandardMaterial3D=part.get_active_material(0).duplicate()
			skin.metallic_specular=.33
			skin.subsurf_scatter_enabled=true
			skin.subsurf_scatter_strength=.14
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
		var status:=ResourceLoader.load_threaded_get_status(BODY_SCENE)
		if status in [ResourceLoader.THREAD_LOAD_IN_PROGRESS,ResourceLoader.THREAD_LOAD_LOADED]:
			ResourceLoader.load_threaded_get(BODY_SCENE)
	for instance in lower_instances:RenderingServer.free_rid(instance)
	lower_instances.clear()

func rotate_rest(bone:String,axis:Vector3,a:float) -> void:
	if not ids.has(bone):return
	var binding:Quaternion=axes[bone]
	skeleton.set_bone_pose_rotation(ids[bone],rests[bone]*binding.inverse()*Quaternion(axis,a)*binding)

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

func fingers(side:String,pose_:String) -> void:
	var palm:Basis=palms[side]
	for digit in range(1,6):
		for joint in range(1,4):
			var bend:=.11
			if pose_=="grip":bend=[.71,.94,.61][joint-1] if digit>1 else .24
			elif pose_=="pinch":bend=.48 if digit<=2 else .35
			elif pose_=="point":bend=0. if digit==2 else (.84 if digit>2 else .20)
			rotate_rest("finger%d-%d_%s"%[digit,joint,side],palm.x,-bend)

func match_hand() -> void:
	var hand=room.hands
	if not hand.engaged or hand.grip_kind=="":return
	var side:="L" if hand.left else "R"
	var pose_:Transform3D=skeleton.global_transform.affine_inverse()*hand.world_wrist
	var wrist:="wrist_"+side
	var elbow:="lowerarm01_"+side
	solve_limb("upperarm01_"+side,elbow,wrist,pose_.origin,Vector3(.85 if hand.left else -.85,-1.,.24))
	var palm:Basis=pose_.basis*wrist_binding[side]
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
	fingers(side,hand.grip_kind)

func mirror_eye_target() -> Vector3:
	# The two eyes share the reflection of the player's optical centre.
	# Targeting the glass itself would make a near mirror look cross-eyed.
	var eye:Vector3=room.camera.global_position
	var n:Vector3=room.mirror.global_basis.z.normalized()
	var glass:Vector3=room.mirror.center()
	return eye-n*(2.*n.dot(eye-glass))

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
	var inspecting:bool=room.mode=="mirror"
	var focal:=skeleton.to_local(mirror_eye_target()) if inspecting else Vector3.ZERO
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
		rotate_rest("orbicularis03_"+side,Vector3.RIGHT,.075+blink_amount*.52+lid_follow*.034)
		rotate_rest("orbicularis04_"+side,Vector3.RIGHT,-.032-blink_amount*.33+lid_follow*.019)

func planted_step(side:String,direction:Vector3,cycle:float) -> void:
	var name_:="foot_"+side
	var rest:=skeleton.get_bone_global_rest(ids[name_])
	var stance:=.60
	var advance:=0.
	var lift:=0.
	if cycle<stance:
		advance=(.5*stance-cycle)*1.22
	else:
		var swing:=(cycle-stance)/(1.-stance)
		advance=lerpf(-.5*stance,.5*stance,smoothstep(0.,1.,swing))*1.22
		lift=sin(PI*swing)*.115
	var step:=rest.origin+direction*advance*pace+Vector3.UP*lift*pace
	step.x*=lerpf(.72,.88,pace)
	step.y+=.355*crouch
	step.z+=.050*crouch
	solve_limb("upperleg01_"+side,"lowerleg01_"+side,name_,step,Vector3(0.,.12,1.))
	set_orientation(name_,Basis(Vector3.RIGHT,-lift*.8)*rest.basis)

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
	var wave:=sin(float(room.foot_phase))*pace
	global_position=player+Vector3.UP*(-.011-.355*crouch+.012*absf(wave))
	global_rotation=Vector3(-PI*.48 if resting else 0.,body_yaw,0.)
	var weight_shift:=(.22+.62*sin(idle*.61))*(1.-pace)*(1.-crouch)
	skeleton.set_bone_pose_position(ids.root,pelvis_rest+Vector3(.016*weight_shift,0.,0.))
	rotate_rest("spine03",Vector3.RIGHT,.15*crouch+.016*sin(idle*1.72))
	rotate_rest("spine02",Vector3.UP,-.07*wave)
	rotate_rest("spine01",Vector3.BACK,-.028*weight_shift)
	rotate_rest("neck01",Vector3.UP,clampf(angle,-.6,.6)*.65)
	var gaze_pitch:float=room.camera.rotation.x if room.mode=="mirror" else room.pitch
	rotate_rest("head",Vector3.RIGHT,-clampf(gaze_pitch,-.83,.75)*.69+.010*sin(idle*.83))
	face_motion(dt,angle,gaze_pitch)
	var direction:=travel_heading.rotated(Vector3.UP,-body_yaw)
	for side in ["R","L"]:
		var s:=1. if side=="R" else -1.
		rotate_rest("upperleg01_"+side,Vector3.RIGHT,(-1.20 if seated else -.98)*crouch+s*wave*.51)
		rotate_rest("lowerleg01_"+side,Vector3.RIGHT,(1.72 if seated else 1.85)*crouch+maxf(-s*wave,0.)*.51)
		rotate_rest("foot_"+side,Vector3.RIGHT,-.81*crouch)
		rotate_rest("upperarm01_"+side,Vector3.RIGHT,-s*wave*.39+.063*crouch+.015*sin(idle*1.31+s))
		rotate_rest("lowerarm01_"+side,Vector3.RIGHT,-.07-.46*crouch)
		rotate_rest("lowerarm02_"+side,Vector3.RIGHT,0.)
		rotate_rest("wrist_"+side,Vector3.RIGHT,0.)
		fingers(side,"")
		if not seated and not resting:
			planted_step(side,direction,fposmod(float(room.foot_phase)/TAU+(.5 if side=="L" else 0.),1.))
	match_hand()
