extends Node3D
## The courtyard has its own visitor. Every photo is identified at shutter time
## against the actual sight line through the curtains, slats and window frame.
const PERCH:=Vector3(-3.445,1.571,.785)
const BIRCH:=Vector3(-4.241,2.184,1.630)
const FEEDER:=Vector3(-3.410,1.551,.72)
const FIELDS:=["栖在窗前","低头啄食","离开枝头"]
const CAPTIONS:=["看见栗色头顶和淡色脸颊后再按下快门。","窗外的青瓷浅碟里留着几粒粟。","张开的两翼令浅色翼斑连成两条线。"]
const CALLS:=[preload("res://atmosphere/sparrow-call-0.wav"),preload("res://atmosphere/sparrow-call-1.wav"),preload("res://atmosphere/sparrow-call-2.wav"),preload("res://atmosphere/sparrow-call-3.wav")]
var room
var model:Node3D
var head:Node3D
var head_rest:=Transform3D.IDENTITY
var folded:Array[Node3D]=[]
var wings:Array[Node3D]=[]
var wing_rest:Array[Basis]=[]
var pick:StaticBody3D
var kernels:MultiMesh
var voice:=AudioStreamPlayer3D.new()
var state:Dictionary
var phase:="branch"
var age:=0.
var wait:=11.
var live:=0.
var vocal:=3.3
var notes:=0
var day:=-1
var from:=BIRCH
var dest:=PERCH
var next:="perched"
var duration:=1.4
var rng:=RandomNumberGenerator.new()
var home_yaw:=1.13
var tilt:=0.
var feeding:=false
var refill:=0.
var booklet:=false
var selected:=0
var photos:Array[Texture2D]=[]
var record:Dictionary={}
var feedback:=""
var call_day:=-1

func setup(game) -> void:
	room=game
	state=room.s.bird
	state.grain=clampi(int(state.get("grain",2)),0,8)
	state.visits=maxi(0,int(state.get("visits",0)))
	if not state.get("frames") is Dictionary:state.frames={}
	model=preload("res://atmosphere/sparrow.glb").instantiate()
	add_child(model)
	head=model.find_child("AlertHead",true,false)
	head_rest=head.transform
	for side in ["Near","Far"]:
		folded.append(model.find_child("Folded"+side,true,false))
		var wing:Node3D=model.find_child("Flying"+side,true,false)
		wings.append(wing)
		wing_rest.append(wing.basis)
	model.position=BIRCH
	model.rotation.y=home_yaw
	show_wings(false)
	var vessel:Node3D=preload("res://atmosphere/millet-hopper.glb").instantiate()
	add_child(vessel)
	vessel.position=FEEDER
	pick=StaticBody3D.new()
	add_child(pick)
	pick.position=FEEDER+Vector3(.344,.66,-.184)
	pick.set_meta("action","bird_feeder")
	var hit:=BoxShape3D.new()
	hit.size=Vector3(.15,.105,.117)
	room.props.collision(pick,hit,Vector3(.023,0,0))
	var grain:=SphereMesh.new()
	grain.radius=.0017
	grain.height=.0035
	grain.radial_segments=8
	grain.rings=3
	var batch:=MultiMeshInstance3D.new()
	kernels=MultiMesh.new()
	kernels.transform_format=MultiMesh.TRANSFORM_3D
	kernels.mesh=grain
	kernels.instance_count=64
	batch.multimesh=kernels
	batch.material_override=room.props.material("cbac70",.84)
	add_child(batch)
	batch.position=FEEDER
	for i in 64:
		var radius:=.041*sqrt((i+.5)/64.)
		var a:=i*2.39996
		kernels.set_instance_transform(i,Transform3D(Basis(Vector3.UP,a).scaled(Vector3(1.,1.,1.38)),Vector3(cos(a)*radius,.0096+radius*.102,sin(a)*radius)))
	update_seed()
	add_child(voice)
	voice.bus="Courtyard"
	voice.unit_size=1.9
	voice.max_distance=11.
	voice.volume_db=-7.
	rng.seed=7183+room.s.day
	day=room.s.day

func update_seed() -> void:kernels.visible_instance_count=int(state.grain)*8

func stock() -> void:
	if int(state.grain)>=7:
		room.hud.tell("青瓷碟里还有粟。往后让一步，等树上的客人。")
		return
	state.grain=8
	update_seed()
	refill=.46
	room.hands.touch(pick.global_position,"dial",.55)
	room.sfx("tea_leaves",pick.global_position,-15.)
	if phase=="branch":wait=minf(wait,5.4)
	room.hud.tell("粟粒顺着铜管落进窗外的碟子。")
	room.save_game()

func show_wings(spread:bool) -> void:
	for i in 2:
		wings[i].visible=spread
		folded[i].visible=not spread

func fly(target:Vector3,arrival:String) -> void:
	from=model.position
	dest=target
	next=arrival
	phase="flight"
	age=0.
	duration=clampf(.68+from.distance_to(dest)*.53,1.03,2.24)
	feeding=false
	show_wings(true)
	var direction:=dest-from
	model.rotation.y=atan2(-direction.z,direction.x)

func disturb() -> void:
	if phase=="perched":
		fly(BIRCH,"branch")
		vocal=minf(vocal,.32)

func land() -> void:
	phase=next
	age=0.
	model.position=dest
	show_wings(false)
	tilt=0.
	if phase=="perched":
		state.visits+=1
		wait=rng.randf_range(18.,26.)
		home_yaw=1.13+rng.randf_range(-.12,.12)
		vocal=rng.randf_range(1.4,2.9)
		room.save_game()
	else:
		wait=rng.randf_range(10.,19.) if state.grain>0 else rng.randf_range(26.,39.)
		home_yaw=rng.randf_range(-.65,1.05)
	model.rotation=Vector3(0,home_yaw,0)

func chirp() -> void:
	if not room.s.sound or DisplayServer.get_name()=="headless":return
	voice.stream=CALLS[notes%CALLS.size()]
	voice.pitch_scale=rng.randf_range(.91,1.08)
	voice.global_position=model.global_position+Vector3.UP*.062
	voice.play()
	notes+=1
	if room.tape.is_recording and voice.global_position.distance_to(room.camera.global_position)<4.2:
		room.tape.event("sparrow",voice.global_position)
		call_day=room.s.day

func _process(dt:float) -> void:
	if not room or not room.ready_for_play:return
	if room.saving_photo:return
	var lit:bool=room.clockwork.minute>=336. and room.clockwork.minute<1148.
	if not lit:
		if model.visible:
			model.hide()
			phase="branch"
			show_wings(false)
			model.position=BIRCH
			wait=7.8
			age=0.
		return
	model.show()
	if not room.entered or room.mode in ["menu","settings","journal","guide","computer","bird_notes"]:return
	if day!=room.s.day:
		day=room.s.day
		rng.seed=7183+day
	live+=dt
	age+=dt
	vocal-=dt
	refill=maxf(0.,refill-dt)
	if vocal<=0.:
		chirp()
		vocal=rng.randf_range(3.,7.)*(1.6 if room.s.weather==1 else 1.)
	if phase=="flight":
		var t:=clampf(age/duration,0,1)
		var progress:=smoothstep(0.,1.,t)
		model.position=from.lerp(dest,progress)+Vector3(-.19,.25,.018)*sin(t*PI)
		var flap:=sin(t*TAU*8.)*(.61+.20*sin(t*PI))
		for i in 2:wings[i].basis=Basis(Vector3.RIGHT,(-1 if i==0 else 1)*flap)*wing_rest[i]
		model.rotation.z=.15*cos(t*PI)
		if t>=1.:land()
		return
	var beat:=fposmod(age,4.8)
	var was_feeding:=feeding
	feeding=phase=="perched" and state.grain>0 and beat>1.35 and beat<3.03
	var dip:=smoothstep(1.35,1.69,beat)*(1.-smoothstep(2.72,3.03,beat))*(.72+.24*sin(beat*14.)) if feeding else 0.
	tilt=lerpf(tilt,dip,1.-exp(-dt*18.))
	model.rotation.z=-tilt*.49+.017*sin(live*3.1)
	head.transform=head_rest
	head.rotate_y(.27*sin(live*2.38)+.12*sin(live*5.14))
	head.rotate_z(-tilt*.59+.05*sin(live*3.8))
	model.position=(PERCH if phase=="perched" else BIRCH)+Vector3.UP*(.0016*sin(live*4.1))
	if was_feeding and not feeding and phase=="perched" and state.grain>0:
		state.grain-=1
		update_seed()
	if age<wait:return
	if phase=="perched":fly(BIRCH,"branch")
	elif state.grain>0 and (room.s.weather==0 or wait>22.):fly(PERCH,"perched")
	else:
		age=0.
		wait=rng.randf_range(22.1,33.)

func field(cam:Camera3D) -> Dictionary:
	if not model.is_visible_in_tree():return {}
	var at:=model.global_position+Vector3.UP*.054
	var eye:=cam.global_position
	var ray:=at-eye
	if ray.x>=-.01 or cam.is_position_behind(at):return {}
	var viewport:=cam.get_viewport().get_visible_rect()
	var uv:=cam.unproject_position(at)/viewport.size
	if not Rect2(.105,.10,.79,.80).has_point(uv):return {}
	var length:float=cam.unproject_position(at+cam.global_basis.x*.140).distance_to(cam.unproject_position(at))
	if length<viewport.size.y*.031:return {}
	var inner:=eye+ray*((-2.925-eye.x)/ray.x)
	if inner.y<.853 or inner.y>2.56 or inner.z<-1.59 or inner.z>1.44:return {}
	var collision:Dictionary=room.ray(eye,inner)
	if not collision.is_empty() and collision.position.distance_to(inner)>.09:return {}
	if inner.z<room.drapes.grips[0].position.z or inner.z>room.drapes.grips[1].position.z:return {}
	var glass:=eye+ray*((-3.21-eye.x)/ray.x)
	if absf(glass.z+.075)<.026 or absf(glass.y-2.17)<.016:return {}
	var slat:Vector3=eye+ray*((room.shade.CENTER.x-eye.x)/ray.x)
	var drop:=lerpf(.285,1.735,room.shade.amount)
	var pitch_:float=drop/room.shade.COUNT
	if slat.y>room.shade.TOP-drop and slat.y<room.shade.TOP:
		var nearest:=absf(fposmod(room.shade.TOP-slat.y,pitch_)-.5*pitch_)
		if nearest<.002+.039*absf(sin(room.shade.tilt)):return {}
	var which:=2 if phase=="flight" else (1 if feeding else 0)
	return {"pose":which,"day":room.s.day,"time":room.clockwork.stamp,"perch":phase,"distance":snappedf(eye.distance_to(at),.01)}

func photographed(file:String,ctx:Dictionary) -> void:
	if ctx.is_empty():return
	var i:=int(ctx.get("pose",-1))
	if i<0 or i>=3:return
	var tag:=str(i)
	if not state.frames.has(tag):
		state.frames[tag]={"file":file,"day":ctx.day,"time":ctx.time,"distance":ctx.distance}
		room.hud.tell("窗边观察簿新增「"+FIELDS[i]+"」。")
		room.save_game()

func latest_call() -> Dictionary:
	for i in range(room.s.takes.size()-1,-1,-1):
		if "树麻雀" in room.s.takes[i].get("sources",[]):return room.s.takes[i]
	return {}

func open_notes() -> void:
	feedback=""
	booklet=true
	room.set_mode("bird_notes")
	record=latest_call()
	photos.clear()
	for i in 3:
		var file:=str(state.frames.get(str(i),{}).get("file",""))
		photos.append(room.atelier.load_jpeg(room.state.photo_dir.path_join(file),680) if file!="" else null)
	room.hud.queue_redraw()

func close() -> void:
	booklet=false
	photos.clear()
	room.tape.stop_playback()
	room.set_mode("play")

func input(e:InputEvent) -> void:
	if not e is InputEventKey or not e.pressed or e.echo:return
	match e.physical_keycode:
		KEY_ESCAPE,KEY_T:close()
		KEY_LEFT,KEY_RIGHT:selected=posmod(selected+(-1 if e.physical_keycode==KEY_LEFT else 1),3)
		KEY_V:
			if not record.is_empty():
				if room.tape.playing!="":room.tape.stop_playback()
				else:room.tape.cue(record.file)
			else:feedback="把门边的录音机带来。听见叫声时让磁带继续转几秒。"
		KEY_ENTER,KEY_KP_ENTER:
			if photos[selected]:
				close()
				room.light_table.open(state.frames[str(selected)].file)
			else:feedback="举起房内相机，把这种姿态拍进画面。"
	room.hud.queue_redraw()

func draw(ui) -> void:
	var v:Vector2=ui.size
	var sc:=minf(1.46,minf((v.x-54.)/1020.,(v.y-48.)/626.))
	var start:=(v-Vector2(1020,626)*sc)*.5
	ui.draw_rect(Rect2(Vector2.ZERO,v),Color("#102522d9"))
	ui.draw_set_transform(start,0,Vector2.ONE*sc)
	var ink:=Color("#26392f")
	var teal:=Color("#486754")
	ui.draw_rect(Rect2(0,0,1020,626),Color("#e9e4cb"))
	ui.draw_texture_rect(preload("res://post/writing-paper.jpg"),Rect2(0,0,1020,626),false,Color(1,1,1,.14))
	ui.line_text(Vector2(46,46),"COURTYARD FIELD NOTES   /   ROOM 07",16,teal,ui.mono)
	ui.line_text(Vector2(44,109),"窗边观察簿",45,ink,ui.serif)
	ui.line_text(Vector2(709,62),"树麻雀    Passer montanus",21,ink,ui.serif)
	ui.line_text(Vector2(709,92),"来访 %02d 次    /    已留影 %d 种姿态"%[state.visits,state.frames.size()],16,teal)
	ui.draw_line(Vector2(45,133),Vector2(975,133),teal,1.4)
	for i in 3:
		var p:=Vector2(47+i*313,167)
		ui.draw_rect(Rect2(p,Vector2(299,239)),Color("#f5efde"))
		if selected==i:ui.draw_rect(Rect2(p,Vector2(299,239)).grow(2.5),teal,false,2.)
		var r:=Rect2(p+Vector2(9,10),Vector2(281,175))
		ui.draw_rect(r,Color("#ced0bb"))
		if photos[i]:
			var tex:=photos[i]
			var dims:=tex.get_size()*minf(r.size.x/tex.get_width(),r.size.y/tex.get_height())
			ui.draw_texture_rect(tex,Rect2(r.get_center()-dims*.5,dims),false)
		else:
			ui.draw_arc(r.get_center(),17,0,TAU,48,Color("#99a28c"),1.,true)
			ui.draw_line(r.get_center()-Vector2(7,0),r.get_center()+Vector2(7,0),teal)
		ui.line_text(p+Vector2(11,215),"%02d   %s"%[i+1,FIELDS[i]],19,ink,ui.serif)
	ui.line_text(Vector2(48,450),CAPTIONS[selected],21,ink,ui.serif)
	var item:Dictionary=state.frames.get(str(selected),{})
	if not item.is_empty():ui.line_text(Vector2(48,484),"第 %d 天　 %s　 镜头至主体 %.2f m"%[item.day,item.time,item.distance],16,teal,ui.mono)
	else:ui.line_text(Vector2(48,484),"还没有这张照片。",16,teal)
	ui.line_text(Vector2(48,531),("磁带  /  "+str(record.title)+"　 %.1f 秒"%record.seconds) if not record.is_empty() else "声音档案　/　等一声窗外的啁啾",18,teal)
	ui.draw_line(Vector2(45,552),Vector2(975,552),teal)
	ui.line_text(Vector2(48,588),feedback if feedback!="" else "← → 选照片　 Enter 看原片　 V 播放实录　 T 合上",17,ink)
	ui.draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
