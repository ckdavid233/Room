extends Node3D
## Latent exposures remain separate until development. The characteristic curve
## combines recorded light from both shutter openings before silver density.
const STOCK:=["滨岸细粒","午后银盐","夜班钨丝"]
const ASA:=[100,400,800]
const TEMP:=[18,20,22,24]
const LIMIT:=6
var room
var data:Dictionary
var current:Dictionary
var root_path:=""
var model:Node3D
var tank:=Node3D.new()
var lid:Node3D
var reel:Node3D
var cartridge:Node3D
var stand:StaticBody3D
var view:Transform3D
var old_fov:=64.
var active:=false
var publishing:=false
var oscillation:=0.
var angle:=0.
var direction:=0
var agitate:=false
var over:=false
var dirty:=0.
var index:=-1
var showing:=false
var negative:=false
var selected:=0
var cached:Texture2D
var selection:=0
var heat_index:=1
var status:=""

func setup(game) -> void:
	room=game
	root_path=room.state.root_dir.path_join("rolls")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(root_path))
	data=room.s.silver
	if not data.get("library") is Array:data.library=[]
	if not data.get("active") is Dictionary:data.active={}
	current=data.active
	if not current.is_empty() and (not current.has_all(["id","phase","frames","number","stock","ready","turns","seconds","temperature","dose"]) or not str(current.id).is_valid_int()):
		current={}
		data.active=current
	index=data.library.size()-1
	global_position=room.atelier.bench.to_global(Vector3(.625,.832,.045))
	rotation.y=PI
	model=preload("res://silver/estuary-tank.glb").instantiate()
	add_child(model)
	add_child(tank)
	var shell:=model.find_child("TankShell",true,false) as Node3D
	shell.reparent(tank,false)
	lid=model.find_child("InversionLid",true,false)
	lid.reparent(tank,false)
	reel=model.find_child("SpiralReel",true,false)
	reel.position=Vector3(-.018,.002,.091)
	cartridge=model.find_child("Roll135",true,false)
	cartridge.position=Vector3(.049,.002,.084)
	cartridge.rotation.y=2.36
	stand=StaticBody3D.new()
	add_child(stand)
	stand.set_meta("action","film_tank")
	var shape:=BoxShape3D.new()
	shape.size=Vector3(.144,.172,.170)
	room.props.collision(stand,shape,Vector3(0,.084,.017))
	if not current.is_empty():selection=current.stock
	refresh_model()

func phase() -> String:return str(current.get("phase","empty"))
func folder(entry:Dictionary) -> String:return root_path.path_join(str(entry.id))
func progress_dir(entry:Dictionary,file:String) -> String:return folder(entry).path_join(file)
func armed() -> bool:return phase()=="camera" and bool(current.get("use_camera",true))
func advanceable() -> bool:return armed() and not bool(current.ready) and current.frames.size()<LIMIT

func load_roll() -> void:
	if phase()!="empty":return
	var id:=str(int(Time.get_unix_time_from_system()*1000.))
	var n:int=data.library.size()+1
	current={"id":id,"number":n,"phase":"camera","stock":selection,"frames":[],"ready":true,"turns":0,"seconds":0.,"temperature":TEMP[heat_index],"dose":0.,"use_camera":true,"note":""}
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder(current)))!=OK:
		current={}
		status="无法建立胶卷文件夹"
		return
	data.active=current
	over=false
	room.sfx("dial",global_position,-15.)
	status="胶卷已装好。P 举起相机，用 F 曝光。"
	room.save_game()
	refresh_model()

func rewind() -> void:
	if phase()!="camera":return
	if current.frames.is_empty():
		room.hud.tell("这卷还没有曝光。")
		return
	current.phase="sealed"
	current.ready=false
	over=false
	room.sfx("blinds",room.camera.global_position,-19.)
	room.hud.tell("已回卷。回到放大机旁的冲洗罐。")
	refresh_model()
	room.save_game()

func film_keys(key:int) -> bool:
	if phase()!="camera":return false
	if key==KEY_L:
		current.use_camera=not current.use_camera
		room.hud.tell("正在使用 135 胶卷" if current.use_camera else "已切回即时照片")
		room.save_game()
		return true
	if not armed():return false
	match key:
		KEY_X:
			if advanceable():
				current.ready=true
				over=false
				room.sfx("dial",room.camera.global_position,-18.)
				room.save_game()
			elif current.frames.size()>=LIMIT:room.hud.tell("六格已拍完。按 U 回卷。")
		KEY_Y:
			if not current.ready and not current.frames.is_empty() and current.frames.back().files.size()==1:
				over=not over
				room.hud.tell("重曝已准备。F 将光叠在上一格上。" if over else "已取消重曝")
		KEY_U:rewind()
		_:return false
	return true

func can_expose() -> bool:
	if not armed():return true
	if current.ready or over:return true
	room.hud.tell("按 X 过片，Y 重曝，或 U 回卷。")
	return false

func capture(image:Image,rec:Dictionary,commission:bool) -> bool:
	var repeat:bool=over and not current.frames.is_empty()
	var i:int=current.frames.size()-1 if repeat else current.frames.size()
	if i<0 or i>=LIMIT:return false
	var fn:="latent-%02d%s.png"%[i+1,"b" if repeat else "a"]
	if image.save_png(ProjectSettings.globalize_path(progress_dir(current,fn)))!=OK:return false
	if repeat:
		current.frames[i].files.append(fn)
		current.frames[i].double=true
	else:
		current.frames.append({"files":[fn],"record":rec.duplicate(true),"commission":commission,"double":false,"time":int(Time.get_unix_time_from_system()*1000.)})
	over=false
	current.ready=false
	room.save_game()
	room.hud.tell("第 %d 格已曝光。%s"%[i+1,"U 回卷" if current.frames.size()==LIMIT else "X 过片　 /　 Y 双重曝光"])
	return true

func readout() -> String:
	if not armed():return ""
	var n:int=mini(LIMIT,current.frames.size()+(1 if current.ready else 0))
	return "135 / %d　 %02d / 06　 %s"%[ASA[current.stock],n,"重曝待发" if over else ("已过片" if current.ready else "待过片")]

func open() -> void:
	if room.mode!="play":return
	active=true
	showing=false
	status=""
	view=room.camera.transform
	old_fov=room.camera.fov
	room.set_mode("film_tank")
	room.hud.notice=""
	room.camera.global_position=to_global(Vector3(.125,.262,.365))
	room.camera.look_at(to_global(Vector3(0,.081,.022)))
	room.camera.fov=40.
	refresh_model()

func close() -> void:
	if publishing:return
	showing=false
	active=false
	agitate=false
	angle=0.
	tank.rotation.z=0.
	room.camera.transform=view
	room.camera.fov=old_fov
	room.set_mode("play")
	room.save_game()

func refresh_model() -> void:
	reel.visible=phase() not in ["bath","fixing"]
	cartridge.visible=phase() not in ["camera","bath"]
	lid.position.y=.120

func start_bath() -> void:
	if phase()!="sealed":return
	current.phase="bath"
	current.temperature=TEMP[heat_index]
	current.turns=0
	current.seconds=0.
	current.dose=0.
	direction=0
	oscillation=0.
	angle=0.
	status="转动密封罐，让新鲜药液流过片芯。"
	room.sfx("water",global_position,-14.)
	refresh_model()
	room.save_game()

func invert(a:float) -> void:
	if phase()!="bath":return
	angle=clampf(a,-.04,2.81)
	# Count only complete outward-and-back inversions past both detents.
	if direction==0 and angle>2.18:direction=1
	if direction==1 and angle<.31:
		current.turns+=1
		direction=0
		current.dose+=.21
		room.sfx("water",global_position,-18.)
	tank.rotation.z=angle
	tank.position.y=.058*sin(minf(PI*.5,angle))
	tank.position.x=-.032*sin(angle)

func _process(dt:float) -> void:
	if not room or not room.ready_for_play:return
	if phase()=="fixing" and not publishing:publish();return
	if phase()!="bath" or not active or room.in_transition:return
	var elapsed:=minf(dt,.15)
	current.seconds+=elapsed
	current.dose+=elapsed*pow(1.065,float(current.temperature)-20.)*(.80 if direction==0 else 1.04)
	if agitate:
		oscillation+=elapsed*3.1
		invert((.5-.5*cos(oscillation))*2.62)
	dirty+=elapsed
	if dirty>=2.:
		room.save_game()
		dirty=0.

func fix() -> void:
	if phase()!="bath":return
	if current.seconds<4.:
		status="潜影刚开始显现，再等一会儿。"
		return
	current.phase="fixing"
	agitate=false
	tank.rotation.z=0.
	tank.position=Vector3.ZERO
	var ratio:=float(current.dose)/16.
	current.note="薄底片" if ratio<.76 else ("高密度" if ratio>1.43 else "阶调舒展")
	room.sfx("tongs",global_position,-13.)
	refresh_model()
	room.save_game()

func image_of(file:String) -> Texture2D:
	if not FileAccess.file_exists(file):return null
	var im:=Image.load_from_file(ProjectSettings.globalize_path(file))
	if not im or im.is_empty():return null
	return ImageTexture.create_from_image(im)

func develop_frame(row:Dictionary,i:int) -> Dictionary:
	var first:=image_of(progress_dir(current,row.files[0]))
	if not first:return {}
	var gate:=SubViewport.new()
	gate.size=first.get_size()
	gate.disable_3d=true
	gate.render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(gate)
	var frame:=TextureRect.new()
	gate.add_child(frame)
	frame.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	frame.size=Vector2(gate.size)
	frame.texture=first
	var chemistry:=ShaderMaterial.new()
	chemistry.shader=preload("res://silver/density.gdshader")
	var second:Texture2D=image_of(progress_dir(current,row.files[1])) if row.files.size()>1 else null
	chemistry.set_shader_parameter("overprint",second if second else first)
	chemistry.set_shader_parameter("twice",second!=null)
	var dose:=clampf(float(current.dose)/16.,.36,2.1)
	chemistry.set_shader_parameter("contrast",.76+dose*.26)
	chemistry.set_shader_parameter("fog",.045+.029*dose)
	chemistry.set_shader_parameter("grain",[.032,.073,.123][current.stock])
	chemistry.set_shader_parameter("speed",[-.11,.12,.36][current.stock]+log(dose)*.54)
	chemistry.set_shader_parameter("sensitivity",[Vector3(.21,.66,.13),Vector3(.27,.59,.14),Vector3(.35,.53,.12)][current.stock])
	chemistry.set_shader_parameter("seed",.12+i*.72+current.number*.16)
	frame.material=chemistry
	var fn:="%d_%s-卷%02d-%02d_%d.jpg"%[row.time,room.state.HOURS[row.record.hour],current.number,i+1,row.record.day]
	var neg:="negative-%02d.jpg"%(i+1)
	var ok:=true
	for reverse in [false,true]:
		chemistry.set_shader_parameter("negative",reverse)
		gate.render_target_update_mode=SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		var im:=gate.get_texture().get_image()
		if not im or im.is_empty():ok=false;break
		if reverse:
			ok=im.save_jpg(ProjectSettings.globalize_path(progress_dir(current,neg)),.965)==OK
		else:
			var rec:Dictionary=row.record.duplicate(true)
			rec.iso=ASA[current.stock]
			rec.description+=" | 135 %03d-%02d | inversions %d | density %.2f"%[current.number,i+1,current.turns,dose]
			rec["silver"]={"roll":current.number,"frame":i+1,"stock":current.stock,"double":second!=null,"dose":dose}
			ok=preload("res://camera/photo_exif.gd").write_jpeg(im,room.state.photo_dir.path_join(fn),rec)==OK
			if ok:room.s.shots[fn]=rec
		if not ok:break
	gate.queue_free()
	return {"positive":fn,"negative":neg} if ok else {}

func make_sheet(entry:Dictionary,opposite:bool) -> bool:
	var gate:=SubViewport.new()
	gate.disable_3d=true
	gate.render_target_update_mode=SubViewport.UPDATE_DISABLED
	gate.size=Vector2i(1958,1144)
	add_child(gate)
	var page=preload("res://silver/contact.gd").new()
	page.room=room
	page.roll=entry
	page.inverted=opposite
	for row:Dictionary in entry.frames:
		var file:String=progress_dir(entry,row.negative) if opposite else room.state.photo_dir.path_join(row.positive)
		var tex:Texture2D=room.atelier.load_jpeg(file,620)
		page.frames.append(tex)
	gate.add_child(page)
	page.size=Vector2(gate.size)
	gate.render_target_update_mode=SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var image:=gate.get_texture().get_image()
	var file:=progress_dir(entry,"negative-strip.jpg" if opposite else "contact.jpg")
	var ok:bool=image and not image.is_empty() and image.save_jpg(ProjectSettings.globalize_path(file),.965)==OK
	gate.queue_free()
	return ok

func publish() -> void:
	if publishing or phase()!="fixing":return
	publishing=true
	status="正在定影与制作接触印样"
	var success:=true
	for i in current.frames.size():
		var row:Dictionary=current.frames[i]
		if row.has("positive") and FileAccess.file_exists(room.state.photo_dir.path_join(row.positive)) and FileAccess.file_exists(progress_dir(current,row.negative)):continue
		var result:=await develop_frame(row,i)
		if result.is_empty():success=false;break
		row.merge(result,true)
		if row.record.has("visitor"):room.visitor.photographed(row.positive,row.record.visitor)
		if row.commission and not int(row.record.hour) in room.s.stamps:
			var h:int=row.record.hour
			room.s.stamps.append(h)
			room.s.prints[str(h)]=row.positive
			room.hang_print(h,row.positive)
		room.save_game()
	if success:success=await make_sheet(current,false)
	if success:success=await make_sheet(current,true)
	if not success:
		current.phase="retry"
		status="写入失败。检查磁盘空间后按 E 继续定影。"
		publishing=false
		room.save_game()
		return
	data.library.append(current.duplicate(true))
	current={}
	data.active=current
	index=data.library.size()-1
	selected=0
	publishing=false
	room.photo_count=room.state.photo_files().size()
	room.save_game()
	refresh_model()
	if active:show_book()
	room.hud.tell("接触印样已晾好。挑一格送进放大机。")

func show_book() -> void:
	if data.library.is_empty():return
	index=clampi(index,0,data.library.size()-1)
	var entry:Dictionary=data.library[index]
	cached=image_of(progress_dir(entry,"negative-strip.jpg" if negative else "contact.jpg"))
	showing=cached!=null
	selected=clampi(selected,0,entry.frames.size()-1)

func select_print() -> void:
	if not showing:return
	var row:Dictionary=data.library[index].frames[selected]
	if room.atelier.choose_custom(row.positive):
		close()
		room.atelier.enter_station()
		room.atelier.lab.select_negative(room.atelier.Story.CUSTOM)
		room.hud.tell("第 %02d 格已放进片夹。"%(selected+1))

func proof_rect(v:Vector2) -> Rect2:
	var dims:=cached.get_size()*minf((v.x-70.)/cached.get_width(),(v.y-122.)/cached.get_height())
	return Rect2((v-dims)*.5-Vector2(0,17),dims)

func cell(i:int,v:Vector2) -> Rect2:
	var rect:=proof_rect(v)
	var ratio:=rect.size/Vector2(1780,1040)
	return Rect2(rect.position+Vector2(85+(i%3)*547,217+floori(i/3.)*393)*ratio,Vector2(520,281)*ratio)

func input(e:InputEvent) -> void:
	if publishing:return
	if showing and e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and e.pressed:
		for i in data.library[index].frames.size():
			if cell(i,room.hud.size).has_point(e.position):
				selected=i
				if e.double_click:select_print()
				break
		return
	if e is InputEventMouseMotion and phase()=="bath" and not showing and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		agitate=false
		invert(angle-e.relative.y*.019)
	if e is InputEventKey and e.physical_keycode==KEY_G and not e.echo and phase()=="bath" and not showing:
		agitate=e.pressed
		if agitate:oscillation=acos(clampf(1.-2.*angle/2.62,-1,1))
		return
	if not e is InputEventKey or not e.pressed or e.echo:return
	var k:int=e.physical_keycode
	if k==KEY_ESCAPE:
		if showing:showing=false
		else:close()
		return
	if showing:
		match k:
			KEY_V:negative=not negative;show_book()
			KEY_LEFT:selected=posmod(selected-1,data.library[index].frames.size())
			KEY_RIGHT:selected=posmod(selected+1,data.library[index].frames.size())
			KEY_PAGEUP,KEY_PAGEDOWN:
				index=posmod(index+(-1 if k==KEY_PAGEUP else 1),data.library.size());show_book()
			KEY_ENTER,KEY_KP_ENTER:select_print()
			KEY_J:showing=false
		return
	match k:
		KEY_J:show_book()
		KEY_P:
			close()
			room.toggle_camera()
		KEY_1,KEY_2,KEY_3:
			if phase()=="empty":selection=k-KEY_1
		KEY_R:
			if phase() in ["empty","sealed"]:heat_index=(heat_index+1)%TEMP.size()
		KEY_U:rewind()
		KEY_E,KEY_ENTER,KEY_KP_ENTER:
			match phase():
				"empty":load_roll()
				"sealed":start_bath()
				"bath":fix()
				"retry":current.phase="fixing"
				"camera":close();room.toggle_camera()

func draw(ui) -> void:
	var v:Vector2=ui.size
	if showing and cached:
		ui.draw_rect(Rect2(Vector2.ZERO,v),Color("#171e1afb"))
		ui.draw_texture_rect(cached,proof_rect(v),false)
		var bounds:=cell(selected,v).grow(4.)
		var ix:=Color("#edb76a")
		for corner in [bounds.position,bounds.position+Vector2(bounds.size.x,0),bounds.end,bounds.position+Vector2(0,bounds.size.y)]:
			var dir:Vector2=(bounds.get_center()-corner).sign()
			ui.draw_line(corner,corner+Vector2(18.*dir.x,0),ix,2.8,true)
			ui.draw_line(corner,corner+Vector2(0,18.*dir.y),ix,2.8,true)
		ui.line_text(Vector2(33,v.y-53),"卷 %03d   /   第 %02d 格   ·   单击或左右键选片   ·   双击或 Enter 送入放大机"%[data.library[index].number,selected+1],18)
		ui.line_text(Vector2(33,v.y-26),"V 查看底片或正片　 PageUp / PageDown 翻卷　 J 收回",15,ui.PALE)
		return
	ui.draw_texture_rect(ui.fade_top,Rect2(0,0,v.x,150),false)
	ui.draw_texture_rect(ui.fade_bottom,Rect2(0,v.y-145,v.x,145),false)
	ui.line_text(Vector2(34,40),"滨岸银盐   /   135 冲洗罐",23,ui.IVORY,ui.serif)
	ui.line_text(Vector2(36,68),"ESTUARY FILM LAB    ·    接触印样 %02d 卷"%data.library.size(),15,ui.PALE,ui.mono)
	var note:=""
	match phase():
		"empty":note="1 滨岸细粒 100　 2 午后银盐 400　 3 夜班钨丝 800　 E 装卷"
		"camera":note="P 举起相机　 已曝光 %d / 6　 U 提前回卷"%current.frames.size()
		"sealed":note="R 变更浴温　 E 开始显影　 建议在 20°C 左右完成两次以上翻转"
		"bath":note="按住 G 翻转，或用左键上下拖动罐身　 E 停显并定影　 离开操作台会暂停计时"
		"fixing":note="正在制作正片、底片条和接触印相"
		"retry":note="E 重试定影"
	var caption:String="%s   /   %d °C"%[STOCK[selection],TEMP[heat_index]]
	if phase()=="bath":caption="%04.1f 秒　 %d °C　 翻转 %d 次　 建议约 18 秒"%[current.seconds,current.temperature,current.turns]
	ui.line_text(Vector2(34,v.y-91),caption,22,ui.IVORY,ui.mono)
	ui.line_text(Vector2(34,v.y-53),note,17)
	ui.line_text(Vector2(34,v.y-25),"J 翻看接触印样　 Esc 离开     "+status,15,ui.PALE)
