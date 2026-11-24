extends Control
var room
var holder:=TextureRect.new()
var processing:=ShaderMaterial.new()
var ev:=0.
var transform_mode:=0
var clipped:=false
var meta:Dictionary
var reading:=false
const CURVES:=["ACES 拟合","Reinhard","线性截断"]

func setup(game) -> void:
	room=game
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	holder.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	holder.stretch_mode=TextureRect.STRETCH_SCALE
	holder.mouse_filter=MOUSE_FILTER_IGNORE
	processing.shader=preload("res://camera/latitude.gdshader")
	holder.material=processing
	resized.connect(layout)
	hide()

func open(data:Dictionary) -> void:
	var info:Dictionary=data.get("raw",{})
	if not info.has_all(["file","width","height","samples"]):return
	var name_:=str(info.file)
	if name_!=name_.get_file():return
	var path:String=room.state.photo_dir.path_join("linear").path_join(name_)
	var frame:=preload("res://camera/openexr.gd").load_plate(path,Vector2i(info.width,info.height))
	if not frame:
		room.hud.tell("找不到这张原始底片。")
		return
	meta=info
	holder.texture=frame
	ev=0.
	transform_mode=0
	clipped=false
	reading=true
	room.light_table.hide()
	room.set_mode("latitude")
	show()
	layout()
	tune()

func close() -> void:
	hide()
	holder.texture=null
	reading=false
	room.set_mode("light_table")
	room.light_table.show()
	room.light_table.queue_redraw()

func layout() -> void:
	if not reading:return
	var maxsize:=size-Vector2(64,178)
	var extent:=Vector2(meta.width,meta.height)
	extent*=minf(maxsize.x/extent.x,maxsize.y/extent.y)
	holder.position=(size-extent)*.5-Vector2(0,13)
	holder.size=extent
	queue_redraw()

func tune() -> void:
	processing.set_shader_parameter("ev",ev)
	processing.set_shader_parameter("transform_mode",transform_mode)
	processing.set_shader_parameter("clipped",clipped)
	queue_redraw()

func input(e:InputEvent) -> void:
	var d:=0.
	if e is InputEventMouseButton and e.pressed:
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:d=.3333333 if e.button_index==MOUSE_BUTTON_WHEEL_UP else -.3333333
	if e is InputEventKey and e.pressed:
		match e.physical_keycode:
			KEY_R,KEY_ESCAPE:close();return
			KEY_LEFT,KEY_MINUS:d=-1./3.
			KEY_RIGHT,KEY_EQUAL:d=1./3.
			KEY_T:transform_mode=posmod(transform_mode+1,3)
			KEY_Z:clipped=not clipped
			KEY_0:ev=0.
	ev=clampf(ev+d,-8.,8.)
	tune()

func _draw() -> void:
	if not reading:return
	var v:=size
	draw_rect(Rect2(Vector2.ZERO,v),Color("#121918"))
	var h=room.hud
	draw_string(h.serif,Vector2(31,45),"线性底片　/　曝光台",HORIZONTAL_ALIGNMENT_LEFT,-1,24,Color("#f1eada"))
	draw_string(h.mono,Vector2(30,73),"FIELD 35     OPENEXR     •     RGB FLOAT 32",HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("#afbdad"))
	draw_string(h.mono,Vector2(29,v.y-59),"%+.2f EV     /     %s     /     %d × %d     /     %d 帧"%[ev,CURVES[transform_mode],meta.width,meta.height,meta.samples],HORIZONTAL_ALIGNMENT_LEFT,-1,18,Color("#e4d8b7"))
	draw_string(h.sans,Vector2(30,v.y-27),"滚轮或左右键调曝光　 T 显示曲线　 Z 高光斑马线　 0 归零　 R 回看相纸",HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("#bac6bc"))
