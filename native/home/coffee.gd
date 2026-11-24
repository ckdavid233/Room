extends Node
## Temperature, bloom time and poured volume determine the tasting note.
const DOCK:=Vector3(5.25,.942,-5.215)
const POUR:=Vector3(4.975,1.242,-5.18)
var home
var d:Dictionary
var kettle:Node3D
var steam:MeshInstance3D
var pouring:=false
var pose:=0.
var trickle:=AudioStreamPlayer3D.new()
var simmer:=AudioStreamPlayer3D.new()
var previous_pose:=-1.
func setup(h,model:Node3D) -> void:
	home=h;kettle=model;d=home.d.coffee
	d.merge({"temp":21.,"heat":false,"stage":"idle","ml":0.,"bloom":0.,"max_bloom":0.,"first_temp":0.,"cups":0,"note":""},false)
	d.temp=clampf(float(d.temp),19.,98.)
	d.ml=clampf(float(d.ml),0.,190.)
	if not d.stage in ["idle","filter","wet","cup"]:d.stage="idle"
	home.loop_at(trickle,"faucet",Vector3(4.81,1.21,-5.18),-27.)
	home.loop_at(simmer,"simmer",DOCK,-30.)
	steam=home.room.tea.steam(.175,.245)
	steam.reparent(home)
	home.hit(DOCK+Vector3(0,.178,0),Vector3(.328,.347,.27),"kettle")
	home.hit(Vector3(4.81,1.081,-5.18),Vector3(.214,.332,.213),"filter")
	update_mesh()
func guide(key:String) -> String:
	if key=="kettle":
		return "E   "+("提早断电" if d.heat else "接通壶座")+"    壶温 %d°C"%roundi(d.temp)
	match d.stage:
		"idle":return "E   铺滤纸，加入咖啡粉"
		"filter":return "按住左键注水，松开闷蒸    /    壶温 %d°C"%roundi(d.temp)
		"wet":return "按住左键续水    /    %.0f mL    /    闷蒸 %.0f 秒    /    E 收杯"%[d.ml,maxf(d.bloom,d.max_bloom)]
		"cup":return "E   品尝手冲咖啡    /    "+str(d.note)
	return ""
func use(key:String) -> void:
	if key=="kettle":
		d.heat=not d.heat
		if d.heat and d.temp>=97.:d.heat=false;home.room.hud.tell("水已经烧开，可以向滤杯注水。")
		home.room.sfx("switch",DOCK,-15)
	else:
		match d.stage:
			"idle":
				d.stage="filter";d.ml=0.;d.bloom=0.;d.max_bloom=0.;d.first_temp=0.
				home.room.sfx("paper",Vector3(4.81,1.15,-5.18),-16)
				home.room.hud.tell("建议用热水先润湿粉床，停几秒，再分段续水。")
			"filter":home.room.hud.tell("先把旁边的水壶烧热。对着滤杯按住左键注水。")
			"wet":
				if d.ml>=85.:finish()
				else:home.room.hud.tell("杯里的咖啡还太少，继续注水。")
			"cup":
				d.stage="idle";d.cups=int(d.cups)+1
				home.household.ledger.add(str(d.note))
				home.room.sfx("tea_sip",Vector3(4.81,1.04,-5.18),-11)
				home.room.hud.tell("第 %d 杯 · %s"%[d.cups,d.note])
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
func release() -> void:
	if not pouring:return
	pouring=false
	home.play_loop(trickle,false)
	home.room.save_game()
func finish() -> void:
	release()
	d.stage="cup"
	if d.first_temp<80.:d.note="温萃 · 轻酸"
	elif maxf(d.max_bloom,d.bloom)<2.5:d.note="快萃 · 明亮果酸"
	elif d.ml>169.:d.note="长萃 · 深烘可可"
	else:d.note="分段萃取 · 坚果回甘"
	home.room.hud.tell("滤杯滴尽，"+str(d.note)+"。")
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
	if not is_equal_approx(previous_pose,t):
		kettle.position=DOCK.lerp(POUR,t)+Vector3.UP*.075*sin(PI*t)
		kettle.rotation.z=t*.48
		previous_pose=t
	home.item("CoffeePour").visible=pouring and pose>.93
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
