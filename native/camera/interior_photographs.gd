extends RefCounted

# Photograph the playable room with its own shutter, lighting and film gate.
func run(t,room) -> void:
	room.start_play()
	room.set_mode("study")
	room.clockwork.data.speed=0
	room.command("quality_2")
	var views:=[
		["51-room",Vector3(2.17,1.46,2.06),Vector3(-.56,1.02,-1.49),58.,942.,false],
		["52-linen",Vector3(.48,1.22,-.47),Vector3(-1.32,.79,-2.10),50.,906.,false],
		["53-desk",Vector3(.79,1.31,-.37),Vector3(1.99,1.19,-2.48),47.,1092.,false],
		["54-warm-lamp",Vector3(-.76,1.07,-.69),Vector3(-2.35,.93,-2.44),43.,1261.,true],
		["55-window-seat",Vector3(1.02,1.41,2.07),Vector3(-2.70,1.35,.11),52.,1119.,true]
	]
	for v in views:
		room.clockwork.set_minute(v[4])
		room.s.hour=room.clockwork.band(v[4])
		room.s.lamp=v[5]
		room.set_lamp()
		room.apply_hour()
		room.camera.global_position=v[1]
		room.camera.look_at(v[2])
		room.camera.fov=v[3]
		await t.settle(12)
		await room.take_photo()
		var files:PackedStringArray=room.state.photo_files()
		if files.is_empty():t.check(false,"interior shutter saved "+v[0]);continue
		var record:Dictionary=room.s.shots[files[0]]
		var src:String=ProjectSettings.globalize_path(room.state.photo_dir.path_join(files[0]))
		var result:=DirAccess.copy_absolute(src,t.target_dir.path_join(v[0]+".jpg"))
		t.check(result==OK and int(record.samples)==48 and maxi(record.width,record.height)==1920,"room film, 48 samples at 1920 pixels: "+v[0])
