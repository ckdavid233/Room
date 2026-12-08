extends Node3D
## A seated interaction uses the regular camera rig; no body or lid animation.
## The sink runs only for a brief, cancellable hand wash.
const KEYS:=[ "toilet","flush","washbasin" ]
const BOWL:=Vector3(2.411,.48,-4.999)
const BUTTON:=Vector3(2.405,.927,-5.175)
const TAP:=Vector3(1.78,1.005,-3.124)
const PALM:=Vector3(1.80,.927,-3.184)
const WASH_SECONDS:=2.7
const FLUSH_SECONDS:=3.4
const WASH_REACH:=1.30
const WATER=preload("res://home/faucet_water.gd")
var house
var room
var flow
var water_sound:=AudioStreamPlayer3D.new()
var cistern:=AudioStreamPlayer3D.new()
var washing:=false
var elapsed:=0.
var cooldown:=0.
var flushes:=0
var washes:=0

func setup(parent_house) -> void:
	house=parent_house
	room=house.room
	house.hit(BUTTON+Vector3(0,0,.021),Vector3(.23,.14,.046),"flush")
	house.hit(TAP+Vector3(.05,-.045,-.07),Vector3(.54,.23,.32),"washbasin")
	house.loop_at(water_sound,"faucet",TAP,-19.)
	house.loop_at(cistern,"flush",Vector3(2.411,.52,-5.05),-14.,false)
	set_process(false)

func prompt(key:String) -> String:
	match key:
		"toilet":
			return "先把手里的东西放下" if room.props.held!=null else "E   坐下使用马桶"
		"flush":
			return "水箱正在回补" if cooldown>0. else "E   按下水箱冲水钮"
		"washbasin":
			if washing:return "正在洗手 · E 停止"
			return "先把手里的东西放下" if room.props.held!=null else "E   打开面盆水龙头洗手"
	return ""

func use(key:String) -> void:
	match key:
		"toilet":
			if room.props.held!=null:
				room.hud.tell("先把手里的东西放下。")
				return
			if washing:finish_wash(false)
			house.sit("toilet")
		"flush":
			if cooldown>0.:return
			room.hands.touch(BUTTON,"press",.42)
			if DisplayServer.get_name()!="headless":
				cistern.play()
			cooldown=FLUSH_SECONDS
			flushes+=1
			room.hud.tell("已冲水。可以到面盆洗手。")
			set_process(true)
		"washbasin":
			if washing:
				finish_wash(false)
				return
			if room.props.held!=null:
				room.hud.tell("先把手里的东西放下。")
				return
			if room.camera.global_position.distance_to(TAP)>WASH_REACH:
				room.hud.tell("靠近面盆再洗手。")
				return
			if not flow:
				flow=WATER.new()
				add_child(flow)
				# Reuse the inexpensive kitchen stream, scaled from its nozzle
				# onto the shallower bowl without touching the kitchen system.
				var s:=Vector3(.68,.37,.68)
				flow.transform=Transform3D(Basis.from_scale(s),TAP-WATER.OUTLET*s)
			washing=true
			elapsed=0.
			room.hands.touch(PALM,"tap",WASH_SECONDS)
			flow.set_running(true,false)
			house.play_loop(water_sound,true)
			room.hud.tell("把手伸到水下，洗手中。")
			set_process(true)

func finish_wash(completed:bool) -> void:
	washing=false
	elapsed=0.
	if flow:flow.set_running(false,false)
	house.play_loop(water_sound,false)
	if room.hands.impulse_at.is_equal_approx(PALM):
		room.hands.impulse_duration=0.
	if completed:
		washes+=1
		room.hud.tell("洗好了。水龙头已关闭。")
	elif room.mode=="play":
		room.hud.tell("水龙头已关闭。")
	if cooldown<=0.:set_process(false)

func _process(dt:float) -> void:
	cooldown=maxf(0.,cooldown-dt)
	if washing:
		if room.mode!="play" or room.camera.global_position.distance_to(TAP)>WASH_REACH or room.props.held!=null:
			finish_wash(false)
		else:
			elapsed+=dt
			if elapsed>=WASH_SECONDS:finish_wash(true)
	if not washing and cooldown<=0.:set_process(false)
