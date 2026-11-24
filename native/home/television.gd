extends Control
## Local public-service station and a contact-print channel on the in-world TV.
var home
var gate:=SubViewport.new()
var power:=0
var elapsed:=0.
var tick:=0.
var photos:Array=[]
var frame:=0
var still:Texture2D
var sheet:=preload("res://archive/crossing.jpg")
var mat:StandardMaterial3D
var audio:=AudioStreamPlayer3D.new()
const MOVIES := [preload("res://archive/crossing.jpg"),preload("res://archive/gate.jpg"),preload("res://archive/return.jpg")]
func setup(h) -> void:
	home=h
	mat=home.finishes.materials["Television"]
	gate.size=Vector2i(704,396)
	gate.disable_3d=true
	gate.gui_disable_input=true
	gate.render_target_update_mode=SubViewport.UPDATE_DISABLED
	home.add_child(gate)
	gate.add_child(self)
	size=Vector2(704,396)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	home.add_child(audio)
	audio.bus="Room"
	audio.position=Vector3(9.08,.90,1.14)
	audio.max_distance=8.
	audio.unit_size=1.1
	audio.volume_db=-22.
func select_channel(channel:int) -> void:
	power=channel
	gate.render_target_update_mode=SubViewport.UPDATE_ONCE if power else SubViewport.UPDATE_DISABLED
	mat.albedo_color=Color.WHITE if power else Color("#182324")
	mat.albedo_texture=gate.get_texture() if power else null
	mat.emission_enabled=power>0
	mat.emission=Color.BLACK
	mat.emission_texture=gate.get_texture() if power else null
	mat.emission_energy_multiplier=1.28 if power else 0.
	mat.roughness=.24 if power else .13
	audio.stop()
	if power:
		audio.stream=home.room.sounds.get("day" if power==1 else "ferry_side_b")
		if audio.stream and DisplayServer.get_name()!="headless":audio.play()
	photos.clear()
	if channel==2:
		for f in home.room.state.photo_files():photos.append(home.room.state.photo_dir.path_join(f))
	elapsed=0.
	frame=0
	load_still()
	queue_redraw()
func load_still() -> void:
	still=MOVIES[frame%MOVIES.size()]
	if photos.is_empty():return
	var picture:=Image.load_from_file(photos[frame%photos.size()])
	if picture and not picture.is_empty():
		picture.resize(704,maxi(1,roundi(704.*picture.get_height()/picture.get_width())),Image.INTERPOLATE_LANCZOS)
		still=ImageTexture.create_from_image(picture)
func _process(dt:float) -> void:
	if not power or not home or home.room.get_viewport().disable_3d:return
	if home.room.camera.position.distance_squared_to(Vector3(9.1,1.4,1.1))>83.:return
	elapsed+=dt
	tick+=dt
	if tick<.125:return
	tick=0.
	var next:=int(elapsed/8.)
	if frame!=next:
		frame=next
		if power==2:load_still()
	gate.render_target_update_mode=SubViewport.UPDATE_ONCE
	queue_redraw()
func lettering(p:Vector2,line:String,sz:int,col:Color) -> void:
	draw_string(home.room.hud.sans,p,line,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,col)
func _draw() -> void:
	if not power or not home:return
	var ink:=Color("#ecdfc4")
	var teal:=Color("#213d3c")
	if power==1:
		draw_rect(Rect2(0,0,704,396),teal)
		draw_texture_rect(sheet,Rect2(282,0,422,284),false,Color(.75,.83,.78))
		lettering(Vector2(29,47),"HBR   07",24,Color("#bacaab"))
		lettering(Vector2(26,145),home.room.clockwork.stamp,67,ink)
		lettering(Vector2(29,191),"港湾气象台",30,ink)
		lettering(Vector2(29,232),"细雨" if home.room.s.weather else "晴间多云",25,Color("#bdd0bf"))
		draw_rect(Rect2(0,284,704,112),Color("#d3c6a6"))
		lettering(Vector2(26,325),"潮位预报   /   ESTUARY RADIO",19,teal)
		for i in range(96):
			var x:=i*7.45
			var t:=elapsed*.035+float(home.room.clockwork.minute)*.001
			draw_line(Vector2(x,359.+sin(t+x*.013)*12.),Vector2(x+7.45,359.+sin(t+(x+7.45)*.013)*12.),teal,2.0,true)
	else:
		draw_rect(Rect2(0,0,704,396),Color("#141a17"))
		var bounds:=Vector2(still.get_size())
		var width:=minf(704.,396.*bounds.x/bounds.y)
		draw_texture_rect(still,Rect2((704.-width)*.5,0,width,396),false)
		lettering(Vector2(21,371),"七号影廊   /   %02d"%[frame%(MOVIES.size() if photos.is_empty() else photos.size())+1],17,ink)
