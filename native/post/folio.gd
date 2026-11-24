extends Control
var host
var texture:Texture2D
var journal:=false
var items:Array=[]

func setup(post) -> void:
	host=post
	hide()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=MOUSE_FILTER_IGNORE

func open(via_journal:bool) -> void:
	journal=via_journal
	host.room.set_mode("post_folio")
	host.d.seen=true
	host.room.save_game()
	show()
	refresh()
	if not texture and not host.waiting_for_print:host.make_keepsake.call_deferred()

func refresh() -> void:
	if host.d.keepsake!="" and not texture:
		var im:=Image.load_from_file(ProjectSettings.globalize_path(host.folder.path_join(host.d.keepsake)))
		if im and not im.is_empty():texture=ImageTexture.create_from_image(im)
	queue_redraw()

func close() -> void:
	host.sample_player.stop()
	hide()
	host.room.set_mode("journal" if journal else "play")
	if journal:host.room.load_album()

func choose(id:int) -> void:
	if id==-1:close()
	elif id==3:
		host.play_clip(host.folder.path_join("room-tone.wav"))
		queue_redraw()
	else:
		hide()
		host.reader.open(journal,true)
		host.reader.change_page(id)

func input(event:InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		for row in items:
			if row[1].has_point(event.position):choose(row[0]);return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_ESCAPE,KEY_E:close()
			KEY_SPACE:choose(3)
			KEY_1,KEY_2,KEY_3:choose(event.physical_keycode-KEY_1)

func _draw() -> void:
	if not host:return
	items.clear()
	draw_rect(Rect2(Vector2.ZERO,size),Color("#151e19f9"))
	var area:=size-Vector2(72,117)
	var ratio:=minf(area.x/1500.,area.y/840.)
	var dims:=Vector2(1500,840)*ratio
	var r:=Rect2(Vector2((size.x-dims.x)*.5,22),dims)
	if texture:draw_texture_rect(texture,r,false)
	var titles:=["第一封","第二封","第三封","试听寄出的录音","收起"]
	var widths:=[93.,93.,93.,163.,83.]
	var x:=size.x*.5-284.5
	var h=host.room.hud
	for i in 5:
		var box:=Rect2(x,size.y-65,widths[i],38)
		draw_rect(box,Color("#455b4d") if i==3 else Color("#2d3a32"))
		draw_string(h.sans,box.position+Vector2(0,25),titles[i],HORIZONTAL_ALIGNMENT_CENTER,box.size.x,17,Color("#eee6ce"))
		items.append([i if i<4 else -1,box])
		x+=widths[i]+10
