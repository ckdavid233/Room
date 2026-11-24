extends RefCounted
func key(room,k:int) -> void:
	var e:=InputEventKey.new()
	e.physical_keycode=k
	e.pressed=true
	room._unhandled_input(e)

func measure(t,room,m) -> float:
	await t.settle(18)
	key(room,KEY_M)
	for i in 155:
		await t.settle(1)
		if not m.pending:break
	return m.reading

func run(t,room) -> void:
	room.start_play()
	var l=room.task_light
	var m=l.meter
	room.s.hour=3
	room.apply_hour()
	await t.face(Vector3(2.53,.01,-1.51),l.head.global_position)
	await t.settle(12)
	print("QA LAMP mount=",l.global_position," head=",l.head.global_position," eye=",room.camera.global_position," axis=",-l.emitter.global_basis.z.normalized()," card=",m.point()," action=",room.action_id)
	t.check(room.action_id=="task_lamp" and l.parts.size()==27 and l.bends.size()==2 and l.bulb!=null,"ray reaches the articulated lamp and its real two flexible power leads")
	key(room,KEY_T)
	await t.settle(8)
	t.check(l.inspect and room.mode=="task_light","T approaches the work light and gray card")
	var unlit:=await measure(t,room,m)
	key(room,KEY_C)
	key(room,KEY_E)
	var lit:=await measure(t,room,m)
	print("QA PHOTOMETER off=",unlit," on=",lit," delta=",m.delta_ev," backend=",m.last_backend," spot=",m.uv," bulb=",l.bulb," angles=",l.emitter.global_position.direction_to(m.point()).dot(-l.emitter.global_basis.z.normalized()))
	t.check(m.last_backend=="HDR" and lit>unlit*1.12 and m.delta_ev>.16,"four linear HDR samples resolve a genuine change in illumination on the printed gray card")
	await t.shot("39-architect-lamp")
	key(room,KEY_Z)
	await t.settle(22)
	await t.shot("40-galvanometer")
	var macro_read:=await measure(t,room,m)
	t.check(absf(log(macro_read/lit)/log(2.))<.52,"the same gray card from a second camera angle gives a consistent reflected reading")
	key(room,KEY_Z)
	key(room,KEY_R)
	key(room,KEY_F)
	t.check(l.emitter.visible and l.state.temp==2 and is_equal_approx(l.emitter.light_energy,l.BRIGHTNESS[3]),"temperature and dimmer controls drive the scene light")
	var before:Vector3=l.head.global_position
	var cable:Transform3D=l.parts[l.bends[0]].transform
	var arm:Transform3D=l.parts[0].transform
	var start:=InputEventMouseButton.new()
	start.button_index=MOUSE_BUTTON_LEFT
	start.pressed=true
	room._unhandled_input(start)
	var motion:=InputEventMouseMotion.new()
	motion.relative=Vector2(-46,-65)
	room._unhandled_input(motion)
	await t.settle(10)
	t.check(l.grab and room.hands.engaged,"hand takes the mechanical shade while dragging")
	start.pressed=false
	room._unhandled_input(start)
	t.check(before.distance_to(l.head.global_position)>.065 and cable!=l.parts[l.bends[0]].transform and arm!=l.parts[0].transform,"base linkage, flexible wire and shade move to one solved pose")
	key(room,KEY_T)
	t.check(room.mode=="play" and not l.grab,"desk interaction restores first person and releases the lamp")
	var cfg:=ConfigFile.new()
	cfg.load(room.state.save_path)
	t.check(is_equal_approx(float(cfg.get_value("room","task_light",{}).get("height",-1)),l.state.height),"mechanism and gray reference survive an atomic save")
