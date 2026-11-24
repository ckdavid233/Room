extends RefCounted

func key(room,k:int) -> void:
	var e:=InputEventKey.new()
	e.physical_keycode=k
	e.pressed=true
	room._unhandled_input(e)

func frame(t,room,m) -> void:
	var at:Vector3=m.model.global_position+Vector3.UP*.052
	await t.face(Vector3(-2.37,.01,.96),at)
	room.field_camera.profile.mm=80.
	room.field_camera.sync()
	room.field_camera.autofocus(1.)
	await t.settle(2)

func run(t,room) -> void:
	room.start_play()
	room.command("quality_0")
	var m=room.visitor
	room.clockwork.data.speed=0
	await t.face(Vector3(-2.09,.01,.71),m.pick.global_position)
	await t.settle(9)
	print("QA FEEDER hopper=",m.pick.global_position," aim=",room.action_id," direct=",room.action_body)
	t.check(room.action_id=="bird_feeder","the indoor hopper can be reached without aiming through the glass")
	if room.action_id!="bird_feeder":return
	key(room,KEY_E)
	t.check(m.state.grain==8 and m.kernels.visible_instance_count==64,"refilling the hopper increases the physical millet in the outdoor dish")
	room.tape.dock()
	key(room,KEY_V)
	var until:=Time.get_ticks_msec()+18000
	while m.phase!="perched" and Time.get_ticks_msec()<until:await t.settle(1)
	t.check(m.phase=="perched" and m.state.visits>=1 and not m.wings[0].visible,"daytime visitor flew in from the actual birch and folded both flight wings")
	if m.phase!="perched":return
	key(room,KEY_P)
	await frame(t,room,m)
	print("QA BIRD sight=",m.field(room.camera)," lens=",room.field_camera.readout()," phase=",m.phase," grips=",room.drapes.grips[0].position," ",room.drapes.grips[1].position)
	key(room,KEY_F)
	while room.saving_photo:await t.settle(1)
	t.check(m.state.frames.has("0"),"a photographed perched visitor becomes a dated field observation")
	await t.get_tree().create_timer(.37).timeout
	await t.shot("56-sparrow-perched")
	until=Time.get_ticks_msec()+6500
	while not m.feeding and Time.get_ticks_msec()<until:await t.settle(1)
	await frame(t,room,m)
	key(room,KEY_F)
	while room.saving_photo:await t.settle(1)
	var occlusion:Dictionary=m.field(room.camera)
	room.drapes.settle(1,1.)
	await t.get_tree().create_timer(1.31).timeout
	t.check(not occlusion.is_empty() and m.field(room.camera).is_empty(),"drawing the real linen between the lens and feeder prevents photographic identification")
	room.drapes.settle(1,0.)
	await t.get_tree().create_timer(1.3).timeout
	t.check(m.state.frames.has("1") and int(m.state.grain)<8,"the bird actually pecks millet and a feeding frame is distinct")
	key(room,KEY_V)
	t.check(not m.latest_call().is_empty(),"a real room-bus recording contains the visitor's spatial call")
	room.air.toggle_vent()
	await t.settle(8)
	await frame(t,room,m)
	key(room,KEY_F)
	while room.saving_photo:await t.settle(1)
	t.check(m.state.frames.has("2") and m.wings[0].visible,"the startled visitor opens its primaries and the shutter records flight")
	key(room,KEY_P)
	await t.face(Vector3(-2.09,.01,.71),m.pick.global_position)
	key(room,KEY_T)
	await t.settle(4)
	t.check(room.mode=="bird_notes" and m.photos.size()==3 and m.photos.all(func(tex):return tex!=null),"field notebook displays all three actual photographs")
	await t.shot("57-field-notebook")
	key(room,KEY_V)
	t.check(room.tape.player.playing,"field notebook replays the recorded WAV")
	key(room,KEY_T)
	room.clockwork.set_minute(1320)
	room.apply_hour()
	await t.settle(5)
	t.check(not m.model.visible and m.field(room.camera).is_empty(),"the visitor retires at night and cannot be identified through a dark window")
	var memory=room.Memory.new()
	memory.restore()
	t.check(memory.data.bird.frames.size()==3,"photographic field notes survive closing the room")
