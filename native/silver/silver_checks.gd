extends RefCounted
func key(room,k:int,v:=true) -> void:
	var e:=InputEventKey.new()
	e.physical_keycode=k
	e.pressed=v
	room._unhandled_input(e)
func expose(t,room) -> void:
	key(room,KEY_F)
	while room.saving_photo:await t.settle(1)
func bench(t,room,m) -> void:
	await t.face(Vector3(.69,.015,1.75),m.to_global(Vector3(0,.088,0)))
	await t.settle(12)
func run(t,room) -> void:
	room.start_play()
	room.command("quality_0")
	var m=room.rolls
	var previous:int=room.photo_count
	await bench(t,room,m)
	print("QA SILVER at=",m.global_position," person=",room.player.global_position," aim=",room.action_id)
	t.check(room.action_id=="film_tank","physical daylight tank can be picked beside the enlarger's trays")
	if room.action_id!="film_tank":return
	key(room,KEY_E)
	key(room,KEY_2)
	key(room,KEY_E)
	t.check(m.phase()=="camera" and m.current.stock==1 and m.current.ready,"a new 400-speed cartridge latches ready at frame one")
	key(room,KEY_P)
	await t.face(Vector3(-.43,.015,.98),Vector3(-3.17,1.63,-.12))
	await expose(t,room)
	t.check(m.current.frames.size()==1 and room.photo_count==previous and not m.current.ready,"latent exposure is stored without publishing in the instant album")
	key(room,KEY_F)
	t.check(not room.saving_photo and m.current.frames.size()==1,"shutter interlock holds until advance or deliberate double exposure")
	key(room,KEY_Y)
	await t.face(Vector3(1.72,.015,-.61),Vector3(1.80,1.27,-2.50))
	await expose(t,room)
	t.check(m.current.frames.size()==1 and m.current.frames[0].files.size()==2 and m.current.frames[0].double,"two different physical views share a silver exposure")
	key(room,KEY_X)
	await t.face(Vector3(-.40,.015,.31),Vector3(-1.10,.85,-1.8))
	await expose(t,room)
	key(room,KEY_U)
	t.check(m.phase()=="sealed" and m.current.frames.size()==2,"partial roll can be rewound after two frames")
	key(room,KEY_P)
	await bench(t,room,m)
	key(room,KEY_E)
	key(room,KEY_R)
	key(room,KEY_E)
	key(room,KEY_G)
	await t.get_tree().create_timer(6.49).timeout
	key(room,KEY_G,false)
	t.check(m.phase()=="bath" and m.current.turns>=2 and m.current.dose>4.,"physical inversions, bath temperature and time influence the recorded development")
	await t.shot("48-inversion-tank")
	key(room,KEY_E)
	var end:=Time.get_ticks_msec()+15000
	while m.data.library.is_empty() and Time.get_ticks_msec()<end:await t.settle(1)
	t.check(m.data.library.size()==1 and m.showing and room.photo_count==previous+2,"fixing produces both room photographs and a printable contact sheet")
	if m.data.library.is_empty():return
	var entry:Dictionary=m.data.library[0]
	var first:Dictionary=entry.frames[0]
	t.check(FileAccess.file_exists(m.progress_dir(entry,"negative-strip.jpg")) and FileAccess.file_exists(m.progress_dir(entry,first.negative)) and FileAccess.file_exists(room.state.photo_dir.path_join(first.positive)),"archival negative, proof and individual Exif file are present")
	t.check(room.post.candidates(0).size()>=1 and room.s.shots[first.positive].silver.double,"window subject and two-exposure provenance survive the entire darkroom workflow")
	await t.shot("49-contact-proof")
	key(room,KEY_V)
	await t.shot("50-silver-negatives")
	key(room,KEY_RIGHT)
	key(room,KEY_ENTER)
	await t.settle(5)
	t.check(room.mode=="lab" and room.atelier.lab.d.slot==room.atelier.Story.CUSTOM and room.atelier.data.chosen_file==entry.frames[1].positive,"selected contact frame physically enters the enlarger workflow")
