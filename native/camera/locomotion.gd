extends RefCounted
## Physics owns body and collision. The rendered eye interpolates between the
## two latest ticks while mouse look stays immediate.
const STEP_LENGTH := .61
var previous_eye := Vector3.ZERO
var current_eye := Vector3.ZERO
var previous_feet := Vector3.ZERO
var current_feet := Vector3.ZERO
var previous_roll := 0.0
var current_roll := 0.0
var initialized := false
var gait := 0.0
var breath := 0.0
var hand_sway := 0.0
var actual_velocity:=Vector3.ZERO
var weight_transfer:=Vector3.ZERO
var last_yaw:=0.
var turn_rate:=0.
var banking:=0.
var eye_probe := SphereShape3D.new()

func _init() -> void:
	eye_probe.radius = .072

func reset() -> void:
	initialized = false
	gait = 0.0
	hand_sway = 0.0
	actual_velocity=Vector3.ZERO
	weight_transfer=Vector3.ZERO
	turn_rate=0.
	banking=0.

func feet() -> Vector3:
	return previous_feet.lerp(current_feet, Engine.get_physics_interpolation_fraction())

func obstructed_offset(game, start: Vector3, offset: Vector3) -> Vector3:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = eye_probe
	query.transform = Transform3D(Basis.IDENTITY, start)
	query.motion = offset
	query.exclude = [game.player.get_rid()]
	if is_instance_valid(game.props.held):
		query.exclude.append(game.props.held.get_rid())
	var safe: PackedFloat32Array = game.get_world_3d().direct_space_state.cast_motion(query)
	return offset * safe[0] if safe.size() == 2 else offset

func step(game, dt: float, from_physics: bool) -> void:
	var position: Vector3 = game.player.global_position
	var continuous := from_physics and initialized and current_feet.distance_squared_to(position) < .19
	var grounded:bool=game.player.is_on_floor() and game.mode!="photo"
	var yaw:float=game.yaw
	var velocity:=Vector3.ZERO
	if continuous and grounded and dt>.00001:
		# Use distance the collider actually moved, not intended velocity.
		velocity=(position-current_feet)/dt
		velocity.y=0.
	var stride:=clampf(velocity.length()/1.65,0.,1.35)
	var f:=1.-exp(-dt*(11. if stride>gait else 16.))
	gait=lerpf(gait,stride,f)
	if continuous:
		var acceleration:=(velocity-actual_velocity)/maxf(dt,.001)
		var lag:=(-acceleration*.00056).limit_length(.007)
		lag.y=-minf(.003,acceleration.length()*.00017)
		weight_transfer=weight_transfer.lerp(lag,1.-exp(-dt*13.))
		var angular_speed:=clampf(angle_difference(last_yaw,yaw)/maxf(dt,.001),-2.8,2.8)
		turn_rate=lerpf(turn_rate,angular_speed,1.-exp(-dt*11.))
	else:
		weight_transfer=Vector3.ZERO
		turn_rate=0.
	last_yaw=yaw
	actual_velocity=velocity
	breath=fmod(breath+dt*1.52,TAU)
	var phase: float = game.foot_phase
	var lateral := (cos(phase) * .011 * gait)
	var rise := (sin(phase * 2.0 - .3) * .0075 * gait)
	var right := Vector3.RIGHT.rotated(Vector3.UP, yaw)
	var lateral_speed := velocity.dot(right)
	var sway := clampf(lateral_speed * .0024, -.004, .004)
	hand_sway = lerpf(hand_sway, sway, f)
	var base:Vector3 = position + Vector3.UP * (game.head_height + game.camera_lift)
	var offset := Vector3.UP * (rise + sin(breath) * .0019)
	offset += right * (lateral - hand_sway)
	offset+=weight_transfer
	# Keep yaw entirely on the mouse. The small banking term fades at rest.
	var roll_target:=deg_to_rad(clampf(.27*gait*cos(phase)-lateral_speed*.11-turn_rate*.061*minf(gait,1.),-.46,.46))
	banking=move_toward(banking,roll_target,deg_to_rad(5.4)*dt) if continuous else 0.
	var roll:=banking
	var gain:float=[0.,.45,1.][game.s.head_motion]
	offset*=gain
	roll*=gain
	if game.mode == "photo":
		offset = Vector3.ZERO
		roll = 0.0
	if game.lean.length_squared() > .000001:
		offset += obstructed_offset(game, base, game.lean)
	var eye:=base+offset
	previous_eye = current_eye if continuous else eye
	previous_feet = current_feet if continuous else position
	previous_roll = current_roll if continuous else roll
	current_eye = eye
	current_feet = position
	current_roll = roll
	initialized = true
	game.camera.global_position = eye
	game.camera.rotation = Vector3(game.pitch, game.yaw, roll)

func draw_view(game) -> void:
	if not initialized:
		return
	var blend := Engine.get_physics_interpolation_fraction()
	game.camera.global_position = previous_eye.lerp(current_eye, blend)
	game.camera.rotation = Vector3(game.pitch, game.yaw, lerpf(previous_roll, current_roll, blend))
