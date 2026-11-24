extends RefCounted
const RACK:=Vector3(7.44,.448,-5.16)
const TEMP:=[21.,150.,180.,210.]
var home
var h
var d:Dictionary
var light:=OmniLight3D.new()
var display:=Label3D.new()
var previous:=""
var t:=0.
var glazes:Dictionary={}
var rack_pick:Area3D
func setup(owner_,house) -> void:
	h=owner_;home=house
	rack_pick=home.hit(RACK+Vector3(0,.025,.045),Vector3(.40,.14,.31),"roast")
	home.d.merge({"oven_state":{}},false)
	d=home.d.oven_state
	d.merge({"setting":0,"temp":21.,"timer":0.,"slot":-1,"roasts":{},"baked":0},false)
	d.setting=clampi(int(d.setting),0,3)
	d.slot=clampi(int(d.slot),-1,2)
	d.temp=clampf(float(d.temp),19.,215.)
	home.add_child(light)
	light.position=Vector3(7.69,.614,-5.264)
	light.shadow_enabled=true;light.light_size=.017
	light.light_color=Color("#ffb669")
	light.omni_range=1.30;light.omni_attenuation=1.70
	home.add_child(display)
	display.position=Vector3(7.44,.80,-4.860)
	display.font=home.room.hud.mono
	display.font_size=34;display.pixel_size=.00060
	display.modulate=Color("#e5b268")
	display.outline_size=0
	display.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	for i in h.pears.size():
		var pear:RigidBody3D=h.pears[i]
		var m:MeshInstance3D
		var list:=pear.find_children("*","MeshInstance3D",true,false)
		if not list.is_empty():
			m=list[0]
			var finish:StandardMaterial3D=m.get_active_material(0).duplicate()
			m.set_surface_override_material(0,finish)
			glazes[i]=finish
		colour(i)
	if d.slot>=0 and d.slot not in home.d.eaten:lock_fruit(int(d.slot))
	else:d.slot=-1
	update_light()
	update_display()
func aims_at_rack() -> bool:
	var cam:Camera3D=home.room.camera
	var v:=RACK-cam.position
	return home.frac.oven>.74 and v.length()<2.30 and (-cam.global_basis.z).dot(v.normalized())>.962
func lock_fruit(i:int) -> void:
	var fruit:RigidBody3D=h.pears[i]
	fruit.freeze=true;fruit.global_position=RACK
	fruit.linear_velocity=Vector3.ZERO;fruit.angular_velocity=Vector3.ZERO
	fruit.set_meta("action","home_roast")
	PhysicsServer3D.body_set_state(fruit.get_rid(),PhysicsServer3D.BODY_STATE_TRANSFORM,fruit.global_transform)
func deposit() -> bool:
	var fruit:RigidBody3D=home.room.props.held
	var i:int=h.pears.find(fruit)
	if i<0 or not aims_at_rack():return false
	if d.slot>=0:home.room.hud.tell("烤盘上已经有一枚梨。");return true
	home.room.props.release()
	lock_fruit(i)
	d.slot=i
	update_light()
	if not d.roasts.has(str(i)):d.roasts[str(i)]=0.
	home.room.sfx("ceramic",RACK,-18)
	home.room.hud.tell("梨已放入烤盘。合上炉门，E 旋温控钮，R 设定时。")
	home.room.save_game()
	return true
func take() -> void:
	if d.slot<0 or home.frac.oven<.70:return
	var i:int=d.slot
	var fruit:RigidBody3D=h.pears[i]
	d.slot=-1;fruit.freeze=false
	update_light()
	fruit.set_meta("action","prop")
	# Lift clear of rack, then let the normal carry controller handle its weight.
	fruit.global_position=Vector3(7.44,.66,-4.79)
	PhysicsServer3D.body_set_state(fruit.get_rid(),PhysicsServer3D.BODY_STATE_TRANSFORM,fruit.global_transform)
	home.room.props.take(fruit)
	home.room.sfx("tongs",RACK,-13)
	home.room.hud.tell("取出"+description(i)+"，R 品尝。")
	home.room.save_game()
func description(i:int) -> String:
	var roast:=float(d.roasts.get(str(i),0.))
	if roast>52.:return "深烤梨"
	if roast>21.:return "焦糖烤梨"
	if roast>5.:return "温烤梨"
	return "秋梨"
func colour(i:int) -> void:
	if not glazes.has(i):return
	var roast:=float(d.roasts.get(str(i),0.))
	glazes[i].albedo_color=Color.WHITE.lerp(Color("#b77542"),smoothstep(3.,42.,roast)).lerp(Color("#745542"),smoothstep(35.,70.,roast))
func prompt(key:String) -> String:
	if key=="roast":return "E   从烤盘取出"+description(int(d.slot))
	return "E   旋温控钮（%s）     R   定时（%s）"%[str(roundi(TEMP[d.setting]))+"°C" if d.setting else "关",str(ceili(d.timer))+" 秒" if d.timer>0. else "未设"]
func dial() -> void:
	d.setting=(int(d.setting)+1)%4
	if not d.setting:d.timer=0.
	home.room.sfx("dial",Vector3(7.21,.80,-4.85),-12)
	update_light();update_display()
	home.room.save_game()
func set_timer() -> void:
	if d.setting==0:d.setting=2
	d.timer=30. if d.timer<1. else (60. if d.timer<=30. else (90. if d.timer<=60. else 0.))
	home.room.sfx("dial",Vector3(7.68,.80,-4.85),-15)
	update_light();update_display()
	home.room.save_game()
func update_light() -> void:
	if not home:return
	rack_pick.collision_layer=1 if d.slot>=0 and home.frac.oven>.65 else 0
	var energy:=1.24 if home.frac.oven>.04 else (.83 if d.setting>0 else 0.)
	light.visible=energy>.01;light.light_energy=energy
	var bulb:StandardMaterial3D=home.finishes.materials.get("LitOven")
	if bulb:
		bulb.emission=Color("#ffac60")
		bulb.emission_energy_multiplier=energy*2.6
func update_display() -> void:
	var text_:="%03d°  %02d:%02d"%[roundi(d.temp),int(d.timer)/60,int(d.timer)%60]
	if text_!=previous:
		display.text=text_;previous=text_
	home.item("OvenDial").rotation.z=-float(d.setting)*.82
func tick(dt:float) -> void:
	if d.setting==0 and d.temp<=21. and d.timer==0.:return
	var target:=float(TEMP[d.setting])
	var door:float=home.frac.oven
	target=lerpf(target,21.+(target-21.)*.36,door)
	d.temp=move_toward(float(d.temp),target,dt*(6.4 if d.temp<target else lerpf(.50,3.3,door)))
	if d.slot>=0 and d.temp>80.:
		var key:=str(int(d.slot))
		d.roasts[key]=minf(75.,float(d.roasts.get(key,0.))+dt*clampf((float(d.temp)-72.)/84.,0.,1.7))
	if d.timer>0.:
		d.timer=maxf(0.,float(d.timer)-dt)
		if d.timer==0.:
			d.setting=0
			home.room.sfx("confirm",Vector3(7.44,.8,-4.87),-13)
			home.room.hud.tell("烤箱定时到，发热管已断电。")
			update_light()
			home.room.save_game()
	t+=dt
	if t>.35:
		t=0.
		update_display()
		if d.slot>=0:colour(int(d.slot))
