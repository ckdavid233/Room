extends Node
## Optional viewfinder readout. A reading is relative HDR luminance from the
## current camera, before the display tone curve, using the actual render backend.
var room
var effect=preload("res://lighting/spot_reading.gd").new()
var active:=false
var pending:=false
var token:=0
var rereference:=false
var interval:=0.
var value:=-1.
var zero:=-1.
var ev:=0.
var color:=Color.WHITE
var samples:=0
func setup(g) -> void:
	room=g
	effect.measured.connect(received)
	room.camera_stack.compositor_effects=[room.finish_resolve,effect]
func toggle(hold:bool) -> void:
	if not room.mode in ["play","photo"]:return
	if hold:
		active=true
		rereference=true
		interval=1.
	elif active:stop()
	else:
		active=true
		value=-1.;zero=-1.;interval=1.;samples=0
	room.hud.queue_redraw()
func stop() -> void:
	active=false
	pending=false
	rereference=false
	effect.enabled=false
	token+=1
	if room:room.hud.queue_redraw()
func _process(dt:float) -> void:
	if not active or not room or pending or room.in_transition:return
	if room.mode not in ["play","photo"]:
		stop()
		return
	interval+=dt
	if interval<.26:return
	interval=0.;pending=true;token+=1
	effect.request(Vector2(.5,.5),token)
func received(rgb:Color,id:int) -> void:
	if not active or id!=token:return
	pending=false
	if rgb.r<0.:
		stop()
		room.hud.tell("当前渲染设备无法读取 HDR 缓冲。")
		return
	color=rgb
	value=maxf(.00001,rgb.get_luminance())
	if zero<0. or rereference:
		zero=value
		rereference=false
	ev=log(value/zero)/log(2.)
	samples+=1
	room.hud.queue_redraw()
func draw(ui) -> void:
	if not active or room.mode not in ["play","photo"]:return
	var center:Vector2=ui.size*.5
	ui.draw_arc(center,11,0.,TAU,40,Color("#eff3d4af"),1.,true)
	var p:=Vector2(ui.size.x-347,ui.size.y-185)
	ui.draw_rect(Rect2(p,Vector2(312,126)),Color("#14251fe8"))
	ui.line_text(p+Vector2(16,26),"点测光    /    SPOT",15,ui.PALE,ui.mono)
	ui.line_text(p+Vector2(15,58),"%+.2f EV"%ev if value>0. else "采样中",23,ui.IVORY,ui.mono)
	if value>0.:ui.line_text(p+Vector2(172,56),"Y  %.03f"%value,14,ui.PALE,ui.mono)
	var y:=p.y+77
	ui.draw_line(Vector2(p.x+18,y),Vector2(p.x+292,y),Color("#9ba99a"),1.)
	for i in 9:
		var x:=p.x+18.+i*34.25
		ui.draw_line(Vector2(x,y-3),Vector2(x,y+(8 if i==4 else 4)),Color("#a3b2a2"),1.)
	var at:=p.x+155.+34.25*clampf(ev,-4.,4.)
	ui.draw_circle(Vector2(at,y),3.5,Color("#f4d39d"))
	ui.line_text(p+Vector2(16,110),"Shift + F4 定参照    1 / 2 调出灯光",13,ui.PALE)
func _exit_tree() -> void:effect.dispose()
