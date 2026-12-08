extends RefCounted
## Step through the original keyboard entry points and inspect physical/persistent state.
func walk_to(t,g,walk,target:Vector3) -> bool:
	g.pitch=0.
	walk.press(KEY_W)
	for i in 160:
		var delta:Vector3=target-g.player.position
		if Vector2(delta.x,delta.z).length()<.16:break
		g.yaw=atan2(-delta.x,-delta.z)
		await g.get_tree().physics_frame
	walk.press(KEY_W,false)
	await t.settle(3)
	return Vector2(g.player.position.x-target.x,g.player.position.z-target.z).length()<.34

func along(t,g,walk,points:Array) -> bool:
	for p:Vector3 in points:
		if not await walk_to(t,g,walk,p):
			print("QA HERB route blocked at ",g.player.position," toward ",p)
			return false
	return true

func face_here(t,g,point:Vector3) -> void:
	await t.face(g.player.position,point)
	await t.settle(16)

func state(v,label:String) -> void:
	print("QA HERB ",label," held=",v.holding()," station=",v.station()," data=",v.data," effect=",v.effect)

func run(t,g) -> void:
	g.start_play()
	g.s.quality=0
	g.configure_quality()
	var h=g.home
	var v=h.herbs
	var walk=preload("res://home/home_checks.gd").new()
	walk.t=t;walk.room=g;walk.home=h
	await t.face(Vector3(2.48,.01,-1.14),Vector3(4.0,1.5,-1.14))
	t.check(await walk_to(t,g,walk,Vector3(3.89,0.,-1.14)),"walk from bedroom into the shared home without a quest lock")
	await t.face(Vector3(3.92,.01,-1.24),v.can.global_position+Vector3.UP*.03)
	g.update_target()
	t.check(g.action_id=="home_herb_can","real camera ray finds the can just outside the bedroom")
	if g.action_id!="home_herb_can":return
	await walk.tap(KEY_E)
	t.check(v.holding() and v.data.water==0 and not v.water_plane.visible,"pick up the physical empty enamel watering can")
	var kitchen_route:=await along(t,g,walk,[Vector3(4.04,0.,-1.23),Vector3(4.04,0.,-4.26),Vector3(6.10,0.,-4.24)])
	t.check(kitchen_route and v.holding(),"carry the can physically around the kitchen island")
	if not kitchen_route or not v.holding():return
	await face_here(t,g,v.FILL)
	state(v,"before-fill")
	await walk.tap(KEY_F)
	t.check(v.holding() and v.data.water==v.CAPACITY and v.water_plane.visible,"F at the kitchen sink fills the held can and adds visible water")
	state(v,'after-action')
	await walk.wait_real(1.02)
	var lounge_route:=await along(t,g,walk,[Vector3(4.04,0.,-4.26),Vector3(4.04,0.,-1.23),Vector3(5.97,0.,-1.23),Vector3(5.97,0.,2.47),Vector3(6.33,0.,2.47)])
	t.check(lounge_route and v.holding(),"carry the filled can through the living room")
	if not lounge_route or not v.holding():return
	await face_here(t,g,Vector3(6.33,1.14,3.166))
	await walk.tap(KEY_E)
	t.check(bool(h.d.balcony) and v.holding() and v.data.water==v.CAPACITY,"push the glass door with the free hand without dropping or losing water")
	if not bool(h.d.balcony):return
	await walk.wait_real(.80)
	var balcony_route:=await along(t,g,walk,[Vector3(6.34,0.,3.84),Vector3(5.96,0.,3.89)])
	t.check(balcony_route and v.holding(),"open glass doorway permits walking onto the balcony with the can")
	if not balcony_route or not v.holding():return
	await face_here(t,g,v.POT+Vector3.UP*.29)
	state(v,"before-pot")
	await walk.tap(KEY_F)
	t.check(v.holding() and v.data.water==v.CAPACITY-1 and v.data.watered_day==int(g.s.day) and v.soil_material.roughness<.56,"pouring uses a dose and visibly wets the plant soil")
	await t.settle(12)
	await t.shot("house-herbs-watered")
	state(v,'after-action')
	await walk.wait_real(1.02)
	await walk.tap(KEY_F)
	t.check(v.data.water==v.CAPACITY-1 and v.data.visits==1,"watering again the same day does not spend another dose")
	var return_route:=await along(t,g,walk,[Vector3(6.33,0.,3.84),Vector3(6.31,0.,2.50),Vector3(5.97,0.,2.47),Vector3(5.97,0.,-1.23),Vector3(3.90,0.,-1.23)])
	t.check(return_route and v.holding(),"walk back to the bedroom-side stand with one dose left")
	if not return_route or not v.holding():return
	await face_here(t,g,v.REST-Vector3.UP*.09)
	state(v,"before-return")
	await walk.tap(KEY_F)
	await t.settle(8)
	t.check(not v.holding() and v.can.global_position.distance_to(v.REST)<.12,"F puts the same can back on its wooden stand")
	var memory:RefCounted=g.Memory.new()
	g.save_game();memory.restore()
	t.check(int(memory.data.home.herbs.water)==1 and int(memory.data.home.herbs.watered_day)==int(g.s.day),"the remaining water and watered day survive a real save/read")
	t.check(not memory.data.home.house_log.is_empty() and str(memory.data.home.house_log[0].entry)=="给阳台香草浇水","the completed action is recorded in the household ledger")
