extends RefCounted
const COUNTER_AIM:=Vector3(8.29,.9175,-4.985)
const COUNTER_VIEW:=Vector3(8.29,.012,-4.22)

func press(room,code:int) -> void:
	var event:=InputEventKey.new()
	event.pressed=true
	event.physical_keycode=code
	room._unhandled_input(event)

func run(t,room) -> void:
	room.start_play()
	room.quiet_walk=true
	var storage=room.home.cold_storage
	var carton:RigidBody3D=storage.milk
	var stock_name:String=storage.TITLE
	var slot:Vector3=storage.DOCK
	await t.face(Vector3(9.03,.012,-4.14),carton.global_position)
	await t.settle(8)
	t.check(not room.home.d.fridge and room.action_id!="home_cold_milk","the closed refrigerator blocks access to the carton")
	await t.face(Vector3(8.78,.012,-3.67),Vector3(8.68,1.26,-4.69))
	t.check(room.action_id=="home_fridge","the existing refrigerator handle can be selected")
	if room.action_id!="home_fridge":return
	press(room,KEY_E)
	await room.get_tree().create_timer(.91).timeout
	await t.face(Vector3(9.03,.012,-4.14),carton.global_position)
	await t.settle(8)
	t.check(room.action_id=="home_cold_milk" and room.home.frac.fridge>.75,"opening the door exposes the separate carton on the real upper shelf")
	if room.action_id!="home_cold_milk":return
	await t.shot("fridge-milk-on-shelf")
	press(room,KEY_E)
	await room.get_tree().create_timer(.65).timeout
	t.check(room.props.held==carton and carton.global_position.distance_to(slot)>.12,"E carries the same physical carton away from the shelf")
	if room.props.held!=carton:return
	var anchor:Vector3=carton.get_meta("grip_point")
	print("QA CARTON HAND reach=",room.hands.contact_distance," error=",room.hands.contact_error,
		" visible=",room.hands.visible)
	t.check(room.hands.visible and room.hands.engaged and room.hands.grip_kind=="grip" and room.hands.contact_error<.030 and is_equal_approx(anchor.x,storage.SIZE.x*.5),"the visible right hand stays on the carton's right panel instead of floating around its centre")
	room.save_game()
	var midcarry=room.Memory.new()
	midcarry.restore()
	var mid_pose:Array=midcarry.data.props.get(stock_name,[])
	t.check(mid_pose.size()==2 and slot.distance_to(mid_pose[0])<.025,"a mid-carry checkpoint saves the last supported pose, never a floating carton")
	await t.shot("fridge-milk-carried")
	await t.face(Vector3(9.03,.012,-4.11),Vector3(9.168,storage.RACK_TOP,-4.977))
	await t.settle(8)
	press(room,KEY_F)
	await t.settle(22)
	t.check(room.props.held==null and carton.global_position.distance_to(slot)<.015,"F places that physical carton back on the upper shelf, leaving the hand empty")
	var saved=room.Memory.new()
	saved.restore()
	var restored_pose:Array=saved.data.props.get(stock_name,[])
	t.check(restored_pose.size()==2 and carton.global_position.distance_to(restored_pose[0])<.015,"the saved carton pose matches the supported shelf placement")
	await t.shot("fridge-milk-returned")
	await t.face(Vector3(8.84,.012,-3.90),Vector3(8.91,1.19,-4.97))
	t.check(room.action_id=="home_eggs","the independent carton does not overlap the middle-shelf egg target")
	press(room,KEY_E)
	t.check(room.home.d.stage=="raw","the original egg and breakfast workflow remains playable")
	# Exercise the ordinary generic placement separately so reload must
	# respect the player's actual choice, not always send the milk home.
	await t.face(Vector3(9.03,.012,-4.14),carton.global_position)
	await t.settle(8)
	press(room,KEY_E)
	await room.get_tree().create_timer(.5).timeout
	t.check(room.props.held==carton,"the milk carton can be taken out a second time")
	if room.props.held!=carton:return
	await t.face(COUNTER_VIEW,COUNTER_AIM)
	await t.settle(8)
	press(room,KEY_F)
	await t.settle(18)
	t.check(room.props.held==null and on_counter(carton),"ordinary F can put milk down on the adjacent worktop")
	var counter_save=room.Memory.new()
	counter_save.restore()
	var counter_pose:Array=counter_save.data.props.get(stock_name,[])
	t.check(counter_pose.size()==2 and carton.global_position.distance_to(counter_pose[0])<.022,"the checkpoint records the chosen worktop pose rather than returning the milk to the refrigerator")

func on_counter(carton:RigidBody3D) -> bool:
	var p:=carton.global_position
	return Vector2(p.x-COUNTER_AIM.x,p.z-COUNTER_AIM.z).length()<.07 and absf(p.y-1.004)<.023

func verify_reload(t,room) -> void:
	room.start_play()
	var storage=room.home.cold_storage
	var carton:RigidBody3D=storage.milk
	await t.settle(16)
	t.check(room.props.held==null and on_counter(carton),"a newly launched game restores the chosen worktop pose and the player's hand empty")
	t.check(room.home.d.stage=="raw","the reloaded breakfast and refrigerator records coexist")
	await t.face(COUNTER_VIEW,carton.global_position)
	await t.settle(8)
	press(room,KEY_E)
	await room.get_tree().create_timer(.5).timeout
	if room.props.held!=carton:
		t.check(false,"the restored carton can be picked up from the worktop")
		return
	await t.face(Vector3(9.03,.012,-4.11),Vector3(9.168,storage.RACK_TOP,-4.977))
	await t.settle(8)
	press(room,KEY_F)
	await t.settle(18)
	t.check(room.props.held==null and carton.global_position.distance_to(storage.DOCK)<.018,"the restored carton can be deliberately put back inside the refrigerator")

func verify_shelf_reload(t,room) -> void:
	room.start_play()
	var storage=room.home.cold_storage
	await t.settle(16)
	t.check(room.props.held==null and storage.milk.global_position.distance_to(storage.DOCK)<.018,"a second restart respects the player's deliberate choice to put the milk back on its shelf")
