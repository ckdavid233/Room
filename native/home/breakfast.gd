extends Node
## Ingredients, heat and service live in the same save as the refrigerator.
const NAMES:=["关火","小火","中火","大火"]
var home
var steam:MeshInstance3D
var frying:=AudioStreamPlayer3D.new()
var sink:=AudioStreamPlayer3D.new()
var shell_player:=AudioStreamPlayer3D.new()
var heat_acc:=0.
var water_fx:=preload("res://home/faucet_water.gd").new()
func setup(h) -> void:
	home=h
	water_fx.hide()
	home.add_child(water_fx)
	steam=home.room.tea.steam(.22,.32)
	steam.reparent(home)
	steam.position=Vector3(7.425,1.129,-5.08)
	home.loop_at(frying,"simmer",Vector3(7.42,1.0,-5.08),-20.)
	home.loop_at(sink,"faucet",Vector3(6.05,.93,-5.238),-17.)
	home.loop_at(shell_player,"egg-crack",Vector3(5.23,.97,-3.23),-11.,false)
	refresh()
func heat_name() -> String:return NAMES[int(home.d.heat)]
func doneness() -> String:
	var d:Dictionary=home.d
	if d.cook>40.:return "焦脆"
	if d.cook>24.:return "全熟"
	if d.cook>13.:return "溏心"
	return "半透明"
func prompt(key:String) -> String:
	var d:Dictionary=home.d
	match key:
		"eggs":return "E   从冷藏架取鸡蛋" if d.stage=="empty" else "已有一份早餐正在准备"
		"board":
			if d.stage=="raw":return "E   在砧板边磕蛋，备好食材"
			if d.stage=="prepped":return "已备好蛋液，走到灶前下锅"
			return "早餐砧板    /    先从冰箱取两个鸡蛋"
		"hob":
			if d.stage=="prepped":return "E   下锅煎蛋     R   调节炉火"
			if d.stage=="frying":
				return "E   %s    R   调火    %s · %s"%[("盛盘" if d.flipped else "翻面"),heat_name(),doneness()]
			return "电磁炉    /    R   调火    "+heat_name()
		"plate":
			if d.stage=="served":return "E   享用%s煎蛋     R   端起餐盘"%d.result
			if d.stage=="dish":return "E   端起用过的餐盘，带去水槽"
			return "R   拿起白瓷餐盘"
		"tap":
			if d.stage=="sink" and d.tap:return "E   冲洗餐盘并归位"
			return "E   "+("关上水龙头" if d.tap else "打开水龙头")
	return ""
func notify(line:String) -> void:
	home.room.hud.tell(line)
func use(key:String) -> void:
	var d:Dictionary=home.d
	match key:
		"eggs":
			if d.stage!="empty":notify("先完成台面上的这份早餐。");return
			if home.frac["fridge"]<.72:notify("先拉开冷藏门。");return
			d.stage="raw"
			home.room.sfx("drawer",Vector3(8.99,1.13,-4.94),-14)
			notify("取了两枚鸡蛋，放到岛台砧板上。")
		"board":
			if d.stage!="raw":notify("冰箱中层的搁架上放着鸡蛋。");return
			d.stage="prepped"
			shell_player.play()
			notify("蛋已经打好。到抽油烟机下的平底锅前按 E 下锅。")
		"hob":
			if d.stage=="prepped":
				d.stage="frying"
				if d.heat==0:d.heat=2
				d.cook=0.;d.flipped=false
				notify("蛋白开始凝固。R 调火，边缘泛白后按 E 翻面。")
			elif d.stage=="frying":
				if d.cook<7.:notify("蛋白尚未定形，先让锅底再热一会儿。");return
				if not d.flipped:
					d.flipped=true
					home.room.sfx("tongs",Vector3(7.425,1.02,-5.08),-11)
					home.flip_pan()
				else:
					d.result=doneness();d.stage="served";d.heat=0
					home.household.dock(home.household.P)
					home.room.sfx("ceramic",Vector3(6.03,.96,-3.15),-12)
					notify("%s煎蛋已盛在岛台的瓷盘里，炉火已关。"%d.result)
			else:cycle_heat()
		"plate":
			if d.stage=="served":
				d.stage="dish";d.meals=int(d.meals)+1;d.last_meal=home.room.clockwork.stamp
				home.household.ledger.add(str(d.result)+"煎蛋")
				home.room.sfx("ceramic",Vector3(6.03,.96,-3.15),-15)
				notify("吃过了一份%s煎蛋。餐盘还要洗一洗。"%d.result)
			elif d.stage=="dish":home.household.pick_plate();notify("端到水槽前，对准槽底按 F 放稳。")
			else:notify("先在灶上煎好一份早餐。")
		"tap":
			if d.stage=="sink" and d.tap:
				d.stage="empty";d.tap=false
				home.household.dock(home.household.P)
				home.room.sfx("ceramic",Vector3(6.05,.80,-5.20),-14)
				notify("洗净的餐盘回到了岛台。")
			else:d.tap=not d.tap
	refresh()
	home.room.save_game()
func cycle_heat() -> void:
	home.d.heat=(int(home.d.heat)+1)%4
	home.room.sfx("switch",Vector3(7.61,.96,-5.18),-16)
	notify("电磁炉 · "+heat_name())
	refresh()
	home.room.save_game()
func refresh() -> void:
	var d:Dictionary=home.d
	# Once prep is over a foreground board trigger must not eclipse the dish.
	home.breakfast_board_hit.collision_layer=1 if d.stage in ["empty","raw","prepped"] else 0
	home.item("CounterEgg").visible=d.stage=="raw"
	home.item("MixingBowl").visible=d.stage=="prepped"
	home.item("PanEgg").visible=d.stage=="frying"
	home.item("ServedEgg").visible=d.stage=="served"
	home.item("HobIndicator").visible=d.heat>0
	home.item("RunningWater").visible=false
	water_fx.set_running(bool(d.tap),d.stage=="sink",home.room.simulated_plate_spray())
	var lit:StandardMaterial3D=home.finishes.materials.get("LitHob")
	if lit:
		lit.emission=Color("#ff6237")
		lit.emission_energy_multiplier=float(d.heat)*.8
	steam.visible=d.stage=="frying" and d.heat>0
	steam.material_override.set_shader_parameter("intensity",.22+float(d.heat)*.14)
	home.play_loop(frying,steam.visible)
	frying.volume_db=-26.+float(d.heat)*2.
	home.play_loop(sink,d.tap)
	var egg:StandardMaterial3D=home.finishes.materials.get("EggWhite")
	if egg:
		var amount:=float(d.cook)
		egg.albedo_color=Color("#edd799").lerp(Color("#fff6dd"),smoothstep(0.,11.,amount)).lerp(Color("#aa7243"),smoothstep(26.,47.,amount))
func tick(dt:float) -> void:
	if home.d.stage=="frying" and home.d.heat>0:
		home.d.cook=minf(55.,float(home.d.cook)+dt*[0.,.7,1.45,2.4][int(home.d.heat)])
		heat_acc+=dt
		if heat_acc>.47:
			heat_acc=0.
			refresh()
