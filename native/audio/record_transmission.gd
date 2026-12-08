extends Node
## Local record acoustics. One native low-pass with ordinary Room routing.
## Reference ideas: GigaAudio-Godot (occlusion) and Danikakes/spatial_audio_player_3d
## (sound paths around corners). No addon or source copied.
const BUS:="AfterlightRecordTransmission"
const PORTAL:=Vector3(3.26,1.30,-1.145)
const SAMPLE_STEP:=.125
const DIRECT:=0.
const PORTAL_LEAK:=.54
const SOLID:=1.
const OPEN_HZ:=19000.
const BLOCKED_HZ:=930.
const MAX_LOSS_DB:=14.

var room
var emitter:AudioStreamPlayer3D
var filter:AudioEffectLowPassFilter
var bus:=-1
var bus_name:StringName
var parent_bus:StringName
var query:=PhysicsRayQueryParameters3D.new()
var pending:=0.
var transmission:=0.
var goal:=0.
var active:=false
var last_rays:=0

func attach(game,source:AudioStreamPlayer3D) -> void:
	room=game
	emitter=source
	name="RecordTransmission"
	parent_bus=emitter.bus
	bus=AudioServer.get_bus_count()
	AudioServer.add_bus()
	bus_name=StringName("%s_%d"%[BUS,get_instance_id()])
	AudioServer.set_bus_name(bus,bus_name)
	filter=AudioEffectLowPassFilter.new()
	filter.cutoff_hz=OPEN_HZ
	AudioServer.add_bus_effect(bus,filter)
	# Godot audio busses only send to a bus to their left.
	AudioServer.set_bus_send(bus,parent_bus)
	AudioServer.set_bus_effect_enabled(bus,0,false)
	emitter.bus=AudioServer.get_bus_name(bus)
	query.collision_mask=1
	query.collide_with_areas=false

func blocked(space:PhysicsDirectSpaceState3D,a:Vector3,b:Vector3) -> bool:
	if a.distance_squared_to(b)<.0001:return false
	query.from=a
	query.to=b
	last_rays+=1
	return not space.intersect_ray(query).is_empty()

func sample(space:PhysicsDirectSpaceState3D,source:Vector3,ear:Vector3,exclude:Array[RID]) -> float:
	# Normal game uses a direct ray. For a wall hit, only this one known
	# portal is considered: do not scan the house or build an acoustic graph.
	last_rays=0
	query.exclude=exclude
	if not blocked(space,source,ear):return DIRECT
	if source.x<PORTAL.x and ear.x>PORTAL.x and not blocked(space,source,PORTAL) and not blocked(space,PORTAL,ear):
		return PORTAL_LEAK
	return SOLID

static func cutoff(amount:float) -> float:
	return exp(lerpf(log(OPEN_HZ),log(BLOCKED_HZ),clampf(amount,0.,1.)))

static func gain_db(amount:float) -> float:
	return -MAX_LOSS_DB*clampf(amount,0.,1.)

func mix(delta:float) -> void:
	bus=AudioServer.get_bus_index(bus_name)
	if bus<0:return
	var alpha:=1.-exp(-delta*(16. if goal<transmission else 11.))
	transmission=lerpf(transmission,goal,alpha)
	if absf(transmission-goal)<.005:transmission=goal
	var enabled:=transmission>.009
	if enabled:
		filter.cutoff_hz=cutoff(transmission)
		AudioServer.set_bus_volume_db(bus,gain_db(transmission))
	elif active:
		filter.cutoff_hz=OPEN_HZ
		AudioServer.set_bus_volume_db(bus,0.)
	if active!=enabled:
		AudioServer.set_bus_effect_enabled(bus,0,enabled)
		active=enabled

func _physics_process(delta:float) -> void:
	if not room.ready_for_play:return
	if not emitter.playing or not room.s.sound or not room.entered:
		if active:
			transmission=0.
			goal=0.
			mix(delta)
		pending=0.
		last_rays=0
		return
	pending-=delta
	if pending<=0.:
		pending=SAMPLE_STEP
		var ear:Vector3=room.camera.global_position
		var source:=emitter.global_position
		if ear.distance_squared_to(source)<emitter.max_distance*emitter.max_distance:
			goal=sample(emitter.get_world_3d().direct_space_state,source,ear,[room.player.get_rid()])
		else:
			last_rays=0
			goal=SOLID
	if not is_equal_approx(goal,transmission) or (not active and goal>.01):mix(delta)

func _exit_tree() -> void:
	if is_instance_valid(emitter) and emitter.bus==bus_name:emitter.bus=parent_bus
	if bus_name==&"":return
	var owned:=AudioServer.get_bus_index(bus_name)
	if owned>=0 and AudioServer.get_bus_effect_count(owned)>0 and AudioServer.get_bus_effect(owned,0)==filter:
		AudioServer.remove_bus(owned)
