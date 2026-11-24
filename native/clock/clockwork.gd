extends Node3D
const HOURS:=[432.,946.,1104.,1268.]
const SPEED:=[0.,1.,8.,40.]
const SPEED_LABELS:=["定格","实时","8 倍","40 倍"]
var room
var data:Dictionary
var minute:=946.
var seconds:=0.
var stamp:="15:46"
var solar=preload("res://clock/daylight.gd").new()
var alarm_hand:Node3D
var hour_hand:Node3D
var min_hand:Node3D
var sec_hand:Node3D
var hammer:Node3D
var escapement:AudioStreamPlayer3D
var bells:AudioStreamPlayer3D
var ringing:=0.
var ring_phase:=0.
var ticked:=-1
var acoustic:=0.
var swing:=0.
var rendered_minute:=-1
var display_second:=-1
var held:=false
var last_angle:=0.
var pose:Transform3D
var fov:=64.
var alarm_at:=432
var snooze_at:=-1.
var marker:StaticBody3D
var quiet:=false

func setup(game) -> void:
	room=game
	data=room.s.chronometer
	minute=float(data.get("minute",HOURS[int(room.s.hour)]))
	if not is_finite(minute) or minute<0. or minute>=1440. or band(minute)!=int(room.s.hour):minute=HOURS[int(room.s.hour)]
	data.speed=clampi(int(data.get("speed",2)),0,3)
	data.armed=bool(data.get("armed",false))
	alarm_at=posmod(int(data.get("alarm",432)),1440)
	snooze_at=float(data.get("snooze",-1.))
	seconds=minute*60.
	position=Vector3(-2.432,.519,-2.31)
	rotation.y=.24
	var model:Node3D=preload("res://clock/nagisa.glb").instantiate()
	add_child(model)
	alarm_hand=model.find_child("AlarmHand",true,false)
	hour_hand=model.find_child("HourHand",true,false)
	min_hand=model.find_child("MinuteHand",true,false)
	sec_hand=model.find_child("SweepHand",true,false)
	hammer=model.find_child("Striker",true,false)
	marker=StaticBody3D.new()
	add_child(marker)
	marker.set_meta("action","clockwork")
	var shape:=BoxShape3D.new()
	shape.size=Vector3(.153,.206,.088)
	room.props.collision(marker,shape,Vector3(0,.102,0))
	escapement=voice(.28,2.8,-18.)
	bells=voice(1.1,9.,-8.)
	bells.stream=preload("res://clock/twin-bell.ogg")
	solar.setup(room)
	update_face()
	remember()

func voice(unit:float,range_:float,volume:float) -> AudioStreamPlayer3D:
	var player:=AudioStreamPlayer3D.new()
	add_child(player)
	player.position=Vector3.UP*.092
	player.bus="Room"
	player.unit_size=unit
	player.max_distance=range_
	player.volume_db=volume
	return player

static func time_text(m:float) -> String:
	var whole:=posmod(floori(m),1440)
	return "%02d:%02d"%[floori(whole/60.),whole%60]
static func band(m:float) -> int:
	if m>=335. and m<682.:return 0
	if m>=682. and m<1045.:return 1
	if m>=1045. and m<1192.:return 2
	return 3

func remember() -> void:
	data.minute=minute
	data.alarm=alarm_at
	data.snooze=snooze_at

func set_minute(target:float) -> void:
	minute=fposmod(target,1440.)
	seconds=minute*60.
	room.s.hour=band(minute)
	rendered_minute=-1
	update_face()
	remember()

func update_face() -> void:
	stamp=time_text(minute)
	hour_hand.rotation.z=-TAU*fposmod(minute,720.)/720.
	min_hand.rotation.z=-TAU*fposmod(minute,60.)/60.
	sec_hand.rotation.z=-TAU*fposmod(floorf(seconds*2.)*.5,60.)/60.
	alarm_hand.rotation.z=-TAU*float(alarm_at%720)/720.

func cycle_speed() -> void:
	data.speed=(int(data.speed)+1)%SPEED.size()
	room.hud.tell("房间时间   ·   "+SPEED_LABELS[int(data.speed)])
	room.save_game()

func _process(dt:float) -> void:
	if not room or not room.ready_for_play:return
	var live:bool=room.entered and not room.in_transition and room.mode not in ["menu","gallery","journal","settings","guide","harbour_ticket","sleep","post_folio"]
	var prev:=minute
	var day:int=room.s.day
	if live and int(data.speed)>0:
		seconds+=dt*float(SPEED[data.speed])
		if seconds>=86400.:
			seconds=fmod(seconds,86400.)
			room.s.day+=1
		minute=seconds/60.
		if int(room.s.hour)!=band(minute):
			room.s.hour=band(minute)
			if not room.atelier.session_lit:room.apply_hour()
		var absolute:float=float(room.s.day)*1440.+minute
		var before:float=day*1440.+prev
		if snooze_at>=0. and before<snooze_at and absolute>=snooze_at:
			ring()
		elif data.armed and floori((before-float(alarm_at))/1440.)!=floori((absolute-float(alarm_at))/1440.):
			ring()
	if display_second!=floori(seconds*2.):
		display_second=floori(seconds*2.)
		update_face()
	var whole:=floori(minute)
	if whole!=rendered_minute:
		rendered_minute=whole
		room.terminal.set_clock(stamp)
		if not room.atelier.session_lit:solar.sample(minute)
		remember()
	if live and room.camera.global_position.distance_squared_to(global_position)<5.8 and not room.get_viewport().disable_3d:
		acoustic+=dt
		if acoustic>=.5:
			acoustic=fmod(acoustic,.5)
			ticked=1-ticked if ticked>=0 else 0
			escapement.stream=preload("res://clock/tock.ogg") if ticked else preload("res://clock/tick.ogg")
			if data.speed and ringing<=0.:escapement.play()
	if ringing>0. and live:
		ringing=maxf(0.,ringing-dt)
		ring_phase+=dt
		hammer.rotation.z=.37*sin(ring_phase*79.)
		if not bells.playing and ringing>.95:bells.play()
		if ringing<=0.:silence()

func ring() -> void:
	ringing=9.
	ring_phase=0.
	snooze_at=-1
	bells.play()
	room.tape.event("alarm",global_position)
	room.hud.tell("床头的双铃响了。对准闹钟按 E 停铃。")
	remember()

func silence() -> void:
	ringing=0.
	hammer.rotation.z=0.
	bells.stop()

func snooze() -> void:
	snooze_at=float(room.s.day)*1440.+minute+5.
	silence()
	remember()
	room.save_game()
	room.hud.tell("止铃杆已按下，五分钟后再响。")

func open() -> void:
	if ringing>0.:
		silence()
		room.hud.tell("闹铃已停")
		return
	pose=room.camera.transform
	fov=room.camera.fov
	room.set_mode("clockwork")
	room.camera.global_position=to_global(Vector3(.013,.145,.383))
	room.camera.look_at(to_global(Vector3(0,.104,0.)))
	room.camera.fov=37.
	room.hud.notice=""
	quiet=false

func close() -> void:
	held=false
	room.camera.transform=pose
	room.camera.fov=fov
	room.set_mode("play")
	room.save_game()

func arm() -> void:
	data.armed=not data.armed
	snooze_at=-1
	if not data.armed:silence()
	room.sfx("switch",global_position,-16.)
	remember()
	room.save_game()

func dial_angle(p:Vector2) -> float:
	var cam:Camera3D=room.camera
	var from:=to_local(cam.project_ray_origin(p))
	var dir:=global_basis.inverse()*cam.project_ray_normal(p)
	if absf(dir.z)<.00001:return INF
	var hit:=from+dir*((.038-from.z)/dir.z)
	var r:=Vector2(hit.x,hit.y-.091)
	if r.length()>.071 or r.length()<.012:return INF
	return atan2(r.x,r.y)
	
func shift_alarm(minutes:int) -> void:
	alarm_at=posmod(alarm_at+minutes,1440)
	data.armed=true
	snooze_at=-1
	update_face()
	remember()
	room.hud.queue_redraw()

func input(e:InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index==MOUSE_BUTTON_LEFT:
			var a:=dial_angle(e.position)
			held=e.pressed and is_finite(a)
			if held:last_angle=a
			if not e.pressed:room.save_game()
		elif e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			shift_alarm((1 if e.button_index==MOUSE_BUTTON_WHEEL_UP else -1)*(15 if e.shift_pressed else 1))
			room.save_game()
	if e is InputEventMouseMotion and held:
		var a:=dial_angle(e.position)
		if is_finite(a):
			var steps:=roundi(angle_difference(last_angle,a)*720./TAU)
			if steps:
				shift_alarm(steps)
				last_angle+=steps*TAU/720.
	if e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_E,KEY_ESCAPE:close()
			KEY_R:arm()
			KEY_LEFT,KEY_RIGHT:
				shift_alarm((-1 if e.physical_keycode==KEY_LEFT else 1)*(15 if e.shift_pressed else 1))
				room.save_game()
			KEY_A:shift_alarm(720);room.save_game()
			KEY_SPACE:
				if ringing>0.:
					snooze()
				elif data.armed:
					close()
					room.sleep_to(band(alarm_at),alarm_at)
			KEY_H:quiet=not quiet
