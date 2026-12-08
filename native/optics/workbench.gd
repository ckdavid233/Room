extends RefCounted
const Studio=preload("res://optics/studio.gd")
const VIEW:=Rect2(24,109,646,363)
const NAMES:=["光泽检验球","手锤铜壶","电影摄影机"]
const FINISHES:=["电镀外壳","锤纹铜面","机身表面"]
const MODES:=["光栅","混合光追","路径追踪"]
const PAPER:=Color("#e5e3d3")
const INK:=Color("#213834")
const MUTED:=Color("#596a5e")
const GOLD:=Color("#b68945")
const LIGHT:=Color("#f3f1dd")
var terminal
var room
var view:SubViewport
var studio
var archive:Dictionary
var profile:Dictionary
var reference:Texture2D
var film=preload("res://film.gd").new()
var dir:=""
var item:=0
var settle_frames:=0
var preview_wait:=0.
var preview_token:=0
var preview_busy:=false
var preview:ImageTexture
var generation:=0
var working:=false
var active:=false
var receipt:=""
var completed:=0
var drag:=""
var last_mouse:=Vector2.ZERO
var compare:=false
var split:=.50
var latency:=0.
var usage:=0

func defaults(id:int) -> Dictionary:
	return {"rough":[.23,.38,.60][id],"metal":[.94,.90,.18][id],"yaw":[-.42,.55,-.61][id],"light":0.,"card":true,"wire":false,"mode":1,"bounces":2,"proof":{}}

func setup(game,term) -> void:
	room=game
	terminal=term
	dir=room.state.root_dir.path_join("optics")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	archive={"item":0,"profiles":[]}
	var saved:Dictionary=room.s.optics
	var records:Array=saved.get("profiles",[]) if saved.get("profiles") is Array else []
	for i in 3:
		var d:=defaults(i)
		var old:Dictionary=records[i] if i<records.size() and records[i] is Dictionary else {}
		for k in d:
			if typeof(old.get(k))==typeof(d[k]):d[k]=old[k]
		d.rough=clampf(d.rough,.03,1.)
		d.metal=clampf(d.metal,0.,1.)
		d.mode=clampi(d.mode,0,2)
		d.bounces=clampi(d.bounces,1,6)
		if not is_finite(d.yaw):d.yaw=0.
		if not is_finite(d.light):d.light=0.
		archive.profiles.append(d)
	item=clampi(int(saved.get("item",0)),0,2)
	archive.item=item
	room.s.optics=archive

func ensure() -> void:
	if view:return
	view=SubViewport.new()
	view.size=Vector2i(768,432)
	view.world_3d=World3D.new()
	view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	view.msaa_3d=Viewport.MSAA_DISABLED
	view.screen_space_aa=Viewport.SCREEN_SPACE_AA_FXAA
	terminal.add_child(view)
	studio=Studio.new()
	view.add_child(studio)
	studio.setup()

func open() -> void:
	active=true
	generation+=1
	ensure()
	select_item(item)

func release_view() -> void:
	if view:
		view.render_target_update_mode=SubViewport.UPDATE_DISABLED
		view.queue_free()
		view=null
		studio=null
	preview=null
	preview_wait=0.
	settle_frames=0
	preview_token+=1

func leave() -> void:
	if not active:return
	active=false
	generation+=1
	drag=""
	room.save_game()
	if not working:release_view()

func select_item(id:int) -> void:
	item=posmod(id,3)
	archive.item=item
	profile=archive.profiles[item]
	reference=null
	compare=false
	receipt=""
	var proof:Dictionary=profile.proof
	var name_:String=str(proof.get("file",""))
	if not name_.is_empty() and name_==name_.get_file() and FileAccess.file_exists(dir.path_join(name_)):
		var image:=Image.load_from_file(ProjectSettings.globalize_path(dir.path_join(name_)))
		if image and not image.is_empty():reference=ImageTexture.create_from_image(image)
	studio.subject(item)
	apply_all()

func apply_all() -> void:
	studio.choose_renderer(profile.mode,profile.bounces)
	studio.adjust(profile.rough,profile.metal,profile.yaw,profile.light,profile.card)
	studio.wire(profile.wire)
	draw_frames()

func draw_frames() -> void:
	# During RT edits the previous good image remains visible. Incomplete
	# renderer histories and heavy proof exposures never reach the dashboard.
	preview_token+=1
	preview_wait=.075 if studio.mode>0 else 0.
	settle_frames=16 if studio.mode>0 else 1
	view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	terminal._refresh()

func change_material() -> void:
	studio.adjust(profile.rough,profile.metal,profile.yaw,profile.light,profile.card)
	draw_frames()

func process(delta:float) -> void:
	if not active or working or preview_busy or settle_frames<=0:return
	preview_wait-=delta
	if preview_wait>0.:return
	refresh_preview()

func refresh_preview() -> void:
	preview_busy=true
	var token:=preview_token
	var gate:=view
	var frames:=settle_frames
	settle_frames=0
	gate.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	for i in frames:
		await RenderingServer.frame_post_draw
		if not active or token!=preview_token or working or gate!=view:
			preview_busy=false
			return
	gate.render_target_update_mode=SubViewport.UPDATE_DISABLED
	var image:=gate.get_texture().get_image()
	if image and not image.is_empty():
		if preview and Vector2i(preview.get_size())==image.get_size():preview.update(image)
		else:preview=ImageTexture.create_from_image(image)
	preview_busy=false
	terminal._refresh()

func capture() -> void:
	if working or not active:return
	working=true
	preview_token+=1
	completed=0
	receipt=""
	drag=""
	compare=false
	var token:=generation
	var gate:=view
	var id:=item
	var recorded:Dictionary=profile.duplicate(true)
	var mode:int=studio.mode
	var count:=24 if mode>0 and not profile.wire else 1
	if mode==2 and "rtgi_fpt_reference" in studio.env:studio.env.set("rtgi_fpt_reference",true)
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	for i in 3:await RenderingServer.frame_post_draw
	var image:Image=await film.expose(gate,count,func(done:int,_total:int):
		completed=done
		if active:terminal._refresh())
	if mode==2 and studio and "rtgi_fpt_reference" in studio.env:studio.env.set("rtgi_fpt_reference",false)
	working=false
	if not active:
		release_view()
		return
	if token==generation and item==id and image and not image.is_empty():
		var name_:="sample-%d-%d.png"%[item+1,int(Time.get_unix_time_from_system()*1000)]
		var file:=dir.path_join(name_)
		if image.save_png(ProjectSettings.globalize_path(file))==OK:
			profile.proof={"file":name_,"mode":mode,"rough":recorded.rough,"metal":recorded.metal,"bounces":recorded.bounces,"samples":count,"triangles":studio.triangles,"card":recorded.card,"wire":recorded.wire}
			reference=ImageTexture.create_from_image(image)
			compare=true
			split=.5
			latency=film.duration_ms*.001
			usage=film.readbacks
			receipt="已留样   %d 帧   ·   %.1f 秒"%[count,latency]
			room.save_game()
		else:receipt="样张没有写入，请检查磁盘空间。"
	draw_frames()

func key(code:int) -> void:
	if working:return
	match code:
		KEY_TAB:select_item(item+1)
		KEY_1,KEY_2,KEY_3:
			var desired:=code-KEY_1
			if desired>0 and not studio.rt_capable:receipt="此显卡使用光栅，可以照常保存样张。"
			else:profile.mode=desired
			apply_all()
		KEY_W:
			profile.wire=not profile.wire
			studio.wire(profile.wire)
			draw_frames()
		KEY_G:
			profile.card=not profile.card
			change_material()
		KEY_B:
			profile.bounces=posmod(int(profile.bounces),6)+1
			apply_all()
		KEY_A,KEY_D:
			profile.yaw=wrapf(profile.yaw+(-.20 if code==KEY_A else .20),-PI,PI)
			change_material()
		KEY_J,KEY_K:
			profile.light=clampf(profile.light+(-.16 if code==KEY_J else .16),-1.47,1.47)
			change_material()
		KEY_UP,KEY_DOWN:
			profile.rough=clampf(profile.rough+(.07 if code==KEY_UP else -.07),.03,1.)
			change_material()
		KEY_M:
			profile.metal=0. if profile.metal>.78 else (.5 if profile.metal<.25 else 1.)
			change_material()
		KEY_C:capture()
		KEY_X:
			compare=not compare if reference else false
			terminal._refresh()
		KEY_R:
			var saved:Dictionary=profile.proof
			archive.profiles[item]=defaults(item)
			archive.profiles[item].proof=saved
			select_item(item)
		_:return
	room.save_game()

func set_bar(p:Vector2) -> void:
	var value:=clampf((p.x-705.)/279.,0.,1.)
	match drag:
		"rough":profile.rough=clampf(value,.03,1.)
		"metal":profile.metal=value
		"light":profile.light=lerpf(-1.47,1.47,value)
	change_material()

func click(p:Vector2) -> void:
	if working:return
	last_mouse=p
	if VIEW.has_point(p):
		if compare and absf(p.x-(VIEW.position.x+VIEW.size.x*split))<17.:drag="split"
		else:drag="rotate"
	elif Rect2(24,54,275,44).has_point(p):key(KEY_TAB)
	elif Rect2(686,81,315,46).has_point(p):key(KEY_1+clampi(floori((p.x-690)/103.),0,2))
	elif Rect2(698,152,295,43).has_point(p):drag="rough";set_bar(p)
	elif Rect2(698,220,295,43).has_point(p):drag="metal";set_bar(p)
	elif Rect2(698,285,295,43).has_point(p):drag="light";set_bar(p)
	elif Rect2(699,351,137,46).has_point(p):key(KEY_W)
	elif Rect2(844,351,143,46).has_point(p):key(KEY_G)
	elif Rect2(699,406,286,46).has_point(p):key(KEY_B)
	elif Rect2(701,484,137,54).has_point(p):key(KEY_C)
	elif Rect2(848,484,137,54).has_point(p):key(KEY_X)

func motion(p:Vector2) -> void:
	if working or drag.is_empty():return
	match drag:
		"split":
			split=clampf((p.x-VIEW.position.x)/VIEW.size.x,.03,.97)
			terminal._refresh()
		"rotate":
			profile.yaw=wrapf(profile.yaw+(p.x-last_mouse.x)*.010,-PI,PI)
			change_material()
		_:set_bar(p)
	last_mouse=p

func release() -> void:
	if drag!="":
		drag=""
		room.save_game()

func label(s:String,x:float,y:float,sz:int,color:=INK,font:Font=null,width:float=-1.,align:=HORIZONTAL_ALIGNMENT_LEFT) -> void:
	terminal.draw_string(font if font else terminal.regular,Vector2(x,y),s,align,width,sz,color)

func button(r:Rect2,s:String,on:=false) -> void:
	terminal.draw_rect(r,INK if on else Color("#d1d3c4"))
	label(s,r.position.x,r.position.y+r.size.y*.66,16,LIGHT if on else INK,terminal.bold,r.size.x,HORIZONTAL_ALIGNMENT_CENTER)

func slider(title:String,y:float,value:float,value_text:String) -> void:
	label(title,704,y,17,INK,terminal.bold)
	label(value_text,874,y,16,MUTED,terminal.mono,111,HORIZONTAL_ALIGNMENT_RIGHT)
	var pos:=Vector2(705,y+19)
	terminal.draw_rect(Rect2(pos,Vector2(279,3)),Color("#adb4a6"))
	terminal.draw_rect(Rect2(pos,Vector2(value*279,3)),GOLD)
	terminal.draw_circle(pos+Vector2(value*279,1),5.8,INK,true,-1,true)

func draw() -> void:
	if not studio:return
	terminal.draw_rect(Rect2(0,41,1024,535),PAPER)
	label("%s   ›"%NAMES[item],26,88,28,INK,terminal.serif)
	label("%d 个三角面   ·   %d 个材质槽"%[studio.triangles,studio.surface_count],300,85,15,MUTED,terminal.mono)
	label("渲染方式",705,74,16,MUTED,terminal.bold)
	for i in 3:button(Rect2(700+97*i,88,93,32),MODES[i],studio.mode==i)
	terminal.draw_rect(VIEW,Color("#24312c"))
	if preview:terminal.draw_texture_rect(preview,VIEW,false)
	elif not working:label("正在准备预览…",VIEW.position.x+20.,VIEW.position.y+35.,16,LIGHT)
	if compare and reference:
		var width:=VIEW.size.x*split
		var box:=Rect2(VIEW.position,Vector2(width,VIEW.size.y))
		var sample:=Vector2(reference.get_size())
		terminal.draw_texture_rect_region(reference,box,Rect2(0,0,sample.x*split,sample.y))
		var edge:=VIEW.position.x+width
		terminal.draw_line(Vector2(edge,VIEW.position.y),Vector2(edge,VIEW.end.y),LIGHT,2)
		terminal.draw_rect(Rect2(VIEW.position+Vector2(7,8),Vector2(133,26)),Color("#20312ad9"))
		label("留样  "+MODES[int(profile.proof.mode)],VIEW.position.x+15,VIEW.position.y+27,14,LIGHT)
		terminal.draw_rect(Rect2(VIEW.end.x-65,VIEW.position.y+8,55,26),Color("#20312ad9"))
		label("实况",VIEW.end.x-56,VIEW.position.y+27,14,LIGHT)
	terminal.draw_rect(VIEW,Color("#53635a"),false,1.)
	slider(FINISHES[item]+"粗糙度",151,profile.rough,"%.2f"%profile.rough)
	slider("金属度",217,profile.metal,"%.2f"%profile.metal)
	slider("灯架方位",283,(profile.light+1.47)/2.94,"%+.0f°"%rad_to_deg(profile.light))
	button(Rect2(702,351,135,42),"W  三角网",profile.wire)
	button(Rect2(846,351,138,42),"G  红色反光板",profile.card)
	button(Rect2(702,405,282,41),"B   间接光反弹     %d 次"%profile.bounces,studio.mode>0)
	button(Rect2(702,486,136,49),"C  留样",true)
	button(Rect2(848,486,136,49),"X  对照",compare)
	var note:String
	if profile.wire:note="细看轮廓上的三角面；表面锤纹来自法线贴图。 " if item==1 else "三角网来自当前模型的索引缓冲。转动可看轮廓密度。"
	elif compare:note="拖动白线比较留样与实况，再改变粗糙度或灯位。"
	elif profile.rough>.60:note="粗糙表面把软箱的窄亮带摊开。把灯架移到侧面观察。"
	elif profile.metal>.65:note="低粗糙金属会映出灯箱边缘。打开红板，观察边缘反色。"
	else:note="切换光栅和路径追踪，观察红板旁的地面与接触阴影。"
	label(note,25,507,17,INK)
	label(receipt if receipt!="" else "Tab 换样   ·   拖动旋转   ·   1 / 2 / 3 渲染   ·   ↑ ↓ 粗糙度",25,539,14,MUTED)
	if not working and preview and (settle_frames>0 or preview_busy):
		terminal.draw_rect(Rect2(VIEW.position+Vector2(12,VIEW.size.y-46),Vector2(125,31)),Color("#20312adb"))
		label("正在更新",VIEW.position.x+20,VIEW.end.y-24,15,LIGHT)
	if working:
		terminal.draw_rect(Rect2(VIEW.position+Vector2(12,VIEW.size.y-46),Vector2(225,31)),Color("#20312ae6"))
		label("正在曝光   %02d / %02d"%[completed,24 if studio.mode>0 and not profile.wire else 1],VIEW.position.x+23,VIEW.end.y-24,15,LIGHT,terminal.mono)
