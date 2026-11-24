extends Node3D
const SIDES:=["Window Seat","Last Crossing"]
const SPINDLE:=Vector2(-.051,.005)
const BEARING:=Vector2(.163,-.103)
const REACH:=.213
var room
var model:Node3D
var arm:Node3D
var lp:Node3D
var platter:Node3D
var selector:Node3D
var lever:Node3D
var view_pose:Transform3D
var face_angle:=0.
var flip_from:=0.
var flipping:=0.
var disc_height:=0.
var rpm:=0.
var fast:=false
var lifted:=false
var parked:=true
var repeat_side:=true
var playhead:=0.
var known_time:=0.
var engage_in:=0.
var hover:=-1.
var operational:=false

func setup(game) -> void:
	room=game
	var old:Node3D=room.room_model.find_child("Part078",true,false)
	if old:old.hide()
	if room.record_pivot:room.record_pivot.hide()
	position=Vector3(2.945,.738,.187)
	rotation.y=-PI/2.
	model=preload("res://turntable/sw33.glb").instantiate()
	add_child(model)
	arm=model.find_child("Tonearm",true,false)
	lp=model.find_child("Pressing",true,false)
	platter=model.find_child("DrivePlatter",true,false)
	selector=model.find_child("SpeedSelector",true,false)
	lever=model.find_child("CueLever",true,false)
	var chassis:MeshInstance3D=model.find_child("DeckChassis",true,false)
	for i in chassis.mesh.get_surface_count():
		var mat:Material=chassis.get_active_material(i)
		if mat and mat.resource_name=="WalnutVeneer":chassis.set_surface_override_material(i,room.finish.walnut)
	for i in lp.mesh.get_surface_count():
		var pressing:StandardMaterial3D=lp.get_active_material(i)
		if pressing and pressing.albedo_texture:
			var cut:StandardMaterial3D=pressing.duplicate()
			cut.anisotropy_enabled=true
			cut.anisotropy=.83
			cut.anisotropy_flowmap=preload("res://turntable/radial-flow.png")
			cut.roughness=.26
			lp.set_surface_override_material(i,cut)
	var light:=SpotLight3D.new()
	add_child(light)
	light.position=Vector3(-.025,.447,-.050)
	light.rotation.x=-PI*.50
	light.spot_range=.94
	light.spot_angle=63
	light.spot_angle_attenuation=.44
	light.spot_attenuation=1.35
	light.light_color=Color("#ffe3bb")
	light.light_energy=.63
	light.light_size=.072
	light.shadow_enabled=true
	light.shadow_bias=.023
	disc_height=lp.position.y
	var v:Dictionary=room.s.deck
	fast=bool(v.get("fast",false))
	lifted=bool(v.get("cue",false))
	repeat_side=bool(v.get("repeat",true))
	parked=not room.s.vinyl and not lifted
	face_angle=PI*room.s.record_side
	lp.rotation.x=face_angle
	playhead=clampf(float(v.get("time",0.)),0.,maxf(0.,duration()-.1))
	known_time=playhead
	operational=true
	if room.s.vinyl:
		rpm=target_rpm()
		if not lifted:start_audio()
		else:room.music.stop()
	arm.rotation.y=needle_yaw(progress()) if not parked else .075
	selector.rotation.y=-.89 if fast else 0.
	lever.rotation.x=.69 if lifted else 0.

func duration() -> float:
	return room.music.stream.get_length() if room and room.music.stream else 1.

func target_rpm() -> float:
	return 45. if fast else 100./3.

func progress() -> float:
	return clampf(playhead/maxf(duration(),.01),0.,1.)

func radius_for(amount:float) -> float:
	return lerpf(.145,.057,clampf(amount,0.,1.))

func needle_yaw(amount:float) -> float:
	var direction:=SPINDLE-BEARING
	var d:=direction.length()
	var r:=radius_for(amount)
	return atan2(direction.x,direction.y)+acos(clampf((d*d+REACH*REACH-r*r)/(2.*d*REACH),-1.,1.))

func remember() -> void:
	if not operational:return
	room.s.deck={"fast":fast,"cue":lifted,"repeat":repeat_side,"time":playhead}

func start_audio() -> void:
	if not operational or not room.music.stream or DisplayServer.get_name()=="headless":return
	room.music.pitch_scale=target_rpm()/(100./3.)
	room.music.play(clampf(playhead,0.,maxf(0.,duration()-.026)))
	known_time=playhead

func pause_audio() -> void:
	if room.music.playing:
		playhead=clampf(room.music.get_playback_position(),0.,duration())
		known_time=playhead
		room.music.stop()

func toggle_play() -> void:
	if flipping>0:return
	if room.s.vinyl and not lifted:
		pause_audio()
		room.s.vinyl=false
		parked=true
	else:
		room.s.vinyl=true
		lifted=false
		parked=false
		start_audio()
	room.sfx("stylus",global_position,-13.)
	room.hud.tell(("正在播放   /   "+SIDES[room.s.record_side]) if room.s.vinyl else "唱片暂停，唱针已归座。")
	room.save_game()

func cue() -> void:
	if flipping>0:return
	if parked and not room.s.vinyl:
		parked=false
		lifted=true
		room.s.vinyl=true
	elif lifted:
		lifted=false
		parked=false
		room.s.vinyl=true
		engage_in=.19
	else:
		pause_audio()
		lifted=true
		parked=false
	room.sfx("stylus",arm.global_position,-15.)
	room.save_game()

func seek(amount:float,drop:=false) -> void:
	if flipping>0:return
	pause_audio()
	playhead=clampf(amount,0.,.998)*duration()
	known_time=playhead
	parked=false
	room.s.vinyl=true
	lifted=not drop
	engage_in=.22 if drop else 0.
	room.sfx("dial",arm.global_position,-19.)
	room.save_game()

func change_speed() -> void:
	fast=not fast
	if room.music.playing:room.music.pitch_scale=target_rpm()/(100./3.)
	room.sfx("switch",selector.global_position,-16.)
	room.save_game()

func flip() -> void:
	if flipping>0:return
	pause_audio()
	engage_in=0.
	flip_from=face_angle
	flipping=1.
	room.s.record_side=1-int(room.s.record_side)
	room.music.stream=room.sounds.get("vinyl" if room.s.record_side==0 else "ferry_side_b")
	playhead=0.
	known_time=0.
	room.sfx("paper",lp.global_position,-12.)
	room.hud.tell(("A 面   /   " if room.s.record_side==0 else "B 面   /   ")+SIDES[room.s.record_side])
	room.save_game()

func open() -> void:
	if room.mode!="play":return
	view_pose=room.camera.transform
	room.set_mode("turntable")
	room.hud.notice=""
	room.camera.position=to_global(Vector3(.055,.51,.45))
	room.camera.look_at(to_global(Vector3(0,.067,-.003)),Vector3.UP)
	room.camera.fov=33.
	hover=-1.

func close() -> void:
	if room.mode!="turntable":return
	room.camera.transform=view_pose
	room.camera.fov=64.
	room.set_mode("play")
	room.save_game()

func surface_at(cursor:Vector2) -> Vector2:
	var ray:Vector3=room.camera.project_ray_normal(cursor)
	if absf(ray.y)<.001:return Vector2(INF,INF)
	var origin:Vector3=room.camera.project_ray_origin(cursor)
	var distance:float=(lp.global_position.y-origin.y)/ray.y
	var local:=to_local(origin+ray*distance)
	return Vector2(local.x,local.z)

func disk_index(p:Vector2) -> float:
	var r:=p.distance_to(SPINDLE)
	if r<.052 or r>.152:return -1.
	return clampf(inverse_lerp(.145,.057,r),0.,.998)

func input(event:InputEvent) -> void:
	if event is InputEventMouseMotion:hover=disk_index(surface_at(event.position))
	if event is InputEventMouseButton and event.pressed:
		var pt:=surface_at(event.position)
		if event.button_index==MOUSE_BUTTON_LEFT:
			var index:=disk_index(pt)
			if index>=0.:seek(index,true)
			elif pt.distance_to(Vector2(-.197,.121))<.028:change_speed()
			elif pt.distance_to(Vector2(.179,.117))<.031:cue()
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			seek(progress()+(.035 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -.035))
	if not event is InputEventKey or not event.pressed or event.echo:return
	match event.physical_keycode:
		KEY_ESCAPE,KEY_E,KEY_T:close()
		KEY_SPACE:cue()
		KEY_Q:change_speed()
		KEY_R:flip()
		KEY_LEFT:seek(progress()-.035)
		KEY_RIGHT:seek(progress()+.035)
		KEY_L:
			repeat_side=not repeat_side
			room.save_game()
		KEY_V:room.tape.toggle()

func _process(dt:float) -> void:
	if not operational:return
	if not room.s.vinyl and rpm<=.001 and flipping<=0. and room.mode!="turntable" and absf(arm.rotation.y-.075)<.002:return
	var f:=1.-exp(-dt*9.)
	var running:bool=room.s.vinyl and flipping<=0.
	rpm=move_toward(rpm,target_rpm() if running else 0.,dt*(106. if running else 45.))
	platter.rotate_y(-rpm*TAU*dt/60.)
	if flipping>0.:
		flipping=maxf(0.,flipping-dt/.99)
		var at:=1.-flipping
		var turn:=smoothstep(.17,.83,at)
		face_angle=lerpf(flip_from,PI*float(room.s.record_side),turn)
		lp.position.y=disc_height+.178*sin(PI*at)
		lp.rotation=Vector3(face_angle,0.,0.)
		if flipping==0.:
			lp.position.y=disc_height
			if room.s.vinyl and not lifted:start_audio()
	else:
		lp.rotation=Vector3(0,platter.rotation.y,0)
		lp.rotate_object_local(Vector3.RIGHT,face_angle)
	if engage_in>0.:
		engage_in-=dt
		if engage_in<=0. and running and not lifted:start_audio()
	if running and room.music.playing:
		var clock:float=room.music.get_playback_position()
		if known_time>duration()*.77 and clock<duration()*.23:
			if not repeat_side:
				room.music.stop()
				room.s.vinyl=false
				parked=true
				playhead=0.
				known_time=0.
				room.save_game()
			else:
				playhead=clock
				known_time=clock
		else:
			playhead=clock
			known_time=clock
	var stand:=parked or flipping>0.
	arm.rotation.y=lerpf(arm.rotation.y,.075 if stand else needle_yaw(progress()),f)
	var rise:float=.090 if lifted or stand or flipping>0. or engage_in>.06 else 0.
	arm.rotation.x=lerpf(arm.rotation.x,-rise,f)
	selector.rotation.y=lerpf(selector.rotation.y,-.89 if fast else 0.,f)
	lever.rotation.x=lerpf(lever.rotation.x,.69 if lifted or stand else 0.,f)

func timecode(seconds:float) -> String:
	return "%02d:%02d"%[int(seconds)/60,int(seconds)%60]

func draw(hud) -> void:
	var w:float=hud.size.x
	var y:float=hud.size.y
	hud.draw_texture_rect(hud.fade_bottom,Rect2(0,y-133,w,133),false)
	var status:="翻面中" if flipping>0. else ("归座" if parked else ("唱针抬起" if lifted else "播放中"))
	var side:="A" if room.s.record_side==0 else "B"
	hud.line_text(Vector2(36,y-72),"%s 面    %s       %s"%( [side,SIDES[room.s.record_side],status]),22,hud.IVORY,hud.serif)
	var index:float=hover*duration() if hover>=0. else playhead
	hud.line_text(Vector2(w-310,y-73),"%s  /  %s      %s rpm"%[timecode(index),timecode(duration()),"45" if fast else "33⅓"],17,hud.IVORY,hud.mono,275,HORIZONTAL_ALIGNMENT_RIGHT)
	hud.line_text(Vector2(36,y-31),"点击音槽落针    空格 升降    滚轮 选段    Q 转速    R 翻面    L "+("循环" if repeat_side else "单次")+"    E 离开",16)
