extends RefCounted
## Source or packaged: --headless -- --qa --record-transmission-check
## Uses actual house fixtures, an isolated QA save and the native mixer.

func settle(tree:SceneTree) -> void:
	await tree.physics_frame
	await tree.physics_frame

func run(t,room) -> void:
	var tree:SceneTree=room.get_tree()
	var audio=room.get_node("RecordTransmission")
	audio.set_physics_process(false)
	t.check(room.music.bus==AudioServer.get_bus_name(audio.bus),"only record stream routes through private bus")
	t.check(AudioServer.get_bus_send(audio.bus)==&"Room","private bus retains existing mix and master mute")
	t.check(room.ambient.bus==&"Room","bedroom ambience not filtered")
	var source:Vector3=room.music.global_position
	var bedroom:=Vector3(2.30,1.51,.47)
	var across:=Vector3(4.23,1.55,-1.47)
	var space:PhysicsDirectSpaceState3D=room.get_world_3d().direct_space_state
	var excludes:Array[RID]=[room.player.get_rid()]
	room.home.move_leaf("door",1.)
	await settle(tree)
	var near_clear:float=audio.sample(space,source,bedroom,excludes)
	t.check(near_clear==0. and audio.last_rays==1,"same-room direct sound uses one ray")
	var at_open:float=audio.sample(space,source,across,excludes)
	print("RECORD AUDIO A/B direct=",near_clear," open=",at_open," rays=",audio.last_rays)
	t.check(at_open==audio.PORTAL_LEAK and audio.last_rays==3,"open doorway carries a bent path through the actual house collision")
	room.home.move_leaf("door",0.)
	await settle(tree)
	var at_closed:float=audio.sample(space,source,across,excludes)
	print("RECORD AUDIO A/B closed=",at_closed," rays=",audio.last_rays)
	t.check(at_closed==audio.SOLID and audio.last_rays<=3,"closed wooden door blocks the path using its actual collider")
	audio.goal=at_open
	var before:float=audio.transmission
	audio.mix(1./60.)
	t.check(audio.transmission>before and audio.transmission<audio.goal,"mix ramps rather than snapping on a doorway frame")
	for i in 72:audio.mix(1./60.)
	var open_hz:float=audio.filter.cutoff_hz
	var open_db:=AudioServer.get_bus_volume_db(audio.bus)
	audio.goal=at_closed
	for i in 72:audio.mix(1./60.)
	var closed_hz:float=audio.filter.cutoff_hz
	var closed_db:=AudioServer.get_bus_volume_db(audio.bus)
	t.check(AudioServer.is_bus_effect_enabled(audio.bus,0) and closed_hz<open_hz*.55 and closed_db<open_db-4.,"door closure lowers real mixer cutoff and level")
	audio.goal=near_clear
	for i in 72:audio.mix(1./60.)
	t.check(not AudioServer.is_bus_effect_enabled(audio.bus,0) and is_zero_approx(AudioServer.get_bus_volume_db(audio.bus)),"unoccluded signal bypasses the effect")
	print("RECORD AUDIO MIX open=",open_hz,"Hz ",open_db,"dB; closed=",closed_hz,"Hz ",closed_db,"dB")
	room.home.move_leaf("door",1.)
	await settle(tree)
	var begin:=Time.get_ticks_usec()
	var max_rays:=0
	for i in 720:
		audio.sample(space,source,across,excludes)
		max_rays=maxi(max_rays,audio.last_rays)
	var cost:=float(Time.get_ticks_usec()-begin)/720.
	print("RECORD AUDIO COST max_rays/query=",max_rays," mean_us/query=",cost," simulated 8 Hz main-thread ms/s=",cost*.008)
	t.check(max_rays==3,"hard cap of three collision rays per 8 Hz sample")
	t.check(audio.SAMPLE_STEP>=.125,"8 Hz maximum sampling")
	room.entered=true
	room.camera.global_position=across
	room.music.play()
	audio.set_physics_process(true)
	await tree.create_timer(.72).timeout
	t.check(room.music.playing and audio.last_rays==3 and audio.transmission>.5,"normal physics heartbeat filters the playing record from the hall")
	room.music.stop()
	await settle(tree)
	t.check(audio.last_rays==0 and not AudioServer.is_bus_effect_enabled(audio.bus,0),"stopping playback releases the filter and performs no more rays")
	var old_bus=room.music.bus
	audio.queue_free()
	await tree.process_frame
	await tree.process_frame
	t.check(AudioServer.get_bus_index(old_bus)<0 and room.music.bus==&"Room","private bus cleaned up and parent routing restored")
