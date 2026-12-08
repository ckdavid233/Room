extends Node
## Temperature, bloom time and poured volume determine the tasting note.
const DOCK:=Vector3(5.25,.942,-5.215)
const POUR:=Vector3(5.037,1.242,-5.18)
const SPOUT:=Vector3(-.153,.185,0.)
const FILTER_CENTER:=Vector3(4.81,1.111,-5.18)
var home
var d:Dictionary
var kettle:Node3D
var steam:MeshInstance3D
var pouring:=false
var pose:=0.
var trickle:=AudioStreamPlayer3D.new()
var simmer:=AudioStreamPlayer3D.new()
var previous_pose:=-1.
var stream:MeshInstance3D
var stream_shape:=ImmediateMesh.new()
var stream_visible:=false
func setup(h,model:Node3D) -> void:
	home=h;kettle=model;d=home.d.coffee
	d.merge({"temp":21.,"heat":false,"stage":"idle","ml":0.,"bloom":0.,"max_bloom":0.,"first_temp":0.,"cups":0,"note":"","dose":""},false)
	d.temp=clampf(float(d.temp),19.,98.)
	d.ml=clampf(float(d.ml),0.,190.)
	if not d.stage in ["idle","filter","wet","cup"]:d.stage="idle"
	if d.stage=="idle" or not str(d.dose) in ["fresh","pantry"]:d.dose=""
	home.loop_at(trickle,"faucet",Vector3(4.81,1.21,-5.18),-27.)
	home.loop_at(simmer,"simmer",DOCK,-30.)
	steam=home.room.tea.steam(.175,.245)
	steam.reparent(home)
	var original:=home.item("CoffeePour") as MeshInstance3D
	original.hide()
	stream=home.room.props.visual(home,stream_shape,original.get_active_material(0),Vector3.ZERO)
	stream.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stream.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	stream.hide()
	home.hit(DOCK+Vector3(0,.178,0),Vector3(.328,.347,.27),"kettle")
	home.hit(Vector3(4.81,1.081,-5.18),Vector3(.214,.332,.213),"filter")
	update_mesh()
func guide(key:String) -> String:
	if key=="kettle":
		return "E   "+("提早断电" if d.heat else "接通壶座")+"    壶温 %d°C"%roundi(d.temp)
	match d.stage:
		"idle":
			var count:=int(grounds_stock().get("servings",0))
			if count>0:return "E  用现磨粉（%d 份）    /    R  改用预磨粉"%count
			return "E  用预磨粉    /    旁边可磨豆"
		"filter":return dose_prefix()+"按住左键注水，松开闷蒸    /    壶温 %d°C"%roundi(d.temp)
		"wet":return dose_prefix()+"按住左键续水    /    %.0f mL    /    闷蒸 %.0f 秒%s"%[d.ml,maxf(d.bloom,d.max_bloom),"    /    E 收杯" if d.ml>=85. else ""]
		"cup":return "E  喝杯咖啡    /    "+cup_description()
	return ""

func grounds_stock() -> Dictionary:
	return home.d.get("hand_grinder",{})

func dose_prefix() -> String:
	match str(d.dose):
		"fresh":return "现磨 · "
		"pantry":return "预磨 · "
	return ""

func cup_description() -> String:
	return dose_prefix()+str(d.note)

func grip_world() -> Vector3:
	return kettle.to_global(Vector3(.034,.292,0.))

func shape_stream() -> void:
	var start:=kettle.to_global(SPOUT)
	stream_shape.clear_surfaces()
	stream_shape.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments:=12
	var sides:=7
	for row in segments:
		for sector in sides:
			for k in [Vector2i(0,0),Vector2i(1,1),Vector2i(0,1),Vector2i(0,0),Vector2i(1,0),Vector2i(1,1)]:
				var t:=float(row+k.x)/float(segments)
				var theta:=float(sector+k.y)*TAU/float(sides)
				var normal_:=Vector3(cos(theta),0.,sin(theta))
				var center:=start.lerp(FILTER_CENTER,t)
				center.y+=.082*t*(1.-t)
				var radius:=lerpf(.0054,.0026,t)
				stream_shape.surface_set_normal(normal_)
				stream_shape.surface_set_uv(Vector2(theta/TAU,t))
				stream_shape.surface_add_vertex(center+normal_*radius)
	stream_shape.surface_end()
func use(key:String,prefer_pantry:=false) -> void:
	if prefer_pantry and (key!="filter" or d.stage!="idle"):return
	if key=="kettle":
		d.heat=not d.heat
		if d.heat and d.temp>=97.:d.heat=false;home.room.hud.tell("水已经烧开，可以向滤杯注水。")
		home.room.sfx("switch",DOCK,-15)
	else:
		match d.stage:
			"idle":
				d.stage="filter";d.ml=0.;d.bloom=0.;d.max_bloom=0.;d.first_temp=0.
				var stock:=grounds_stock()
				var fresh:=not prefer_pantry and int(stock.get("servings",0))>0
				d.dose="fresh" if fresh else "pantry"
				if fresh:stock.servings=int(stock.servings)-1
				home.room.sfx("paper",Vector3(4.81,1.15,-5.18),-16)
				home.room.hud.tell(dose_prefix()+"先润湿粉床，再分段续水。")
			"filter":home.room.hud.tell("先把旁边的水壶烧热。对着滤杯按住左键注水。")
			"wet":
				if d.ml>=85.:finish()
				else:home.room.hud.tell("杯里的咖啡还太少，继续注水。")
			"cup":
				var taste:=cup_description()
				d.stage="idle";d.cups=int(d.cups)+1;d.dose=""
				home.household.ledger.add(taste)
				home.room.sfx("tea_sip",Vector3(4.81,1.04,-5.18),-11)
				home.room.hud.tell("第 %d 杯 · %s"%[d.cups,taste])
	update_mesh()
	home.room.save_game()
func start_pour() -> bool:
	if not d.stage in ["filter","wet"]:return false
	if d.temp<58.:home.room.hud.tell("水还凉。先接通壶座，等热气从壶嘴冒起。");return true
	if d.ml>=189.:return true
	pouring=true
	d.heat=false
	d.max_bloom=maxf(float(d.max_bloom),float(d.bloom))
	d.bloom=0.
	if d.stage=="filter":d.stage="wet";d.first_temp=d.temp
	return true
func release(checkpoint:=true) -> void:
	if not pouring:return
	pouring=false
	home.play_loop(trickle,false)
	if checkpoint:home.room.save_game()
func finish() -> void:
	if d.stage!="wet":return
	release(false)
	d.stage="cup"
	if d.first_temp<80.:d.note="温萃 · 轻酸"
	elif maxf(d.max_bloom,d.bloom)<2.5:d.note="快萃 · 明亮果酸"
	elif d.ml>169.:d.note="长萃 · 深烘可可"
	else:d.note="分段萃取 · 坚果回甘"
	home.room.hud.tell("滤杯滴尽，"+cup_description()+"。")
	# A full pour can finish automatically during tick(), without a key event.
	home.room.save_game()
func tick(dt:float) -> void:
	if not d.heat and not pouring and pose==0. and d.temp<=21. and (d.stage!="wet" or d.bloom>=90. or d.ml>=85.):return
	if d.heat:
		d.temp=minf(98.,float(d.temp)+dt*4.5)
		if d.temp>=98.:
			d.heat=false
			home.room.sfx("switch",DOCK,-12)
	else:d.temp=move_toward(float(d.temp),21.,dt*(.42 if pouring else .052))
	if pouring:
		if home.room.mode!="play" or home.room.camera.position.distance_to(Vector3(4.81,1.18,-5.18))>2.65:release()
		else:
			d.ml=minf(190.,float(d.ml)+17.*dt*pose)
			if d.ml>=190.:finish()
	elif d.stage=="wet" and d.ml>2. and d.ml<85.:d.bloom=minf(90.,float(d.bloom)+dt)
	pose=move_toward(pose,1. if pouring else 0.,dt*2.1)
	update_mesh()
func update_mesh() -> void:
	var t:=smoothstep(0.,1.,pose)
	var moved:=not is_equal_approx(previous_pose,t)
	if moved:
		kettle.position=DOCK.lerp(POUR,t)+Vector3.UP*.075*sin(PI*t)
		kettle.rotation.z=t*.48
		previous_pose=t
	var flowing:=pouring and pose>.89
	if flowing and (moved or not stream_visible):shape_stream()
	if flowing!=stream_visible:
		stream_visible=flowing
		stream.visible=flowing
	home.item("CoffeeGrounds").visible=d.stage in ["filter","wet","cup"]
	var liquid:=home.item("CoffeeSurface") as Node3D
	liquid.visible=d.ml>1. and d.stage in ["wet","cup"]
	liquid.position.y=.94+.070*clampf(float(d.ml)/190.,0.,1.)
	steam.visible=d.temp>67.
	if steam.visible:
		steam.position=kettle.position+Vector3(-.122,.28,0)
		steam.material_override.set_shader_parameter("intensity",clampf((float(d.temp)-60.)/48.,.1,.80))
	home.play_loop(trickle,pouring and pose>.89)
	home.play_loop(simmer,d.heat and d.temp>55.)
