extends SceneTree
## Standalone smoke: --headless --path native --script res://camera/locomotion_checks.gd.
## No game saves, input, visual scene or audio are involved.
class Rig extends Node3D:
	var player:=CharacterBody3D.new()
	var camera:=Camera3D.new()
	var mode:="play"
	var yaw:=0.
	var pitch:=0.
	var head_height:=1.59
	var camera_lift:=0.
	var foot_phase:=0.
	var lean:=Vector3.ZERO
	var s:={"head_motion":2}
	var motion=preload("res://camera/locomotion.gd").new()

	func box(at:Vector3,dimensions:Vector3) -> void:
		var body:=StaticBody3D.new()
		var collision:=CollisionShape3D.new()
		collision.shape=BoxShape3D.new()
		collision.shape.size=dimensions
		body.add_child(collision)
		add_child(body)
		body.position=at

	func prepare() -> void:
		box(Vector3(0.,-.1,0.),Vector3(8.,.2,9.))
		box(Vector3(.46,1.,0.),Vector3(.12,2.,9.))
		var shape:=CollisionShape3D.new()
		shape.shape=CapsuleShape3D.new()
		shape.shape.height=1.66
		shape.shape.radius=.18
		shape.position.y=.83
		player.add_child(shape)
		add_child(player)
		player.position.y=.01
		add_child(camera)

	func move(x:float,z:float) -> void:
		var dt:=1./float(Engine.physics_ticks_per_second)
		var prev:=player.position
		player.velocity=Vector3(x,-.36,z)
		player.move_and_slide()
		foot_phase=fposmod(foot_phase+Vector2(player.position.x-prev.x,player.position.z-prev.z).length()*PI/motion.STEP_LENGTH,TAU)
		motion.step(self,dt,true)

func _initialize() -> void:call_deferred("_run")

func _run() -> void:
	var rig:=Rig.new()
	root.add_child(rig)
	rig.prepare()
	var failures:Array[String]=[]
	for i in 8:
		await physics_frame
		rig.move(0.,0.)
	if not rig.player.is_on_floor():failures.append("floor never engaged")
	var peak_mm:=0.
	var peak_roll:=0.
	var peak_rate:=0.
	var last:=float(rig.motion.current_roll)
	var first_gait:=0.
	var braking_mm:=0.
	var gaze_angle_error:=0.
	for i in 86:
		await physics_frame
		if i==22:rig.yaw=PI*.58
		var z:=-minf(i*.20,1.65) if i<37 else -maxf(0.,1.65-(i-36)*.25)
		rig.move(0.,z)
		if i==3:first_gait=rig.motion.gait
		if i in [40,41,42]:braking_mm=maxf(braking_mm,-rig.motion.weight_transfer.z*1000.)
		gaze_angle_error=maxf(gaze_angle_error,absf(angle_difference(rig.camera.rotation.y,rig.yaw)))
		peak_mm=maxf(peak_mm,rig.motion.weight_transfer.length()*1000.)
		peak_roll=maxf(peak_roll,absf(rad_to_deg(rig.motion.current_roll)))
		peak_rate=maxf(peak_rate,absf(rad_to_deg(rig.motion.current_roll-last))*Engine.physics_ticks_per_second)
		last=rig.motion.current_roll
	if first_gait<=0. or first_gait>=.6 or braking_mm<.5:failures.append("startup or stop weight did not ease")
	if peak_mm<1. or peak_mm>8. or peak_roll>.461 or peak_rate>7.5:failures.append("weight or banking left comfort envelope")
	if gaze_angle_error>.001:failures.append("turn changed mouse yaw")
	var rest:Vector3=rig.motion.current_eye-rig.player.position-Vector3.UP*rig.head_height
	if rig.motion.gait>.003 or absf(rest.x)>.001 or absf(rest.z)>.001 or absf(rest.y)>.0022:failures.append("stationary offset did not settle")
	var wall_started:=false
	var angle_before_wall:=rig.foot_phase
	for i in 48:
		await physics_frame
		rig.move(1.65,0.)
		if i==31:
			angle_before_wall=rig.foot_phase
			wall_started=rig.player.get_slide_collision_count()>0
	if not wall_started or absf(angle_difference(angle_before_wall,rig.foot_phase))>.003 or rig.motion.actual_velocity.length()>.005 or rig.motion.gait>.003:
		failures.append("blocked wall movement still generated footsteps")
	var wall_gait:float=rig.motion.gait
	rig.s.head_motion=0
	await physics_frame
	rig.move(0.,-.85)
	var still:Vector3=rig.motion.current_eye-rig.player.position-Vector3.UP*rig.head_height
	if still.length()>.0001 or absf(rig.motion.current_roll)>.0001:failures.append("motion off did not suppress camera embellishments")
	print("QA LOCOMOTION start_gait=",snappedf(first_gait,.001)," max_weight_mm=",snappedf(peak_mm,.01)," brake_mm=",snappedf(braking_mm,.01)," peak_roll_deg=",snappedf(peak_roll,.001)," max_roll_deg_per_second=",snappedf(peak_rate,.001)," rest_offset_mm=",rest*1000.," wall_gait=",wall_gait," yaw_error_rad=",gaze_angle_error)
	for failure in failures:push_error(failure)
	rig.queue_free()
	await process_frame
	if failures.is_empty():print("LOCOMOTION CHECKS PASS")
	quit(0 if failures.is_empty() else 1)
