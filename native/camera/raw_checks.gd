extends RefCounted

func key(room,code:int) -> void:
	var e:=InputEventKey.new()
	e.pressed=true
	e.physical_keycode=code
	room._unhandled_input(e)

func luminance(t,room) -> float:
	await t.settle(5)
	await RenderingServer.frame_post_draw
	var pic:Image=room.get_viewport().get_texture().get_image()
	pic.resize(64,40,Image.INTERPOLATE_BILINEAR)
	var mean:=0.
	for y in range(9,31):
		for x in range(15,49):mean+=pic.get_pixel(x,y).get_luminance()
	return mean/(22.*34.)

func run(t,room) -> void:
	room.start_play()
	room.s.hour=2
	room.apply_hour()
	room.command("quality_1")
	await t.face(Vector3(.37,.02,.92),Vector3(-3.08,1.72,-.52))
	key(room,KEY_P)
	key(room,KEY_T)
	t.check(room.field_camera.digital_raw,"the optional digital back attaches through the viewfinder")
	key(room,KEY_F)
	while room.saving_photo:await t.settle(1)
	var files:PackedStringArray=room.state.photo_files()
	if files.is_empty():t.check(false,"RAW photo was saved");return
	var photo:Dictionary=room.s.shots[files[0]]
	t.check(photo.has("raw"),"shutter writes an independently readable scene-linear OpenEXR companion")
	if not photo.has("raw"):return
	var raw:Dictionary=photo.raw
	var f:=FileAccess.open(room.state.photo_dir.path_join("linear").path_join(raw.file),FileAccess.READ)
	t.check(f!=null and f.get_32()==20000630 and f.get_32()==2 and raw.samples==64,"physical EXR header and 64 integrated HDR frames")
	if not f:return
	var w:int=raw.width
	var h:int=raw.height
	var stride:int=12*w+8
	var base:=f.get_length()-stride*h
	var peak:=0.
	var total:=0.
	for y in range(0,h,7):
		f.seek(base+y*stride+8)
		var line:=f.get_buffer(w*12).to_float32_array()
		for x in range(0,line.size(),17):
			peak=maxf(peak,line[x])
			total+=line[x]
	print("QA LINEAR max=",peak," width=",w," height=",h," samples=",raw.samples," path=",raw.file)
	t.check(peak>1. and total>0. and is_finite(total),"raw radiance includes finite highlights above display white")
	room.open_panel("journal")
	room.command("image_0")
	room.light_table.act("linear")
	t.check(room.mode=="latitude" and room.latitude.holder.texture!=null,"the album opens the actual floating-point original")
	var normal:=await luminance(t,room)
	for i in 6:key(room,KEY_LEFT)
	var low:=await luminance(t,room)
	t.check(low<normal*.84,"two stops lower exposure genuinely changes the displayed source radiance")
	key(room,KEY_0)
	key(room,KEY_Z)
	key(room,KEY_T)
	await t.settle(4)
	await t.shot("58-scene-linear")
	key(room,KEY_ESCAPE)
	t.check(room.mode=="light_table" and room.light_table.current_file==files[0],"closing the raw lightbox returns to the matching contact print")
