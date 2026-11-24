extends Node3D
const ASSIGN:=[1.,-1.,1.5]
var room
var light
var instrument:Node3D
var needle:Node3D
var effect=preload("res://lighting/spot_reading.gd").new()
var compositor:=Compositor.new()
var prior:Compositor
var pending:=false
var request:=0
var reading:=-1.
var zero:=-1.
var delta_ev:=0.
var aim_angle:=0.
var speed:=0.
var macro:=false
var last_backend:=""
var recent:=false
var age:=0.
var msg:="在灰卡上取一个读数"
var rgb:=Color.BLACK
var uv:=Vector2.ZERO

func setup(game,stand) -> void:
	room=game
	light=stand
	position=Vector3(2.48,.7781,-2.193)
	rotation.y=.065
	instrument=preload("res://lighting/nami-meter.glb").instantiate()
	add_child(instrument)
	needle=instrument.find_child("MeterNeedle",true,false)
	var area:=Area3D.new()
	area.set_meta("action","light_meter")
	add_child(area)
	var pick:=BoxShape3D.new()
	pick.size=Vector3(.245,.054,.142)
	room.props.collision(area,pick,Vector3(-.063,.025,-.012))
	compositor.compositor_effects=[effect]
	effect.measured.connect(finish)
	zero=float(light.state.get("meter_zero",-1.))
	if not light.state.get("studies") is Array:light.state.studies=[]
	if not light.state.get("last_sample") is Dictionary:light.state.last_sample={}
	set_process(false)

func point() -> Vector3:
	return to_global(Vector3(-.125,.0027,-.028))

func show_reference() -> void:
	prior=room.camera.compositor
	room.camera.compositor=compositor
	macro=false
	set_process(true)

func hide_reference() -> void:
	room.camera.compositor=prior
	request+=1
	pending=false
	effect.enabled=false
	set_process(false)

func zoom() -> void:
	macro=not macro
	if macro:
		room.camera.global_position=to_global(Vector3(.007,.291,.171))
		room.camera.look_at(to_global(Vector3(-.068,.006,-.008)))
		room.camera.fov=42.
	else:
		room.camera.global_position=Vector3(2.44,1.43,-1.39)
		room.camera.look_at(Vector3(2.56,1.03,-2.34))
		room.camera.fov=47.

func sample() -> void:
	if pending or not light.inspect:return
	var cam:Camera3D=room.camera
	if cam.is_position_behind(point()):return
	uv=cam.unproject_position(point())/room.get_viewport().get_visible_rect().size
	if not Rect2(0,0,1,1).has_point(uv):return
	pending=true
	age=0.
	request+=1
	msg="正在积分灰卡反射光"
	effect.request(uv,request)
	room.sfx("switch",global_position,-22.)

func finish(value:Color,id:int) -> void:
	if not pending or request!=id:return
	if value.r<0 or not is_finite(value.r):return
	last_backend="HDR"
	display(value)

func display(value:Color) -> void:
	pending=false
	recent=true
	rgb=value
	reading=maxf(.00001,value.get_luminance())
	if zero<=0.:zero=reading
	delta_ev=log(reading/zero)/log(2.)
	aim_angle=clampf(delta_ev,-4.,4.)*deg_to_rad(11.)
	msg="相对参照   %+.2f EV    ·    %s"%[delta_ev,last_backend]
	light.state.last_sample={"r":value.r,"g":value.g,"b":value.b,"delta":delta_ev,"hour":room.s.hour,"backend":last_backend}
	room.hud.queue_redraw()

func set_origin() -> void:
	if not recent or pending:
		room.hud.tell("先按 M 读取灰卡，再将它设为参照。")
		return
	zero=reading
	light.state.meter_zero=zero
	delta_ev=0.
	aim_angle=0.
	msg="已把当前灰卡亮度记作 0.00 EV"
	room.save_game()

func record_study() -> void:
	var completed:int=light.state.studies.size()
	if completed>=ASSIGN.size():
		room.hud.tell("三次布光练习已完成，可继续自由测光。")
		return
	var goal:float=ASSIGN[completed]
	if not recent or pending or absf(delta_ev-goal)>.17:
		room.hud.tell("保持参照不变，调灯后按 M，目标是 %+.1f EV。"%goal)
		return
	var setting:Dictionary={}
	for k in ["reach","height","yaw","tilt","level","temp"]:setting[k]=light.state[k]
	light.state.studies.append({"goal":goal,"measured":delta_ev,"lamp":setting,"day":room.s.day})
	room.sfx("confirm",global_position,-12.)
	room.save_game()
	room.hud.tell("已收入布光手记   ·   %+.2f EV"%delta_ev)

func assignment() -> String:
	var n:int=light.state.studies.size()
	return "布光手记已集齐  ·  3 / 3" if n>=ASSIGN.size() else "布光手记  %d / 3    目标 %+.1f EV"%[n+1,ASSIGN[n]]

func _process(dt:float) -> void:
	if pending:
		age+=dt
		if age>1.3:
			var im:=get_viewport().get_texture().get_image()
			if im:
				var c:=Vector3i(roundi(uv.x*(im.get_width()-1)),roundi(uv.y*(im.get_height()-1)),0)
				var sum:=Color(0,0,0)
				for y in range(-3,4):
					for x in range(-3,4):sum+=im.get_pixel(clampi(c.x+x,0,im.get_width()-1),clampi(c.y+y,0,im.get_height()-1)).srgb_to_linear()
				last_backend="显影画面"
				display(sum/49.)
	if needle:
		var step:=minf(dt,.045)
		speed+=(aim_angle-needle.rotation.y)*135.*step
		speed*=exp(-step*15.6)
		needle.rotation.y+=speed*step

func _exit_tree() -> void:effect.dispose()
