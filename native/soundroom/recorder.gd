extends Node3D
## Only the in-game Room bus feeds the recorder. Playback has an independent
## path to the output, so a loudspeaker never feeds its own recording back.
const AT:=Vector3(-.81,1.093,2.555)
const LIMIT:=24.
const BINS:=92
var room
var folder:String
var bus:int
var effect:=AudioEffectRecord.new()
var player:=AudioStreamPlayer3D.new()
var device:Node3D
var reels:Array[Node3D]=[]
var play_key:Node3D
var record_key:Node3D
var play_rest:=0.
var record_rest:=0.
var is_recording:=false
var elapsed:=0.
var meter:=0.
var tags:Dictionary={}
var selected:=0
var playing:=""
var current_file:=""
var phase:=0.
var interval:=0.
var capture_day:=1
var capture_hour:=1

func setup_bus() -> void:
	bus=AudioServer.get_bus_index("Room")
	if bus<0:
		AudioServer.add_bus()
		bus=AudioServer.bus_count-1
		AudioServer.set_bus_name(bus,"Room")
		AudioServer.set_bus_send(bus,"Master")
	effect.format=AudioStreamWAV.FORMAT_16_BITS
	AudioServer.add_bus_effect(bus,effect)

func setup(game) -> void:
	room=game
	folder=room.state.root_dir.path_join("tapes")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var good:Array=[]
	for raw in room.s.takes:
		if raw is Dictionary and _valid(raw):
			var seconds:float=raw.seconds
			var a:=clampf(float(raw.get("in",0)),0,maxf(0.,seconds-.50))
			var b:=clampf(float(raw.get("out",seconds)),a+.50,seconds)
			raw["in"]=a
			raw["out"]=b
			good.append(raw)
	room.s.takes=good
	selected=maxi(good.size()-1,0)
	if not room.s.score_file.is_empty() and find_take(room.s.score_file).is_empty():room.s.score_file=""
	add_child(player)
	player.position=Vector3(1.88,1.10,-2.40)
	player.unit_size=1.9
	player.max_distance=14
	player.volume_db=-2
	player.finished.connect(_play_done)
	var timber:StandardMaterial3D=room.finish.walnut.duplicate()
	timber.uv1_scale=Vector3(.38,.31,1)
	var brass:StandardMaterial3D=room.props.material("937b52",.43,.73)
	room.props.visual(self,room.props.box_model(Vector3(.458,.025,.27)),timber,AT+Vector3(.00,-.014,.040))
	for x in [-.158,.158]:
		room.props.visual(self,room.props.box_model(Vector3(.021,.116,.016)),brass,AT+Vector3(x,-.077,.157))
		var angle:MeshInstance3D=room.props.visual(self,room.props.box_model(Vector3(.014,.014,.194)),brass,AT+Vector3(x,-.070,.071))
		angle.rotation.x=-.55
	room.make_block(AT+Vector3(0,-.015,.025),Vector3(.455,.036,.269),"recorder")
	var pick:=room.make_block(AT+Vector3(0,.034,-.004),Vector3(.27,.076,.173),"recorder") as StaticBody3D
	pick.name="RecorderCradle"
	var felt:StandardMaterial3D=room.props.material("646052",.97)
	room.props.visual(self,room.props.box_model(Vector3(.266,.004,.163)),felt,AT)
	device=preload("res://soundroom/field07.glb").instantiate()
	add_child(device)
	device.position=AT+Vector3(-.009,.003,-.004)
	device.rotation.y=PI-.16
	device.visible=not room.s.recorder
	for n in ["ReelLeft","ReelRight"]:
		var part:=device.find_child(n,true,false) as Node3D
		if part:reels.append(part)
	play_key=device.find_child("PlayKey",true,false)
	record_key=device.find_child("RecordKey",true,false)
	if play_key:play_rest=play_key.position.y
	if record_key:record_rest=record_key.position.y
	room.terminal.tape=self
	set_process(false)

func _valid(row:Dictionary) -> bool:
	var file:Variant=row.get("file","")
	return file is String and file==file.get_file() and file.begins_with("Field_") and file.ends_with(".wav") and FileAccess.file_exists(folder.path_join(file)) and float(row.get("seconds",0))>.49 and row.get("wave") is PackedFloat32Array and row.wave.size()==BINS and row.get("title") is String

func find_take(file:String) -> Dictionary:
	for row in room.s.takes:
		if row.file==file:return row
	return {}

func current() -> Dictionary:
	if room.s.takes.is_empty():return {}
	return room.s.takes[clampi(selected,0,room.s.takes.size()-1)]

func dock() -> void:
	if room.s.recorder and is_recording:finish()
	room.s.recorder=not room.s.recorder
	device.visible=not room.s.recorder
	room.sfx("peg",AT,-8)
	room.hud.tell("已挂上随身录音机。按 V 录音，再按一次收带，最长 24 秒。" if room.s.recorder else "录音机已归位。录下的声音可以在电脑上剪辑和回放。")
	room.save_game()

func toggle() -> void:
	if not room.s.recorder:
		room.hud.tell("门边的小搁板上放着一台随身录音机。")
		return
	if is_recording:
		finish()
		return
	stop_playback()
	room.sfx("dial",null,-10)
	tags.clear()
	elapsed=0.
	interval=0.
	capture_hour=room.s.hour
	capture_day=room.s.day
	is_recording=true
	effect.set_recording_active(true)
	set_process(true)
	room.hud.tell("磁带走带中   /   V 收带")

func event(name_:String,at:Variant) -> void:
	if not is_recording:return
	var key:=""
	if name_.begins_with("step") or name_.begins_with("wool"):key="脚步"
	elif name_ in ["shutter","clock","tongs","peg"]:key="暗房"
	elif name_ in ["linen","curtain","cushion"]:key="布面"
	elif name_=="alarm":key="双铃闹钟"
	elif name_=="sparrow":key="树麻雀"
	elif name_=="stylus":key="唱针"
	elif name_=="ceramic":key="瓷器"
	elif name_=="water":key="水声"
	elif name_=="drawer" or name_=="wood":key="木器"
	elif name_=="paper" or name_=="book_hit":key="书页"
	elif name_ in ["tea_leaves","tea_sip"]:key="茶席"
	if key!="":
		var gain:=1.
		if at is Vector3:gain=clampf(1.4/(1.+room.camera.global_position.distance_to(at)),.18,1.)
		tags[key]=minf(3.,float(tags.get(key,0))+gain*.8)

func waveform(wav:AudioStreamWAV) -> PackedFloat32Array:
	var pcm:=wav.data
	var channels:=2 if wav.stereo else 1
	var frames:=pcm.size()/(channels*2)
	var values:=PackedFloat32Array()
	values.resize(BINS)
	for i in BINS:
		var lo:=floori(float(i)*frames/BINS)
		var hi:=floori(float(i+1)*frames/BINS)
		var energy:=0.
		var peak:=0.
		var count:=0
		for frame in range(lo,hi,maxi(1,(hi-lo)/192)):
			for c in channels:
				var sample:=float(pcm.decode_s16((frame*channels+c)*2))/32768.
				energy+=sample*sample
				peak=maxf(peak,absf(sample))
				count+=1
		values[i]=minf(1.,sqrt(energy/maxi(count,1))*.67+peak*.33)
	return values

func finish() -> void:
	if not is_recording:return
	is_recording=false
	effect.set_recording_active(false)
	var take:=effect.get_recording()
	if take and take.get_length()>=1.25:
		var file:="Field_%s.wav"%str(Time.get_unix_time_from_system()).replace(".","-")
		var parts:Array=tags.keys()
		parts.sort_custom(func(a,b):return tags[a]>tags[b])
		var a:String=parts[0] if parts.size()>0 else "房间底噪"
		var title:="%s的%s"%[room.state.HOURS[capture_hour],a]
		if parts.size()>1 and tags[parts[1]]>.38:title="%s · %s"%[a,parts[1]]
		var secs:=take.get_length()
		# save_to_wav adds an extension only when missing. Rename the complete
		# file into place before publishing its metadata in room.cfg.
		var path:=folder.path_join(file)
		var temp:=folder.path_join("writing_"+file)
		var result:=take.save_to_wav(temp)
		if result==OK:result=DirAccess.rename_absolute(ProjectSettings.globalize_path(temp),ProjectSettings.globalize_path(path))
		if result==OK:
			room.s.takes.append({"file":file,"title":title,"seconds":secs,"wave":waveform(take),"in":0.,"out":secs,"day":capture_day,"hour":capture_hour,"sources":parts})
			selected=room.s.takes.size()-1
			room.hud.tell("磁带 %02d   /   %s   ·   %.1f 秒"%[selected+1,title,secs])
		else:room.hud.tell("磁带未能写入，请检查存档盘空间。")
	else:room.hud.tell("这段太短了。让磁带至少转两秒再收带。")
	elapsed=0
	meter=0
	set_process(player.playing)
	room.terminal._refresh()
	room.save_game()

func cue(file:String,from:= -1.) -> void:
	if is_recording:finish()
	var row:=find_take(file)
	if row.is_empty():return
	if current_file!=file:
		var stream:=AudioStreamWAV.load_from_file(folder.path_join(file))
		if not stream:
			room.hud.tell("这盘磁带无法读取。")
			return
		player.stream=stream
		current_file=file
	playing=file
	player.play(clampf(from if from>=0 else float(row["in"]),row["in"],row["out"]-.01))
	set_process(true)

func _play_done() -> void:
	playing=""
	set_process(is_recording)
	room.terminal._refresh()

func stop_playback() -> void:
	player.stop()
	playing=""
	set_process(is_recording)

func move_selection(direction:int) -> void:
	if room.s.takes.is_empty():return
	stop_playback()
	selected=posmod(selected+direction,room.s.takes.size())

func trim(side:String,step:float) -> void:
	var row:=current()
	if row.is_empty():return
	if side=="in":row["in"]=clampf(row["in"]+step,0,row["out"]-.5)
	else:row["out"]=clampf(row["out"]+step,row["in"]+.5,row.seconds)
	if player.playing:cue(row.file)
	room.save_game()

func soundtrack() -> void:
	var row:=current()
	if row.is_empty():return
	room.s.score_file="" if room.s.score_file==row.file else row.file
	room.save_game()

func trimmed_copy(row:Dictionary) -> AudioStreamWAV:
	if row.is_empty():return null
	var src:=AudioStreamWAV.load_from_file(folder.path_join(row.file))
	if not src or src.format!=AudioStreamWAV.FORMAT_16_BITS:return null
	var stride:=4 if src.stereo else 2
	var first:=roundi(src.mix_rate*float(row["in"]))*stride
	var last:=roundi(src.mix_rate*float(row["out"]))*stride
	var wav:=AudioStreamWAV.new()
	wav.mix_rate=src.mix_rate
	wav.format=src.format
	wav.stereo=src.stereo
	wav.data=src.data.slice(first,last)
	return wav

func play_edition(path:String) -> void:
	if playing=="@edition":
		stop_playback()
		return
	if is_recording:finish()
	if not FileAccess.file_exists(path):return
	var stream:=AudioStreamWAV.load_from_file(path)
	if not stream:return
	current_file=""
	playing="@edition"
	player.stream=stream
	player.play()
	set_process(true)

func _process(delta:float) -> void:
	if is_recording:
		elapsed+=delta
		var peak:=maxf(AudioServer.get_bus_peak_volume_left_db(bus,0),AudioServer.get_bus_peak_volume_right_db(bus,0))
		meter=lerpf(meter,db_to_linear(peak),minf(1.,delta*13.))
		var loc:Vector3=room.camera.global_position
		if room.air.rainfall>.36:
			tags["雨窗"]=float(tags.get("雨窗",0))+delta*room.air.rainfall*lerpf(.45,1.25,room.air.vent)/(1.+absf(loc.x+3.17)*.8)
		if room.music.playing:
			var tag:="B 面钢琴" if room.s.record_side==1 else "A 面黑胶"
			tags[tag]=float(tags.get(tag,0))+delta/(1.+loc.distance_to(room.music.global_position)*.62)
		if room.tea.heater.playing or room.tea.pouring.playing:
			tags["茶席"]=float(tags.get("茶席",0))+delta/(.72+loc.distance_to(room.tea.to_global(room.tea.pot_home))*.75)
		if elapsed>=LIMIT:finish()
	elif player.playing:
		var row:=find_take(playing)
		if not row.is_empty() and player.get_playback_position()>=float(row["out"]):stop_playback()
	if device.visible:
		phase=fmod(phase+delta*2.9,TAU)
		for reel in reels:reel.rotation.y=phase
		if play_key:play_key.position.y=play_rest-(.002 if player.playing else 0.)
		if record_key:record_key.position.y=record_rest-(.002 if is_recording else 0.)
	interval+=delta
	if interval>.075:
		interval=0
		if room.terminal.page==room.terminal.Page.TAPES and room.terminal.active:room.terminal._refresh()

func shutdown() -> void:
	if is_recording:finish()
	stop_playback()
