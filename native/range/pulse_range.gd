extends CanvasLayer
## An original light-calibration attraction. The device only lights inert rings;
## nothing in this private world or its score can mutate the apartment save.
const TIME_LIMIT:=45.
const CAPACITY:=6
const AIM_SPEED:=.00215
const HALL_TEX=preload("res://surfaces/plaster-color.jpg")
const FLOOR_TEX=preload("res://surfaces/plaster-color.jpg")
const CONCRETE_NORMAL=preload("res://surfaces/plaster-normal.jpg")
var room
var root_ui:Control
var screen:TextureRect
var overlay:Control
var portal:SubViewport
var hall:Node3D
var eye:Camera3D
var instrument:Node3D
var core:StandardMaterial3D
var pulse_material:StandardMaterial3D
var bevel_cache:Dictionary={}
var readouts:Array[Dictionary]=[]
var transient:Array[Dictionary]=[]
var pressed:Dictionary={}
var active:=false
var ended:=false
var old_disable:=false
var yaw:=0.
var pitch:=0.
var gaze_sway:=Vector2.ZERO
var view_kick:=0.
var kick_velocity:=0.
var kick_peak:=0.
var charge:=CAPACITY
var wait_refill:=0.
var cooldown:=0.
var pulse_now:=false
var remaining:=TIME_LIMIT
var score:=0
var best:=0
var attempts:=0
var hits:=0
var chain:=0
var series:=1
var player:=Vector3(0.,1.61,8.8)
var walker:=Vector2.ZERO
var elapsed:=0.
var flash:=0.
var hit_flash:=0.
var sound:AudioStreamPlayer
var impact_sound:AudioStreamPlayer
var pulse_bank:AudioStreamWAV
var contact_bank:AudioStreamWAV
var reset_bank:AudioStreamWAV

class ReadoutHUD extends Control:
	var run
	const TEXT:=Color("#e6ebe0")
	const DIM:=Color("#a7b9b5")
	const MINT:=Color("#a6f0d3")
	const AMBER:=Color("#f2bb72")
	func text(at:Vector2,value:String,px:int,colour:=TEXT) -> void:
		draw_string(ThemeDB.fallback_font,at,value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,colour)
	func _draw() -> void:
		if not run:return
		var w:=size.x
		var h:=size.y
		var mid:=size*.5
		draw_rect(Rect2(20,20,357,110),Color("#172125e4"))
		draw_rect(Rect2(20,20,5,110),MINT)
		text(Vector2(41,48),"栖间设备室  /  极光校准场",20)
		text(Vector2(41,77),"批次 %02d    计时 %02d 秒"%[run.series,ceili(run.remaining)],18,MINT)
		text(Vector2(41,107),"得分 %04d    连续命中 ×%d"%[run.score,run.chain],18)
		draw_rect(Rect2(w-270,20,250,90),Color("#172125e4"))
		text(Vector2(w-251,48),"感光电容",18)
		for i in 6:
			draw_rect(Rect2(w-251+i*34.,62,26,14),MINT if i<run.charge else Color("#556164"))
		if run.wait_refill>0.:
			draw_rect(Rect2(w-251,90,196.,3),Color("#46554f"))
			draw_rect(Rect2(w-251,90,196.*(1.-run.wait_refill/.92),3),AMBER)
		draw_rect(Rect2(20,h-60,minf(w-40,710),39),Color("#172125e8"))
		text(Vector2(36,h-34),"WASD 移动  ／  鼠标瞄准＋左键脉冲  ／  R 补充  ／  ESC 返回电脑",17)
		if run.ended:
			draw_rect(Rect2(mid-Vector2(220,90),Vector2(440,180)),Color("#131d22ec"))
			draw_rect(Rect2(mid-Vector2(220,90),Vector2(440,3)),MINT)
			text(mid-Vector2(186,47),"校准完成",30)
			text(mid-Vector2(186,9),"得分 %d    命中 %d / %d    最佳 %d"%[run.score,run.hits,run.attempts,run.best],19,MINT)
			text(mid+Vector2(-186,44),"Enter  再来一轮     Esc  返回电脑",18)
		else:
			var gap:float=6.+run.flash*19.
			var accent:=AMBER if run.hit_flash>.02 else MINT
			for direction:Vector2 in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
				draw_line(mid+direction*gap,mid+direction*(gap+6.),accent,1.6,true)
			draw_circle(mid,1.8,accent,true,-1,true)

func setup(game) -> void:
	room=game
	layer=41
	hide()
	set_physics_process(false)

func enter() -> void:
	if active or not is_instance_valid(room):return
	if not portal:build()
	active=true
	old_disable=room.get_viewport().disable_3d
	room.set_mode("pulse_range")
	room.get_viewport().disable_3d=true
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	portal.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	show()
	resize_portal()
	reset_round()
	set_physics_process(true)

func leave() -> void:
	if not active:return
	active=false
	set_physics_process(false)
	pressed.clear()
	pulse_now=false
	sound.stop()
	impact_sound.stop()
	portal.render_target_update_mode=SubViewport.UPDATE_DISABLED
	hide()
	room.get_viewport().disable_3d=old_disable
	room.set_mode("computer")

func input_event(event:InputEvent) -> void:
	if not active:return
	if event is InputEventKey:
		var code:int=event.physical_keycode if event.physical_keycode else event.keycode
		pressed[code]=event.pressed
		if not event.pressed or event.echo:return
		if code==KEY_ESCAPE:
			leave()
		elif ended and code in [KEY_ENTER,KEY_KP_ENTER]:
			reset_round()
		elif code==KEY_R and not ended:
			refill()
		elif code==KEY_SPACE and not ended:
			pulse_now=true
	elif event is InputEventMouseMotion and not ended:
		yaw-=event.screen_relative.x*AIM_SPEED
		pitch=clampf(pitch-event.screen_relative.y*AIM_SPEED,-.86,.75)
		gaze_sway=(gaze_sway+event.screen_relative*.0018).limit_length(.13)
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed and not ended:
		pulse_now=true

func reset_round() -> void:
	ended=false
	remaining=TIME_LIMIT
	elapsed=0.
	score=0
	hits=0
	attempts=0
	chain=0
	series=1
	charge=CAPACITY
	wait_refill=0.
	cooldown=0.
	pulse_now=false
	flash=0.
	hit_flash=0.
	kick_peak=0.
	view_kick=0.
	kick_velocity=0.
	gaze_sway=Vector2.ZERO
	player=Vector3(0.,1.61,8.8)
	walker=Vector2.ZERO
	yaw=0.
	pitch=0.
	for entry in transient:
		for node in entry.nodes:node.queue_free()
	transient.clear()
	for entry in readouts:
		entry.node.position=entry.base
		entry.node.rotation=Vector3.ZERO
		entry.until=0.
		entry.ring.material_override=entry.ready
	update_eye()

func resize_portal() -> void:
	if not portal:return
	var viewport_size:=root_ui.get_viewport_rect().size
	portal.size=Vector2i((viewport_size*minf(1.,1920./maxf(1.,viewport_size.x))).round()).max(Vector2i(640,360))

func build() -> void:
	root_ui=Control.new()
	root_ui.mouse_filter=Control.MOUSE_FILTER_IGNORE
	root_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root_ui)
	root_ui.resized.connect(resize_portal)
	portal=SubViewport.new()
	portal.name="CalibrationWorld"
	portal.world_3d=World3D.new()
	portal.own_world_3d=false
	portal.size=Vector2i(1280,720)
	portal.msaa_3d=Viewport.MSAA_2X
	portal.use_taa=false
	portal.render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(portal)
	screen=TextureRect.new()
	screen.mouse_filter=Control.MOUSE_FILTER_IGNORE
	screen.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	screen.stretch_mode=TextureRect.STRETCH_SCALE
	screen.texture=portal.get_texture()
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_ui.add_child(screen)
	overlay=ReadoutHUD.new()
	overlay.run=self
	overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_ui.add_child(overlay)
	hall=Node3D.new()
	portal.add_child(hall)
	eye=Camera3D.new()
	eye.fov=70
	eye.near=.035
	hall.add_child(eye)
	eye.make_current()
	build_hall()
	build_instrument()
	sound=AudioStreamPlayer.new()
	sound.volume_db=-10.
	add_child(sound)
	impact_sound=AudioStreamPlayer.new()
	impact_sound.volume_db=-15.
	add_child(impact_sound)
	pulse_bank=wave(76.,477.,.23,.85)
	contact_bank=wave(310.,660.,.23,.60)
	reset_bank=wave(173.,390.,.32,.44)

func paint(c:Color,rough:=.75,metal:=0.,texture:Texture2D=null,uv_scale:=1.) -> StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.albedo_color=c
	m.roughness=rough
	m.metallic=metal
	m.albedo_texture=texture
	m.uv1_scale=Vector3.ONE*uv_scale
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

func lit(c:Color,e:=.7) -> StandardMaterial3D:
	var m:=paint(c)
	m.emission_enabled=true
	m.emission=c
	m.emission_energy_multiplier=e
	return m

func box(parent:Node3D,at:Vector3,size_:Vector3,material:Material) -> MeshInstance3D:
	var node:=MeshInstance3D.new()
	var mesh:=BoxMesh.new()
	mesh.size=size_
	node.mesh=mesh
	node.material_override=material
	node.position=at
	parent.add_child(node)
	return node

func chamfered(parent:Node3D,at:Vector3,extent:Vector3,cut:float,material:Material) -> MeshInstance3D:
	# Small machined edge, enough to show a specular break against large faces.
	var key:=Vector4(extent.x,extent.y,extent.z,cut)
	var mesh: ArrayMesh=bevel_cache.get(key)
	if not mesh:
		var h:=extent*.5
		var profile:=PackedVector2Array([
			Vector2(-h.x+cut,-h.y), Vector2(h.x-cut,-h.y), Vector2(h.x,-h.y+cut),
			Vector2(h.x,h.y-cut),Vector2(h.x-cut,h.y),Vector2(-h.x+cut,h.y),
			Vector2(-h.x,h.y-cut),Vector2(-h.x,-h.y+cut)])
		var surface:=SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in profile.size():
			var a:=profile[i]
			var b:=profile[(i+1)%profile.size()]
			var v:=Vector3(a.x,a.y,h.z)
			var w:=Vector3(b.x,b.y,h.z)
			var p:=Vector3(a.x,a.y,-h.z)
			var q:=Vector3(b.x,b.y,-h.z)
			for pos:Vector3 in [Vector3(0.,0.,h.z),w,v,Vector3(0.,0.,-h.z),p,q,v,w,p,w,q,p]:
				surface.set_uv(Vector2(pos.x/extent.x+.5,pos.y/extent.y+.5))
				surface.add_vertex(pos)
		surface.generate_normals()
		mesh=surface.commit()
		bevel_cache[key]=mesh
	var node:=MeshInstance3D.new()
	node.mesh=mesh
	node.material_override=material
	node.position=at
	parent.add_child(node)
	return node

func wafer(parent:Node3D,at:Vector3,radius:float,depth:float,material:Material) -> MeshInstance3D:
	var node:=MeshInstance3D.new()
	var mesh:=CylinderMesh.new()
	mesh.radial_segments=48
	mesh.rings=1
	mesh.top_radius=radius
	mesh.bottom_radius=radius
	mesh.height=depth
	node.mesh=mesh
	node.material_override=material
	node.position=at
	node.rotation.x=PI*.5
	parent.add_child(node)
	return node

func lamp(at:Vector3,tint:Color,energy:float,radius:float) -> void:
	var l:=OmniLight3D.new()
	l.position=at
	l.light_color=tint
	l.omni_range=radius
	l.omni_attenuation=.69
	l.light_energy=energy
	hall.add_child(l)

func wall_sign(value:String,at:Vector3,size_px:=148,scale_px:=.0032) -> void:
	var n:=Label3D.new()
	n.text=value
	n.font_size=size_px
	n.pixel_size=scale_px
	n.modulate=Color("#e2e1c9")
	n.outline_size=0
	n.no_depth_test=false
	n.shaded=false
	n.position=at
	hall.add_child(n)

func build_hall() -> void:
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("#213035")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("#afc7ca")
	env.ambient_light_energy=.38
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure=1.11
	env.fog_enabled=true
	env.fog_light_color=Color("#596968")
	env.fog_density=.006
	env.ssao_enabled=true
	env.ssao_radius=.9
	env.ssao_intensity=.78
	eye.environment=env
	var concrete:=paint(Color("#a4a49a"),.92,0.,HALL_TEX,2.)
	var dark:=paint(Color("#333c3d"),.75,.16,HALL_TEX,3.)
	var steel:=paint(Color("#596669"),.37,.48)
	concrete.normal_enabled=true
	concrete.normal_texture=CONCRETE_NORMAL
	concrete.normal_scale=.60
	var folded:=paint(Color("#343d43"),.78,.28,HALL_TEX,2.)
	var glass:=paint(Color("#697c7f"),.26,.31)
	var frost:=lit(Color("#a3bdc0"),.19)
	var walkway:=paint(Color("#575754"),.92,0.,FLOOR_TEX,3.4)
	var trim:=paint(Color("#bd9057"),.70,.09)
	walkway.normal_enabled=true
	walkway.normal_texture=CONCRETE_NORMAL
	walkway.normal_scale=.43
	var rubber:=paint(Color("#303739"),.96)
	var joint:=paint(Color("#30392f"),.89)
	var lamp_housing:=paint(Color("#555e64"),.55,.35)
	var dull_light:=lit(Color("#e0ecd7"),.56)
	var indicator:=lit(Color("#91eabd"),.70)
	box(hall,Vector3(0.,-.19,0.),Vector3(16.,.38,22.),walkway)
	box(hall,Vector3(0.,4.65,0.),Vector3(16.,.30,22.),dark)
	box(hall,Vector3(0.,2.23,-10.2),Vector3(16.,4.45,.35),concrete)
	box(hall,Vector3(0.,2.23,10.2),Vector3(16.,4.45,.35),concrete)
	for side in [-1.,1.]:
		box(hall,Vector3(side*7.93,2.23,0.),Vector3(.24,4.45,20.4),concrete)
		box(hall,Vector3(side*7.77,.57,0.),Vector3(.14,1.12,20.4),dark)
		box(hall,Vector3(side*7.66,1.11,0.),Vector3(.17,.055,20.4),trim)
		box(hall,Vector3(side*5.98,.011,.0),Vector3(.06,.010,17.5),trim)
		for z in [-8.4,-4.2,0.,4.2,8.4]:
			chamfered(hall,Vector3(side*7.53,2.14,z),Vector3(.48,4.32,.37),.042,steel)
			box(hall,Vector3(side*7.42,2.83,z),Vector3(.12,1.55,.135),folded)
			box(hall,Vector3(side*7.11,.49,z-.002),Vector3(.205,.70,.25),folded)
			box(hall,Vector3(side*7.20,.49,z),Vector3(.39,.98,.67),dark)
			box(hall,Vector3(side*7.27,1.21,z),Vector3(.11,.13,.20),indicator)
		for z in [-7.6,-2.55,2.5,7.6]:
			box(hall,Vector3(side*7.72,3.30,z),Vector3(.10,1.24,2.92),dark)
			box(hall,Vector3(side*7.64,3.30,z),Vector3(.075,.91,2.50),glass)
			box(hall,Vector3(side*7.625,3.42,z),Vector3(.075,.66,2.45),frost)
			box(hall,Vector3(side*7.56,2.82,z),Vector3(.21,.06,2.66),steel)
			box(hall,Vector3(side*7.59,3.18,z),Vector3(.09,.047,2.50),steel)
			for rib in [-.87,0.,.87]:
				box(hall,Vector3(side*7.58,3.30,z+rib),Vector3(.10,.92,.055),steel)
			lamp(Vector3(side*6.65,3.25,z),Color("#abc8da"),.83,6.0)
	for z in [-8.4,-4.2,0.,4.2,8.4]:
		box(hall,Vector3(0.,4.27,z),Vector3(15.6,.36,.39),steel)
		chamfered(hall,Vector3(0.,4.08,z+.2),Vector3(3.30,.15,.26),.040,lamp_housing)
		box(hall,Vector3(0.,3.992,z+.2),Vector3(3.12,.029,.10),dull_light)
		for x in [-3.15,3.15]:
			box(hall,Vector3(x,4.35,z+.21),Vector3(.075,.094,3.9),folded)
			box(hall,Vector3(x*.97,4.354,z+.21),Vector3(.024,.075,3.88),trim)
		lamp(Vector3(0.,3.89,z+.19),Color("#ffdfb9"),.97,6.3)
	for x in [-5.1,-3.4,-1.7,0.,1.7,3.4,5.1]:
		box(hall,Vector3(x,.013,4.3),Vector3(.055,.012,10.9),steel)
	for x in [-5.92,-4.89,4.89,5.92]:
		box(hall,Vector3(x,.014,.42),Vector3(.52,.012,.08),trim)
	for x in range(-7,8):
		var mark:=box(hall,Vector3(float(x),.004,-2.8),Vector3(.010,.005,13.8),joint)
		mark.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for z in [-8.,-4.,0.,4.,8.]:
		box(hall,Vector3(0.,.005,z),Vector3(15.48,.004,.014),joint)
	for x in [-5.8,-4.34,4.34,5.8]:
		chamfered(hall,Vector3(x,1.35,-9.93),Vector3(1.35,2.60,.14),.055,folded)
		for j in 7:
			box(hall,Vector3(x,.38+float(j)*.213,-9.853),Vector3(1.15,.073,.033),rubber)
	chamfered(hall,Vector3(0.,2.75,-9.98),Vector3(7.4,1.26,.16),.093,dark)
	box(hall,Vector3(0.,3.31,-9.88),Vector3(6.68,.018,.022),trim)
	wall_sign("极 光  ／  A U R O R A",Vector3(0.,2.94,-9.89),144,.004)
	wall_sign("光学装置校准间     •     06",Vector3(0.,2.47,-9.89),124,.00265)
	# Flush industrial panels, purely LED optics mounted to steel carriers.
	add_panel(Vector3(-4.7,1.58,-6.8),0,steel)
	add_panel(Vector3(-2.47,2.25,-8.),1,steel)
	add_panel(Vector3(0.,1.38,-8.6),2,steel)
	add_panel(Vector3(2.80,2.15,-8.0),3,steel)
	add_panel(Vector3(4.92,1.46,-6.9),4,steel)
	add_panel(Vector3(-4.65,2.51,-3.1),5,steel)
	add_panel(Vector3(3.83,2.55,-3.7),6,steel)

func add_panel(at:Vector3,index:int,steel:Material) -> void:
	var rack:=box(hall,Vector3(at.x,at.y*.5-.14,at.z-.12),Vector3(.105,at.y-.25,.12),steel)
	rack.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	box(hall,Vector3(at.x,.105,at.z-.12),Vector3(.64,.18,.51),steel)
	var body:=StaticBody3D.new()
	body.position=at
	body.set_meta("calibration_panel",index)
	hall.add_child(body)
	var disc:=CollisionShape3D.new()
	var shape:=CylinderShape3D.new()
	shape.radius=.335
	shape.height=.12
	disc.shape=shape
	disc.rotation.x=PI*.5
	body.add_child(disc)
	var cyan:=lit(Color("#70d5b9"),.62)
	var amber:=lit(Color("#efb365"),1.18)
	var idle:=paint(Color("#253638"),.88,.22)
	wafer(body,Vector3.ZERO,.38,.094,steel)
	var ring:=wafer(body,Vector3(0.,0.,.055),.335,.024,cyan)
	wafer(body,Vector3(0.,0.,.072),.238,.016,idle)
	wafer(body,Vector3(0.,0.,.084),.065,.016,cyan)
	readouts.append({"node":body,"base":at,"ring":ring,"ready":cyan,"scored":amber,"dim":idle,"until":0.})

func build_instrument() -> void:
	instrument=Node3D.new()
	eye.add_child(instrument)
	var fibre:=paint(Color("#49565a"),.48,.24)
	var enamel:=paint(Color("#a2b8ae"),.42,.19)
	var strap:=paint(Color("#30434a"),.81)
	core=lit(Color("#aaf5dd"),.78)
	pulse_material=lit(Color("#aaeff7"),2.5)
	var backplate:=chamfered(instrument,Vector3(0.,-.005,-.006),Vector3(.179,.116,.253),.031,fibre)
	backplate.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chamfered(instrument,Vector3(0.,.033,-.084),Vector3(.208,.047,.265),.017,enamel)
	box(instrument,Vector3(0.,-.042,-.042),Vector3(.148,.047,.169),strap)
	chamfered(instrument,Vector3(0.,.032,.096),Vector3(.186,.093,.073),.023,enamel)
	box(instrument,Vector3(0.,.041,.137),Vector3(.144,.053,.006),strap)
	for j in 5:
		box(instrument,Vector3(.023*(float(j)-2.),.043,.143),Vector3(.018,.017,.005),core)
	for j in 5:
		for side in [-1.,1.]:
			box(instrument,Vector3(side*.068,.057,-.098+float(j)*.016),Vector3(.031,.005,.007),fibre)
	var lens:=wafer(instrument,Vector3(0.,.021,-.235),.070,.054,enamel)
	lens.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wafer(instrument,Vector3(0.,.021,-.268),.052,.016,core)
	for side in [-1.,1.]:
		box(instrument,Vector3(side*.113,.018,-.088),Vector3(.016,.040,.197),strap)
		box(instrument,Vector3(side*.097,.066,-.034),Vector3(.018,.017,.152),core)

func wave(thump:float,chime:float,duration:float,amount:float) -> AudioStreamWAV:
	var stream:=AudioStreamWAV.new()
	stream.format=AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate=22050
	var bytes:=PackedByteArray()
	var samples:=ceili(duration*stream.mix_rate)
	bytes.resize(samples*2)
	for i in samples:
		var t:=float(i)/stream.mix_rate
		var decay:=exp(-t*(17.+6.*amount))*smoothstep(0.,.006,t)
		var low:=sin(TAU*(thump*t+32.*t*t))
		var high:=sin(TAU*(chime*t-43.*t*t))
		var value:float=(low*.63+high*.27+sin(TAU*chime*1.51*t)*.10)*decay*amount
		bytes.encode_s16(i*2,roundi(value*28600.))
	stream.data=bytes
	return stream

func refill() -> void:
	if charge>=CAPACITY or wait_refill>0.:return
	wait_refill=.92
	impact_sound.stream=reset_bank
	impact_sound.play()

func fire() -> void:
	if cooldown>0. or wait_refill>0.:return
	if charge<=0:
		refill()
		return
	charge-=1
	attempts+=1
	cooldown=.19
	flash=1.
	kick_velocity+=2.42
	sound.stream=pulse_bank
	sound.pitch_scale=.96+.025*float(attempts%5)
	sound.play()
	var origin:=eye.global_position
	var direction:=-eye.global_basis.z
	var query:=PhysicsRayQueryParameters3D.create(origin,origin+direction*31.)
	var hit:=portal.world_3d.direct_space_state.intersect_ray(query)
	var end:=origin+direction*22.
	if not hit.is_empty():end=hit.position
	var panel:Variant=hit.get("collider",null)
	if is_instance_valid(panel) and panel.has_meta("calibration_panel"):
		var entry:Dictionary=readouts[int(panel.get_meta("calibration_panel"))]
		if entry.until<=0.:
			hits+=1
			chain+=1
			score+=100+15*mini(chain-1,10)
			entry.until=1.5 if series>=2 else 1.08
			entry.ring.material_override=entry.scored
			entry.node.rotation.x=-.21
			hit_flash=.14
			impact_sound.stream=contact_bank
			impact_sound.pitch_scale=1.+float(chain%5)*.07
			impact_sound.play()
			pulse_line(end,true)
			return
	chain=0
	pulse_line(end,false)

func pulse_line(end:Vector3,scored:bool) -> void:
	var birth:=instrument.to_global(Vector3(0.,.019,-.294))
	var ray:=box(hall,(birth+end)*.5,Vector3(.011,.011,birth.distance_to(end)),pulse_material)
	if birth.distance_squared_to(end)>.001:ray.look_at(end)
	ray.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var nodes:Array[Node3D]=[ray]
	if scored:
		var m:=SphereMesh.new()
		m.radius=.078
		m.height=.156
		var glow:=MeshInstance3D.new()
		glow.mesh=m
		glow.material_override=pulse_material
		glow.position=end+Vector3.BACK*.035
		hall.add_child(glow)
		nodes.append(glow)
	transient.append({"nodes":nodes,"time":.045 if not scored else .093})

func update_eye() -> void:
	eye.position=player
	eye.rotation=Vector3(pitch+view_kick,yaw,0.)
	instrument.position=Vector3(.272+gaze_sway.x,-.234-gaze_sway.y-absf(view_kick)*.18,-.55+view_kick*.64+wait_refill*.05)
	instrument.rotation=Vector3(-view_kick*1.85-wait_refill*.16,gaze_sway.x,-gaze_sway.x*.48)

func _physics_process(dt:float) -> void:
	if not active:return
	var step:=minf(dt,.05)
	if not ended:
		elapsed+=step
		remaining=maxf(0.,remaining-step)
		series=1+mini(2,int(elapsed/15.))
		var walk:=Vector2(
			float(pressed.get(KEY_D,false))-float(pressed.get(KEY_A,false)),
			float(pressed.get(KEY_S,false))-float(pressed.get(KEY_W,false))
		).limit_length(1.)
		walker=walker.lerp(walk,1.-exp(-step*15.))
		var motion:=Vector3(walker.x,0.,walker.y).rotated(Vector3.UP,yaw)
		player+=motion*(step*3.35)
		player.x=clampf(player.x,-6.4,6.4)
		player.z=clampf(player.z,3.4,9.62)
		if remaining<=0.:
			ended=true
			best=maxi(best,score)
	var last_refill:=wait_refill
	wait_refill=maxf(0.,wait_refill-step)
	if last_refill>0. and wait_refill==0.:charge=CAPACITY
	cooldown=maxf(0.,cooldown-step)
	flash=maxf(0.,flash-step*13.)
	hit_flash=maxf(0.,hit_flash-step)
	gaze_sway=gaze_sway.lerp(Vector2.ZERO,1.-exp(-step*12.))
	kick_velocity+=(-273.*view_kick-25.*kick_velocity)*step
	view_kick+=kick_velocity*step
	kick_peak=maxf(kick_peak,absf(view_kick))
	core.emission_energy_multiplier=.65+flash*3.25
	update_eye()
	if pulse_now and not ended:fire()
	pulse_now=false
	for i in readouts.size():
		var entry:=readouts[i]
		if entry.until>0.:
			entry.until=maxf(0.,entry.until-step)
			entry.node.rotation.x=lerpf(entry.node.rotation.x,0.,1.-exp(-step*10.))
			if entry.until==0.:entry.ring.material_override=entry.ready
		var sweep:=float(series-1)*(.32 if i>=5 else .19)
		entry.node.position.x=entry.base.x+sin(elapsed*(1.37+i*.16)+i*.77)*sweep
	for i in range(transient.size()-1,-1,-1):
		var entry:=transient[i]
		entry.time-=step
		if entry.time<=0.:
			for node in entry.nodes:node.queue_free()
			transient.remove_at(i)
	overlay.queue_redraw()
