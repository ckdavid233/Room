extends RefCounted

func frame_delay(room,count:int) -> void:
	for i in count:await room.get_tree().process_frame

func paper(lab) -> Image:
	var gate:=SubViewport.new()
	gate.disable_3d=true
	gate.size=Vector2i(300,200)
	lab.add_child(gate)
	var rect:TextureRect=lab.coated_paper(gate)
	rect.size=Vector2(gate.size)
	rect.texture=lab.film.texture
	rect.material=lab.film.material.duplicate()
	lab.apply_material(rect,0,1.)
	gate.render_target_update_mode=SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var img:=gate.get_texture().get_image()
	gate.queue_free()
	return img

func run(t,room) -> void:
	var gate:=SubViewport.new()
	gate.size=Vector2i(192,96)
	gate.disable_3d=true
	gate.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	room.add_child(gate)
	# Asymmetric RGB patch chart detects orientation and sRGB errors, including
	# channel permutations which a flat grey reference would not reveal.
	var palette:=[Color("#5e7594"),Color("#c6a37a"),Color("#a34551"),Color("#344636")]
	var rects:Array[ColorRect]=[]
	for i in 4:
		var rect:=ColorRect.new()
		rect.position=Vector2((i%2)*96,(i/2)*48)
		rect.size=Vector2(96,48)
		rect.color=palette[i]
		gate.add_child(rect)
		rects.append(rect)
	await frame_delay(room,5)
	var ref:=gate.get_texture().get_image()
	var film=room.film
	var print_:Image=await film.expose(gate,6)
	var diff:=0.
	for i in 4:
		var p:=Vector2i((i%2)*96+46,(i/2)*48+23)
		var a:=print_.get_pixelv(p)
		var b:=ref.get_pixelv(p)
		diff=maxf(diff,maxf(absf(a.r-b.r),maxf(absf(a.g-b.g),absf(a.b-b.b))))
	t.check(diff<.012,"native film gate matches RGB chart and orientation within three 8-bit levels")
	var old:=OS.get_cmdline_user_args().has("--legacy-film")
	t.check(film.method==("local fallback" if old else "renderer"),"expected compute device reads film")
	t.check(film.readbacks==(6 if old else 1),"static six-sample proof uses expected readback count")
	# Render one genuinely dark frame followed by white frames. The midpoint of
	# black and white in linear light is about sRGB .735, never .50.
	for r in rects:r.color=Color.BLACK
	await frame_delay(room,4)
	var temporal:Image=await film.expose(gate,8,func(done:int,_total:int):
		if done==4:
			for r in rects:r.color=Color.WHITE)
	var val:=temporal.get_pixel(46,23).r
	t.check(absf(val-.735)<.065,"temporal exposure averages distinct frames in linear light")
	print("QA FILM chart_error=",diff," temporal_half=",val," backend=",film.method)
	gate.queue_free()
	room.start_play()
	room.s.quality=1
	room.configure_quality()
	room.set_mode("photo")
	await t.face(Vector3(.96,.02,.93),Vector3(-1.42,.91,-1.99))
	var optics=room.field_camera
	var old_mm:float=optics.profile.mm
	optics.zoom(1,false)
	optics.action(KEY_TAB)
	optics.action(KEY_BRACKETRIGHT)
	optics.action(KEY_M)
	optics.zoom(1,true)
	t.check(optics.locked and optics.physical.frustum_focal_length>old_mm and optics.physical.exposure_multiplier>1.2 and optics.physical.exposure_aperture==2.,"physical focal length, aperture, focus lock and exposure compensation")
	for i in 3:optics.action(KEY_B)
	t.check(room.env.adjustment_enabled and room.env.adjustment_color_correction is Texture3D,"film stock enables native 3D colour correction LUT")
	room.take_photo()
	var until:=Time.get_ticks_msec()+90000
	while room.saving_photo and Time.get_ticks_msec()<until:await room.get_tree().process_frame
	t.check(not room.saving_photo and room.state.photo_files().size()>0,"real traced photo commits to album")
	print("QA FILM actual method=",film.method," milliseconds=",film.duration_ms," transfers=",film.readbacks)
	if room.state.photo_files().size()>0:
		var file:String=room.state.photo_dir.path_join(room.state.photo_files()[0])
		var photo:=Image.load_from_file(ProjectSettings.globalize_path(file))
		t.check(photo and photo.get_width()>=1200,"independently sized high-resolution print")
		var name_:String=file.get_file()
		t.check(FileAccess.get_file_as_bytes(file).slice(6,10).get_string_from_ascii()=="Exif","JPEG contains standard embedded EXIF")
		var max_chroma:=0.
		photo.resize(64,40)
		for y in 40:
			for x in 64:
				var c:=photo.get_pixel(x,y)
				max_chroma=maxf(max_chroma,maxf(absf(c.r-c.g),absf(c.b-c.g)))
		t.check(max_chroma<.035,"panchromatic stock changes actual photo pixels")
		t.check(room.s.shots[name_].mm>old_mm and room.s.shots[name_].stock==3 and room.s.shots[name_].samples==32,"shot record retains optical settings and real sample count")
		room.open_panel("journal")
		room.command("image_0")
		t.check(room.mode=="light_table" and room.light_table.current_file==name_,"journal opens native contact sheet viewer")
		room.light_table.magnify(1.5,room.light_table.plate().get_center())
		t.check(room.light_table.zoom>1. and room.light_table.hist.size()==60,"viewer zoom and image-derived histogram")
		await t.shot("22-field35-light-table")
		room.light_table.act("negative")
		room.light_table.close()
		room.start_play()
		room.atelier.enter_station()
		var lab=room.atelier.lab
		lab.act("slot:3")
		t.check(lab.d.slot==3 and room.atelier.data.custom_file==name_,"actual selected photograph loaded into enlarger")
		var before:=await paper(lab)
		var pick:=Vector2i(150,100)
		var best:=1.
		for y in range(45,157,9):
			for x in range(59,239,11):
				var mid:=absf(before.get_pixel(x,y).r-.48)
				if mid<best:best=mid;pick=Vector2i(x,y)
		var uv:=Vector2(pick)/Vector2(before.get_size())
		lab.act("mask")
		lab.act("burn")
		lab.stamp(lab.EASEL.position+uv*lab.EASEL.size)
		var after:=await paper(lab)
		var within:=before.get_pixelv(pick).r-after.get_pixelv(pick).r
		var edge:=absf(before.get_pixel(7,7).r-after.get_pixel(7,7).r)
		t.check(within>.009 and edge<.008,"burn tool darkens a local region while distant print pixels stay stable")
		lab.act("undo")
		lab.act("dodge")
		lab.stamp(lab.EASEL.position+uv*lab.EASEL.size)
		after=await paper(lab)
		t.check(after.get_pixelv(pick).r>before.get_pixelv(pick).r+.009 and lab.d.strokes.size()==1,"dodge lightens paper and undo removes the previous mask")
		lab.close()
		room.atelier.enter_station()
		t.check(lab.d.strokes.size()==1 and lab.d.slot==3,"local print mask resumes after leaving workbench")
		lab.act("advance")
		await room.get_tree().create_timer(2.).timeout
		lab.agitating=true
		while lab.d.bath<.98:await room.get_tree().process_frame
		lab.agitating=false
		lab.act("advance")
		lab.act("advance")
		while lab.saving:await room.get_tree().process_frame
		t.check(room.atelier.data.custom_print.get("source")==name_ and FileAccess.file_exists(room.atelier.photo_folder.path_join(room.atelier.data.custom_print.get("file",""))),"custom photo, local mask and actual exposed print archived together")
