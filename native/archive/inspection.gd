extends Control

const Story=preload("res://archive/ferry_story.gd")
var host
var view:=SubViewport.new()
var model_root:=Node3D.new()
var camera:=Camera3D.new()
var desk_world:=WorldEnvironment.new()
var document:Node3D
var slot:=-1
var angle:=0.
var target_angle:=0.
var tilt:=0.
var cover:=0.
var target_cover:=0.
var dragging:=false
var frame:=Rect2()
var areas:Array=[]
var active_time:=0.

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	hide()
	set_process(false)
	view.own_world_3d=true
	view.size=Vector2i(780,660)
	view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	view.msaa_3d=Viewport.MSAA_2X
	add_child(view)
	view.add_child(model_root)
	view.add_child(camera)
	camera.position=Vector3(0,0,.62)
	camera.near=.02
	camera.fov=33
	camera.current=true
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("#333c36")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("#f0e2c7")
	env.ambient_light_energy=.78
	view.add_child(desk_world)
	desk_world.environment=env
	for i in 2:
		var light:=DirectionalLight3D.new()
		view.add_child(light)
		light.rotation_degrees=Vector3(-36 if i==0 else 18,-38 if i==0 else 132,0)
		light.light_color=Color("#ffe5bd") if i==0 else Color("#c7d9ed")
		light.light_energy=1.65 if i==0 else .45

func open(id:int) -> void:
	slot=id
	angle=-.15
	target_angle=angle
	tilt=-.06
	cover=0
	target_cover=0
	dragging=false
	if is_instance_valid(document):document.free()
	document=host.objects.make_document(id,id in host.data.found)
	model_root.add_child(document)
	camera.position.z=[.34,.67,.58][id]
	model_root.position=Vector3.ZERO
	model_root.rotation=Vector3(tilt,angle,-.03)
	show()
	activate()
	queue_redraw()

func activate() -> void:
	active_time=.65
	set_process(true)
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS

func ready_to_take() -> bool:
	return cover>.93 if slot==2 else cos(angle)<-.76 and absf(tilt)<1.30

func turn() -> void:
	if slot==2:target_cover=1. if target_cover<.5 else 0.
	else:target_angle+=PI
	host.effect("paper")
	activate()

func collect() -> void:
	if slot in host.data.found or not ready_to_take():return
	host.obtain(slot)
	var insert:=document.get_node_or_null("FilmInsert")
	if insert:insert.hide()
	activate()
	queue_redraw()

func close() -> void:
	hide()
	dragging=false
	view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	set_process(false)
	host.leave_inspection()

func _process(delta:float) -> void:
	var w:=1.-exp(-12*delta)
	angle=lerpf(angle,target_angle,w)
	cover=lerpf(cover,target_cover,w)
	model_root.rotation=Vector3(tilt,angle,-.032)
	if slot==2:
		var hinge:=document.get_node("CoverHinge") as Node3D
		hinge.rotation.y=-2.80*cover
		model_root.position.x=.055*cover
	active_time-=delta
	if active_time<=0 and not dragging and absf(target_angle-angle)<.002 and absf(target_cover-cover)<.002:
		view.render_target_update_mode=SubViewport.UPDATE_ONCE
		set_process(false)
	queue_redraw()

func _input(e:InputEvent) -> void:
	if not visible:return
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
		var p:=get_local_mouse_position()
		if e.pressed:
			var hit:=false
			for pair in areas:
				if pair[1].has_point(p):
					hit=true
					match pair[0]:
						"exit":close()
						"turn":turn()
						"take":collect()
					break
			dragging=not hit and frame.has_point(p)
		else:dragging=false
		get_viewport().set_input_as_handled()
	elif e is InputEventMouseMotion and dragging:
		target_angle+=e.relative.x*.010
		tilt=clampf(tilt+e.relative.y*.007,-1.25,1.25)
		activate()
		get_viewport().set_input_as_handled()
	elif e is InputEventKey:
		var k:int=e.physical_keycode if e.physical_keycode!=0 else e.keycode
		if e.pressed and (not e.echo or k in [KEY_A,KEY_D]):
			match k:
				KEY_ESCAPE,KEY_R:close()
				KEY_SPACE:turn()
				KEY_E,KEY_ENTER:collect()
				KEY_A,KEY_D:
					target_angle+=.17 if k==KEY_D else -.17
					activate()
		get_viewport().set_input_as_handled()

func _draw() -> void:
	areas.clear()
	if not visible or not host:return
	var h=host.room.hud
	var at:=(size-Vector2(972,550))*.5
	draw_rect(Rect2(Vector2.ZERO,size),Color(.025,.035,.031,.72))
	draw_rect(Rect2(at,Vector2(972,550)),Color("#202722"))
	frame=Rect2(at+Vector2(18,18),Vector2(574,514))
	draw_texture_rect(view.get_texture(),frame,false)
	draw_rect(frame,Color("#697569"),false,1)
	draw_string(h.mono,at+Vector2(623,63),"PIER SERVICE   /   ROLL 07",HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color("#d4b682"))
	draw_string(h.serif,at+Vector2(620,122),Story.ITEMS[slot],HORIZONTAL_ALIGNMENT_LEFT,-1,27,Color("#f3ecd9"))
	var found:bool=slot in host.data.found
	var lines:Array=[["袋口有一道新折痕。","翻过来，看看是谁夹在背面。"],["唱片套边缘磨白了。","背面有纸胶带留下的痕迹。"],["布面沾了一点盐。","打开封面，看看手绘航线。"]][slot]
	if found:lines=["已归档    /    "+Story.TITLES[slot],"回到门边的放大机，可以印这张照片。"]
	for i in lines.size():
		draw_string(h.sans,at+Vector2(623,188+i*30),lines[i],HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("#d4d3c0"))
	draw_string(h.sans,at+Vector2(623,320),"拖动旋转    /    A、D 微调",HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color("#bcbea9"))
	var choices:Array=[["turn",("合上封面" if target_cover>.5 else "打开封面") if slot==2 else "翻到另一面","Space"],["take","取出底片","E"],["exit","放回物件","Esc"]]
	for i in choices.size():
		var entry:Array=choices[i]
		var r:=Rect2(at+Vector2(622,349+i*55),Vector2(319,42))
		var enabled:bool=entry[0]!="take" or (not found and ready_to_take())
		draw_rect(r,Color("#e2c99e") if enabled and i==1 else Color("#313b33"))
		draw_rect(r,Color("#687362"),false,1)
		draw_string(h.sans,r.position+Vector2(14,26),entry[1],HORIZONTAL_ALIGNMENT_LEFT,-1,17,Color("#202820") if enabled and i==1 else (Color("#edebda") if enabled else Color("#717a6f")))
		draw_string(h.mono,r.position+Vector2(210,26),entry[2],HORIZONTAL_ALIGNMENT_RIGHT,92,15,Color("#5d6857") if i==1 else Color("#bdcab6"))
		if enabled:areas.append([entry[0],r])
