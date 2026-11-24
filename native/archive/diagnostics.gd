extends RefCounted
# Uses the production ray, hands, physics, developing tray, monitor and disk paths.
const Story=preload("res://archive/ferry_story.gd")
var tester
var room
var station

func key(k:int,pressed:=true) -> void:
	var event:=InputEventKey.new()
	event.physical_keycode=k
	event.keycode=k
	event.pressed=pressed
	Input.parse_input_event(event)
	await room.get_tree().process_frame
	if pressed:await key(k,false)

func look(at:Vector3,target:Vector3) -> void:
	await tester.face(at,target)
	await room.get_tree().physics_frame
	room.update_target()

func delay(t:float) -> void:
	await room.get_tree().create_timer(t).timeout

func collect(slot:int) -> void:
	var inspect=station.inspection
	tester.check(room.mode=="inspect" and inspect.slot==slot,"inspect physical evidence "+str(slot))
	if room.mode!="inspect":return
	await key(KEY_E)
	tester.check(not slot in station.data.found,"hidden negative requires turning/opening "+str(slot))
	await key(KEY_SPACE)
	await delay(.68)
	await key(KEY_E)
	tester.check(slot in station.data.found,"collected individual film "+str(slot))
	if slot==1:await tester.shot("08-record-sleeve")
	await key(KEY_ESCAPE)
	tester.check(room.mode=="play","return evidence to room "+str(slot))

func run(parent,game) -> void:
	tester=parent
	room=game
	station=room.atelier
	room.start_play()
	room.s.quality=1
	room.configure_quality()
	await look(Vector3(1.21,.02,1.39),station.STATION+Vector3(0,1.03,0))
	tester.check(room.action_id=="darkroom","player ray reaches enlarger bench")
	await tester.shot("07-enlarger-bench")
	await look(Vector3(1.08,.02,-1.18),station.drawer.position+Vector3(0,.008,.18))
	tester.check(room.action_id=="archive_drawer","desk drawer has reachable physical handle")
	room.interact()
	await delay(.58)
	tester.check(station.drawer_fraction>.99 and station.packet.collision_layer==1,"drawer exposes negative packet and collision")
	await look(Vector3(1.08,.02,-1.19),station.packet.global_position)
	tester.check(room.action_id=="negative_packet","negative packet can be picked from open drawer")
	room.interact()
	await collect(0)
	await look(Vector3(1.94,.02,.97),station.RECORD_AT)
	tester.check(room.action_id=="record_sleeve","player ray reaches displayed record sleeve")
	room.interact()
	await collect(1)
	var book:RigidBody3D=room.props.loose["靛蓝速写本"]
	await look(Vector3(-1.56,.02,1.55),book.position)
	room.interact()
	tester.check(room.props.held==book,"player holds marked sketchbook")
	await key(KEY_R)
	await collect(2)
	var lab=station.lab
	for i in 3:
		await look(Vector3(1.21,.02,1.39),station.STATION+Vector3(0,1.03,0))
		room.interact()
		tester.check(room.mode=="lab" and station.shade.visible and station.safety.light_energy>1,"blackout and safelight "+str(i))
		if room.mode!="lab" or lab.d.is_empty() or not i in station.data.found:return
		lab.act("slot:"+str(i))
		lab.act("loupe")
		lab.act("test")
		lab.act("test:1")
		var target:=Story.reference_settings(i)
		while absf(lab.d.focus-target.z)>=1.9:lab.act("focus+" if lab.d.focus<target.z else "focus-")
		while absf(lab.d.seconds-target.x)>=.9:lab.act("time+" if lab.d.seconds<target.x else "time-")
		while absf(lab.d.grade-target.y)>=.4:lab.act("grade+" if lab.d.grade<target.y else "grade-")
		if i==1:
			await tester.settle(4)
			await tester.shot("09-test-strip")
			lab.close()
			room.interact()
			tester.check(lab.d.tested and lab.d.focus==target.z,"print settings resume after leaving bench")
		lab.act("advance")
		await delay(2.7)
		tester.check(lab.d.stage==1,"enlarger exposes photographic paper "+str(i))
		lab.agitating=true
		var until:=Time.get_ticks_msec()+9000
		while lab.d.bath<.98 and Time.get_ticks_msec()<until:await room.get_tree().process_frame
		lab.agitating=false
		lab.act("advance")
		tester.check(lab.d.stage==2,"developer and fixation "+str(i))
		if i==2:await tester.shot("10-developed-night")
		lab.act("advance")
		while lab.saving:await room.get_tree().process_frame
		tester.check(room.mode=="play" and not station.shade.visible and station.rack.has(i),"real print is hung and lights restored "+str(i))
	await look(Vector3(1.22,.02,1.43),station.bench.to_global(Vector3(0,1.96,-.145)))
	await tester.shot("11-print-gallery")
	await look(Vector3(1.23,.02,-1.12),room.vec(room.meta.screenView.lookAt))
	room.interact()
	await key(KEY_F)
	tester.check(room.terminal.page==room.terminal.Page.ARCHIVE,"monitor opens archive application")
	await key(KEY_SPACE)
	await key(KEY_RIGHT)
	await key(KEY_SPACE)
	tester.check(station.data.order==[1,0,2],"curation changes the physical print sequence")
	await key(KEY_ENTER)
	var deadline:=Time.get_ticks_msec()+5000
	while station.data.edition<1 and Time.get_ticks_msec()<deadline:await room.get_tree().process_frame
	tester.check(station.data.edition==1 and FileAccess.file_exists(station.photo_folder.path_join(station.data.sheet)),"export curatorial edition from monitor")
	await tester.shot("12-curate-monitor")
	room.leave_computer()
	station.sheets.open(true)
	station.sheets.activate("sheet")
	await tester.settle(5)
	await tester.shot("13-last-ferry-edition")
	station.sheets.close()
	var stored=room.Memory.new()
	stored.restore()
	var restored:=Story.normalize(stored.data.archive)
	tester.check(restored.found.size()==3 and restored.prints.size()==3 and restored.order==[1,0,2] and restored.edition==1,"archive, editions, and order survive loading disk save")
