extends Node
## Study samples, physical fruit, breakfast service and an owned coffee station.
const P=Vector3(6.03,.951,-3.15)
const BASIN=Vector3(6.045,.753,-5.20)
var home
var ledger=preload("res://home/ledger.gd").new()
var sofa:Node3D
var sofa_textiles:Node3D
var lounge_finish=preload("res://home/living_window_finish.gd").new()
var plate:RigidBody3D
var pears:Array[RigidBody3D]=[]
var oven=preload("res://home/oven.gd").new()
var coffee=preload("res://home/coffee.gd").new()
func place(scene:PackedScene,at:Vector3,angle:=0.) -> Node3D:
	var node:Node3D=scene.instantiate()
	home.add_child(node)
	node.position=at;node.rotation.y=angle
	return node
func setup(h) -> void:
	home=h
	ledger.setup(home,home.room.terminal)
	home.room.terminal.ledger=ledger
	var d:Dictionary=home.d
	d.merge({"coffee":{},"settee":true,"fruit_day":home.room.s.day,"eaten":[],"fruit_count":0,"cinema":{}},false)
	sofa=place(preload("res://home/scans/settee.glb"),Vector3(4.77,.009,1.20),PI*.5)
	sofa_textiles=place(preload("res://home/settee-textiles.glb"),Vector3.ZERO)
	fit_sofa()
	add_child(lounge_finish)
	lounge_finish.setup(home,sofa_textiles,sofa)
	home.hit(Vector3(3.55,.85,.47),Vector3(.31,.12,.38),"swatches")
	place(preload("res://home/scans/plant.glb"),Vector3(8.59,.004,3.59),2.1)
	home.block(Vector3(8.59,.16,3.59),Vector3(.31,.32,.31))
	place(preload("res://home/scans/burl-bowl.glb"),Vector3(4.74,.934,-3.427),.4)
	# A low cylinder provides a stable support for each pear inside the burl bowl.
	home.block(Vector3(4.74,.958,-3.427),Vector3(.183,.045,.18))
	for i in 3:
		var shape:=SphereShape3D.new()
		shape.radius=.037
		var fruit:RigidBody3D=home.room.props.body(["秋梨","青梨","香梨"][i],.17,fruit_at(i),shape,home.room.s.props)
		fruit.set_meta("impact_sound","linen")
		fruit.set_meta("grip_point",Vector3(.026,-.009,.009))
		fruit.set_meta("grip_close",.68)
		var pear:=preload("res://home/scans/pear.glb").instantiate()
		fruit.add_child(pear)
		pear.rotation=Vector3(.2*i,i*2.39,.15-.13*i)
		pears.append(fruit)
		if i in d.eaten:remove_fruit(fruit)
	var shape:=CylinderShape3D.new()
	shape.radius=.136;shape.height=.027
	plate=home.room.props.body("白瓷早餐盘",.39,P,shape,home.room.s.props)
	plate.set_meta("action","home_plate")
	plate.set_meta("impact_sound","ceramic")
	plate.set_meta("grip_point",Vector3(.122,.003,.045))
	plate.set_meta("grip_close",.63)
	var pick:=Area3D.new()
	pick.set_meta("action","home_plate")
	plate.add_child(pick)
	var box:=BoxShape3D.new()
	box.size=Vector3(.30,.087,.30)
	home.room.props.collision(pick,box)
	for tag in ["MealPlate","ServedEgg"]:
		var mesh:=home.item(tag) as MeshInstance3D
		mesh.reparent(plate,false)
		mesh.position=Vector3.ZERO
	if d.stage=="sink":dock(BASIN)
	else:recover_buried_breakfast()
	var kettle:=place(preload("res://home/scans/kettle.glb"),coffee.DOCK)
	add_child(coffee)
	coffee.setup(home,kettle)
	oven.setup(self,home)
func fit_sofa() -> void:
	sofa.visible=bool(home.d.settee)
	sofa_textiles.visible=sofa.visible
	home.item("LivingSofa").visible=not home.d.settee
	home.item("WovenThrow").visible=not home.d.settee
	if home.sofa_base:
		var c:=home.sofa_base.get_child(0) as CollisionShape3D
		c.shape.size=Vector3(1.02,.64,2.40 if home.d.settee else 2.88)
func fruit_at(i:int) -> Vector3:
	return Vector3(4.74+[-.044,.037,.008][i],1.023,-3.427+[-.031,-.032,.045][i])
func new_day() -> void:
	if int(home.d.fruit_day)==int(home.room.s.day):return
	home.d.fruit_day=home.room.s.day
	for idx in home.d.eaten:
		var b:RigidBody3D=pears[int(idx)]
		oven.d.roasts.erase(str(int(idx)))
		oven.colour(int(idx))
		b.set_meta("action","prop")
		b.position=fruit_at(int(idx));b.rotation=Vector3.ZERO
		b.collision_layer=1;b.collision_mask=1;b.show()
		b.freeze=false
		b.linear_velocity=Vector3.ZERO;b.angular_velocity=Vector3.ZERO
	home.d.eaten=[]
func remove_fruit(b:RigidBody3D) -> void:
	b.hide();b.freeze=true;b.collision_layer=0;b.collision_mask=0
func eat_pear(b:RigidBody3D) -> void:
	home.room.props.release()
	remove_fruit(b)
	var idx:=pears.find(b)
	if idx not in home.d.eaten:home.d.eaten.append(idx)
	home.d.fruit_count=int(home.d.fruit_count)+1
	home.room.sfx("tea_leaves",home.room.camera.position,-14)
	if float(oven.d.roasts.get(str(idx),0.))>5.:
		oven.d.baked=int(oven.d.baked)+1
		ledger.add(oven.description(idx))
		home.room.hud.tell(oven.description(idx)+"留下甜香。")
	else:home.room.hud.tell("梨肉清甜。碗里的水果会在次日补齐。")
	home.room.save_game()
func dock(at:Vector3) -> void:
	if home.room.props.held==plate:home.room.props.release()
	var pose:=Transform3D(Basis.IDENTITY,at)
	plate.global_transform=pose
	PhysicsServer3D.body_set_state(plate.get_rid(),PhysicsServer3D.BODY_STATE_TRANSFORM,pose)
	plate.linear_velocity=Vector3.ZERO;plate.angular_velocity=Vector3.ZERO
	PhysicsServer3D.body_set_state(plate.get_rid(),PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY,Vector3.ZERO)
	PhysicsServer3D.body_set_state(plate.get_rid(),PhysicsServer3D.BODY_STATE_ANGULAR_VELOCITY,Vector3.ZERO)
	plate.reset_physics_interpolation()
func recover_buried_breakfast() -> bool:
	# Older saves can have a loaded plate below the cutting board's top.
	if not home.d.stage in ["served","dish"]:return false
	var at:=plate.global_position
	if absf(at.x-5.23)>.35 or absf(at.z+3.23)>.27 or at.y<.91 or at.y>=.97:return false
	dock(P)
	return true
func holding_plate() -> bool:return plate!=null and home.room.props.held==plate
func aim_sink() -> bool:
	var cam:Camera3D=home.room.camera
	var v:Vector3=BASIN+Vector3.UP*.14-cam.position
	return v.length()<2.4 and (-cam.global_basis.z).dot(v.normalized())>.91
func put_in_sink() -> bool:
	if not holding_plate() or home.d.stage!="dish" or not aim_sink():return false
	dock(BASIN)
	home.d.stage="sink"
	home.kitchen.refresh()
	home.room.sfx("ceramic",BASIN,-15)
	home.room.hud.tell("餐盘放进水槽。E 打开水龙头，再冲净餐盘。")
	home.room.save_game()
	return true
func pick_plate() -> void:
	home.room.props.take(plate)
	home.room.props.keep_rotation=true
	home.room.props.aim_rotation=Quaternion.IDENTITY
	home.room.save_game()
func held_hint() -> String:
	if holding_plate():
		if can_dine():return "T   把早餐放到阳台桌上坐下    /    F   放稳"
		if home.d.stage=="served":return "R   品尝煎蛋    /    F   把早餐放稳    /    E   放手"
		if home.d.stage=="dish" and aim_sink():return "F   放进水槽    /    E   放手"
		return "F   把餐盘放稳    /    E   放手"
	if home.room.props.held in pears and oven.aims_at_rack():return "F   放在烤盘上    /    R   吃梨"
	if home.room.props.held in pears:return "R   吃梨    /    F   放稳    /    E   放手"
	return ""
func held_use() -> bool:
	var b:RigidBody3D=home.room.props.held
	if b in pears:eat_pear(b);return true
	if holding_plate():
		if home.d.stage=="served":home.kitchen.use("plate")
		return true
	return false
func sample_sofa() -> void:
	home.d.settee=not home.d.settee
	fit_sofa()
	home.room.sfx("linen",Vector3(3.55,.85,.47),-14)
	home.room.hud.tell("客厅已换上深色拉扣皮沙发。" if home.d.settee else "客厅已换上鞍棕模块沙发与条纹搭毯。")
func cinema() -> void:
	var saved:Dictionary=home.d.cinema
	if saved.is_empty():
		for k in home.lighting.CIRCUITS:
			saved[k]=int(home.d.circuits[k])
			home.d.circuits[k]=1 if k=="Floor" else 0
		home.room.hud.tell("观影灯光。再按 L 恢复之前的照明。")
	else:
		for k in home.lighting.CIRCUITS:home.d.circuits[k]=clampi(int(saved.get(k,0)),0,3)
		saved.clear()
		home.room.hud.tell("已恢复原先的五路照明。")
	home.lighting.dirty=.4
	home.room.save_game()

func can_dine() -> bool:
	return holding_plate() and home.d.stage=="served" and home.room.player.position.distance_squared_to(Vector3(7.23,0,4.14))<2.15 and home.room.player.position.z>3.20
func dine() -> bool:
	if not can_dine():return false
	dock(Vector3(7.73,.735,4.18))
	home.sit("patioseat")
	return true
