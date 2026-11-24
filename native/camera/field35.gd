extends RefCounted
## The physical camera controls real film-gate projection, the defocus model,
## camera exposure and a three-dimensional colour transform shared by the proof.
const STOCK:=["自然彩色","暖调负片","钨丝蓝调","全色黑白"]
const STOCK_EN:=["Natural colour","Warm negative","Tungsten blue","Panchromatic"]
const FSTOPS:=[2.0,2.8,4.0,5.6,8.0,11.0,16.0,22.0]
var room
var physical:=CameraAttributesPhysical.new()
var half_sensor:=12.
var profile:Dictionary
var locked:=false
var guide:=false
var quiet:=false
var digital_raw:=false
var distance:=2.
var luts:Dictionary={}

func setup(game) -> void:
	room=game
	profile={"mm":25.,"aperture":7,"ev_thirds":0,"stock":0}
	var old:Dictionary=room.s.camera_profile
	profile.mm=clampf(float(old.get("mm",25.)),16.,95.)
	profile.aperture=clampi(int(old.get("aperture",7)),0,FSTOPS.size()-1)
	profile.ev_thirds=clampi(int(old.get("ev_thirds",0)),-6,6)
	profile.stock=clampi(int(old.get("stock",0)),0,3)
	digital_raw=bool(old.get("digital_raw",false))
	profile.digital_raw=digital_raw
	room.s.camera_profile=profile
	half_sensor=physical.frustum_focal_length*tan(deg_to_rad(physical.get_fov())*.5)
	physical.frustum_near=.032
	physical.frustum_far=80.
	physical.frustum_focus_distance=distance

func enter() -> void:
	locked=false
	quiet=false
	room.camera.attributes=physical
	sync()
	autofocus(1.)

func leave() -> void:
	guide=false
	quiet=false
	room.camera.attributes=room.lens
	room.env.adjustment_enabled=false
	room.env.adjustment_color_correction=null

func lut(index:int) -> Texture3D:
	if index==0:return null
	if luts.has(index):return luts[index]
	const DIM:=24
	var slices:Array[Image]=[]
	for z in DIM:
		var slice:=Image.create(DIM,DIM,false,Image.FORMAT_RGB8)
		for y in DIM:
			for x in DIM:
				var c:=Vector3(x,y,z)/(DIM-1.)
				var l:=clampf(c.dot(Vector3(.232,.642,.126)),0,1)
				var v:Vector3
				match index:
					1:
						var warm:=Vector3(c.x*1.036+.018,c.y*.994+.012,c.z*.935+.019)
						v=Vector3.ONE*l*.09+warm*.91
						v=v*Vector3(.95,.97,.98)+Vector3(.023,.015,.011)*(1.-l)
					2:
						v=c*Vector3(.914,.988,1.066)+Vector3(.009,.016,.027)*(1.-l)
						v=v.lerp(Vector3.ONE*l,.072)
					_:
						# Panchromatic stock has its own spectral response to the three primaries.
						var grey:=Vector3(.285,.576,.139).dot(c)
						grey=clampf((grey-.47)*1.13+.47,.019,.985)
						v=Vector3.ONE*grey
				slice.set_pixel(x,y,Color(clampf(v.x,0,1),clampf(v.y,0,1),clampf(v.z,0,1)))
		slices.append(slice)
	var texture:=ImageTexture3D.new()
	if texture.create(Image.FORMAT_RGB8,DIM,DIM,DIM,false,slices)!=OK:return null
	luts[index]=texture
	return texture

func sync() -> void:
	physical.frustum_focal_length=profile.mm
	physical.exposure_aperture=FSTOPS[profile.aperture]
	physical.exposure_multiplier=pow(2.,float(profile.ev_thirds)/3.)
	physical.frustum_focus_distance=distance
	room.camera_zoom=physical.get_fov()
	room.shallow_focus=profile.aperture<5
	room.env.adjustment_color_correction=lut(profile.stock)
	room.env.adjustment_enabled=profile.stock!=0
	room.hud.queue_redraw()

func autofocus(dt:float) -> void:
	if locked:return
	var eye:Vector3=room.camera.global_position
	var hit:Dictionary=room.ray(eye,eye-room.camera.global_basis.z*20.,true)
	var goal:=eye.distance_to(hit.position) if hit.has("position") else 18.
	if hit.has("collider") and hit.collider.get_meta("action","") in ["blinds","transom","bird_feeder"] and room.visitor.model:
		var subject:Vector3=room.visitor.model.global_position+Vector3.UP*.054
		var centre:Vector2=room.camera.get_viewport().get_visible_rect().size
		if not room.camera.is_position_behind(subject) and (room.camera.unproject_position(subject)/centre-Vector2(.5,.5)).length()<.075:
			var sight:Dictionary=room.visitor.field(room.camera)
			if not sight.is_empty():goal=eye.distance_to(subject)
	distance=lerpf(distance,clampf(goal,.15,20.),1.-exp(-dt*13.))
	if absf(physical.frustum_focus_distance-distance)>.002:physical.frustum_focus_distance=distance

func focus_lock() -> void:
	locked=not locked
	room.hud.tell("焦点锁定   %.2f m"%distance if locked else "中央自动对焦")

func zoom(step:int,focus:bool) -> void:
	if focus:
		locked=true
		distance=clampf(distance*pow(1.09,step),.15,20.)
		physical.frustum_focus_distance=distance
	else:profile.mm=clampf(profile.mm*pow(1.105,step),16,95)
	sync()

func action(key:int) -> bool:
	match key:
		KEY_TAB:profile.aperture=posmod(profile.aperture+1,FSTOPS.size())
		KEY_BRACKETLEFT,KEY_MINUS:profile.ev_thirds=maxi(-6,profile.ev_thirds-1)
		KEY_BRACKETRIGHT,KEY_EQUAL:profile.ev_thirds=mini(6,profile.ev_thirds+1)
		KEY_B:profile.stock=posmod(profile.stock+1,STOCK.size())
		KEY_M:focus_lock()
		KEY_H:quiet=not quiet
		KEY_K:guide=not guide
		KEY_T:
			if room.rolls.armed():
				room.hud.tell("L 切回即时照片，再接上数字后背。")
				return true
			digital_raw=not digital_raw
			profile.digital_raw=digital_raw
			room.hud.tell("已接数字后背。快门同时写入原始光照 EXR。" if digital_raw else "已取下数字后背。")
			room.save_game()
		_:return false
	sync()
	return true

func metrics(cam:Camera3D,image:Image) -> Dictionary:
	var actual:bool=cam.attributes==physical
	var mm:float=profile.mm if actual else half_sensor/tan(deg_to_rad(cam.fov)*.5)
	var stock:int=profile.stock if actual else 0
	var ev:float=float(profile.ev_thirds)/3. if actual else 0.
	var result:={"mm":mm,"aperture":float(FSTOPS[profile.aperture]) if actual else 0.,
		"ev":ev,"distance":distance if actual else 0.,"stock":stock,"day":room.s.day,"hour":room.s.hour,
		"weather":room.s.weather,"width":image.get_width(),"height":image.get_height(),"samples":1}
	result.captured=Time.get_datetime_string_from_system()
	result.description="Day %02d | %s | %s | %s"%[room.s.day,room.clockwork.stamp,"Rain" if room.s.weather==1 else "Clear",STOCK_EN[stock]]
	return result

func readout() -> String:
	return "%02d mm    f/%s    %+.1f EV    %s %.2f m"%[roundi(profile.mm),str(FSTOPS[profile.aperture]).trim_suffix(".0"),float(profile.ev_thirds)/3.,"MF" if locked else "AF",distance]
