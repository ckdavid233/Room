extends Node3D
const LAYER:=1<<13
var room
var skeleton:Skeleton3D
var ids:Dictionary={}
var rests:Dictionary={}
var axes:Dictionary={}
var body_yaw:=0.
var pace:=0.
var crouch:=0.
var idle:=0.
var active:=false
var avatar:Node3D

func setup(game) -> void:
	room=game
	room.camera.cull_mask&=~LAYER

func load_body() -> void:
	if avatar:return
	avatar=load("res://mirror/resident.glb").instantiate()
	add_child(avatar)
	for part in avatar.find_children("*","MeshInstance3D",true,false):
		part.layers=LAYER
		part.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		if "Hair" in str(part.name) or "Brows" in str(part.name):
			var m:StandardMaterial3D=part.get_active_material(0).duplicate()
			m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold=.39
			m.cull_mode=BaseMaterial3D.CULL_DISABLED
			part.material_override=m
	skeleton=avatar.find_children("*","Skeleton3D",true,false)[0]
	for i in skeleton.get_bone_count():
		var bone:=skeleton.get_bone_name(i).replace(".","_")
		ids[bone]=i
		rests[bone]=skeleton.get_bone_rest(i).basis.get_rotation_quaternion()
		axes[bone]=skeleton.get_bone_global_rest(i).basis.get_rotation_quaternion()
	body_yaw=room.yaw+PI
	skeleton.reset_bone_poses()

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

func hand_to(point:Vector3) -> void:
	if not ids.has("wrist_R"):return
	var shoulder:=skeleton.get_bone_global_pose(ids.upperarm01_R).origin
	var elbow:=skeleton.get_bone_global_pose(ids.lowerarm01_R).origin
	var wrist:=skeleton.get_bone_global_pose(ids.wrist_R).origin
	var requested:=skeleton.to_local(point)
	var offset:=requested-shoulder
	var d:=offset.length()
	if d<.08:return
	var a:=shoulder.distance_to(elbow)
	var b:=elbow.distance_to(wrist)
	var span:=clampf(d,absf(a-b)+.012,a+b-.004)
	var direction:=offset/d
	var pole:=Vector3(-.71,-1.,.15)
	pole=(pole-direction*pole.dot(direction)).normalized()
	var advance:=(a*a-b*b+span*span)/(2.*span)
	var desired:=shoulder+direction*advance+pole*sqrt(maxf(0.,a*a-advance*advance))
	reach("upperarm01_R","lowerarm01_R",desired-shoulder)
	elbow=skeleton.get_bone_global_pose(ids.lowerarm01_R).origin
	reach("lowerarm01_R","wrist_R",shoulder+direction*span-elbow)

func pose(dt:float,target:Variant=null) -> void:
	load_body()
	active=true
	var seated:bool=room.reading.active
	var resting:bool=room.bed_rest.active
	var player:Vector3=room.player.global_position
	var turn:float=room.yaw+PI
	if room.mode=="mirror":
		player=Vector3(2.65,0,1.67)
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
	var walking:float=clampf(Vector2(room.player.velocity.x,room.player.velocity.z).length()/1.7,0.,1.) if not seated and not resting else 0.
	pace=lerpf(pace,walking,1.-exp(-dt*11.))
	var wave:=sin(float(room.foot_phase)*.57)*pace
	global_position=player+Vector3.UP*(-.034-.355*crouch+.012*absf(wave))
	rotation=Vector3(-PI*.48 if resting else 0.,body_yaw,0.)
	rotate_rest("spine03",Vector3.RIGHT,.15*crouch+.025*sin(idle*1.16))
	rotate_rest("spine02",Vector3.UP,-.07*wave)
	rotate_rest("neck01",Vector3.UP,clampf(angle,-.6,.6)*.65)
	rotate_rest("head",Vector3.RIGHT,-clampf(float(room.pitch),-.8,.75)*.54+.012*sin(idle*.83))
	for side in ["R","L"]:
		var s:=1. if side=="R" else -1.
		rotate_rest("upperleg01_"+side,Vector3.RIGHT,(-1.20 if seated else -.98)*crouch+s*wave*.51)
		rotate_rest("lowerleg01_"+side,Vector3.RIGHT,(1.72 if seated else 1.85)*crouch+maxf(-s*wave,0.)*.51)
		rotate_rest("foot_"+side,Vector3.RIGHT,-.81*crouch)
		rotate_rest("upperarm01_"+side,Vector3.RIGHT,-s*wave*.39+.063*crouch+.015*sin(idle*1.31+s))
		rotate_rest("lowerarm01_"+side,Vector3.RIGHT,-.07-.46*crouch)
	if target is Vector3:hand_to(target)
	elif room.props.held:hand_to(room.props.held.global_position)
	elif room.hands.engaged:hand_to(room.hands.last_wrist)
