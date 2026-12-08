extends RefCounted
const Garden=preload("res://home/garden.gd")

func pose(t,g,p:Vector3,at:Vector3) -> void:
	g.player.velocity=Vector3.ZERO
	g.view_motion.reset()
	await t.face(p,at)
	await t.settle(16)
	g.camera.look_at(at)
	g.yaw=g.camera.rotation.y
	g.pitch=g.camera.rotation.x
	g.update_target()

func run(t,g) -> void:
	g.start_play()
	var garden=g.home.garden
	var herbs=g.home.herbs
	var walk=preload("res://home/home_checks.gd").new()
	walk.t=t
	walk.room=g
	walk.home=g.home
	var yard=g.home.courtyard
	var route=preload("res://home/herb_care_checks.gd").new()
	t.check(garden.stage(0)==0 and garden.stage(1)==0 and garden.stage(2)==0,"three optional pots start next to the walkable east border")
	await pose(t,g,yard.INSIDE_SAFE,Vector3(9.57,1.17,-1.42))
	await walk.tap(KEY_E)
	await walk.wait_real(.78)
	t.check(yard.opened,"existing front door opens for the gardening route")
	t.check(await route.along(t,g,walk,[yard.YARD_IN,Vector3(13.1,0.,-1.43),Vector3(16.85,0.,-1.43),Vector3(16.85,0.,-.19),Vector3(17.76,0.,-.19),Vector3(17.76,0.,.44)]),"garden bench can be reached on foot from inside through the real courtyard")
	var good_starts:=true
	for i in 3:
		var z:float=Garden.ZS[i]
		await pose(t,g,Vector3(17.68,0.,z),garden.soil_at(i)+Vector3.UP*.09)
		t.check(g.action_id=="home_garden_pot"+str(i),"focus ray reaches the real terracotta pot "+str(i))
		if i==0:
			await walk.tap(KEY_R)
			await walk.tap(KEY_R)
			await walk.tap(KEY_R)
			t.check(garden.data.plots[i].seed==i,"seed choice cycles cleanly without sowing")
		await walk.tap(KEY_E)
		good_starts=good_starts and garden.stage(i)==1
	t.check(good_starts and garden.last_stages==[1,1,1],"ordinary E sows all pots without auto-watering indoors or outside")
	await pose(t,g,Vector3(17.65,0.,2.28),Garden.SIGN_AT)
	t.check(g.action_id=="home_garden_sign","the in-world wood notice has a real E focus")
	await pose(t,g,Vector3(3.92,.01,-1.24),herbs.can.global_position+Vector3.UP*.03)
	t.check(g.action_id=="home_herb_can","gardening uses the existing indoor watering can object")
	await walk.tap(KEY_E)
	t.check(herbs.holding(),"player really holds the can")
	t.check(await route.along(t,g,walk,[Vector3(4.04,0.,-1.23),Vector3(4.04,0.,-4.26),Vector3(6.10,0.,-4.24)]),"can stays in hand around the kitchen island")
	await pose(t,g,Vector3(6.1,0.,-4.24),herbs.FILL)
	print("QA GARDEN sink held=",herbs.holding()," station=",herbs.station()," cam=",g.camera.global_position)
	await walk.tap(KEY_F)
	t.check(herbs.data.water==herbs.CAPACITY,"existing kitchen operation fills the common can")
	await walk.wait_real(1.05)
	t.check(await route.along(t,g,walk,[Vector3(4.04,0.,-4.26),Vector3(4.04,0.,-1.23),Vector3(6.98,0.,-1.22),Vector3(8.81,0.,-1.40)]),"carry the filled can through the living room, not a QA spawn")
	if yard.opened:yard.use("entry_door")
	await walk.wait_real(.68)
	await pose(t,g,yard.INSIDE_SAFE,Vector3(9.57,1.17,-1.42))
	print("QA GARDEN door held=",herbs.holding()," opened=",yard.opened," collider=",g.props.hand_ray(g.camera,1.86).get("collider") if herbs.holding() else "empty")
	t.check(herbs.front_in_reach(),"closed front door can be pushed with a free hand")
	await walk.tap(KEY_E)
	await walk.wait_real(.75)
	t.check(yard.opened and herbs.holding(),"same E walks out without dropping a full can")
	t.check(await route.along(t,g,walk,[yard.YARD_IN,Vector3(13.1,0.,-1.43),Vector3(16.85,0.,-1.43),Vector3(16.85,0.,-.19),Vector3(17.76,0.,-.19),Vector3(17.76,0.,.44)]) and herbs.holding(),"carry actual water to the pots on foot")
	for i in 2:
		await pose(t,g,Vector3(17.68,0.,Garden.ZS[i]),garden.soil_at(i)+Vector3.UP*.09)
		t.check(garden.focused(herbs)==i and "浇水" in herbs.held_hint(),"held can finds the nearby pot and displays the real F instruction "+str(i))
		await walk.tap(KEY_F)
		t.check(garden.stage(i)==2 and garden.dirt[i].albedo_color.is_equal_approx(Garden.MOIST) and herbs.data.water==1-i,"watering spends one shared dose, sprouts and visibly darkens soil "+str(i))
		await walk.wait_real(1.05)
	await pose(t,g,Vector3(17.68,0.,Garden.ZS[2]),garden.soil_at(2)+Vector3.UP*.09)
	await walk.tap(KEY_F)
	t.check(garden.stage(2)==1 and herbs.data.water==0,"same pot is not watered for free with an empty can")
	await walk.tap(KEY_E)
	g.s.weather=1
	g.s.forecast=2
	g.air.rainfall=1.
	g.air.update_appearance()
	await walk.wait_real(7.5)
	t.check(garden.stage(2)==2 and garden.dirt[2].albedo_color.is_equal_approx(Garden.MOIST),"real rain soaks the third outdoor pot without using a can")
	g.s.day+=1
	await walk.wait_real(.42)
	t.check(garden.stage(0)==3 and garden.stage(1)==3 and garden.stage(2)==3,"crossing an in-game day ripens each watered plant")
	t.check(garden.species[0].surface_get_array_len(0)!=garden.species[1].surface_get_array_len(0) and garden.species[1].surface_get_array_len(0)!=garden.species[2].surface_get_array_len(0),"flowers use three different petal silhouettes")
	if DisplayServer.get_name()!="headless":
		g.s.weather=0
		g.air.rainfall=0.
		g.air.update_appearance()
		await pose(t,g,Vector3(17.10,0.,1.18),Vector3(18.48,1.025,1.24))
		await t.shot("courtyard-grow-bench")
	await pose(t,g,Vector3(17.68,0.,Garden.ZS[1]),garden.soil_at(1)+Vector3.UP*.09)
	await walk.tap(KEY_E)
	t.check(garden.stage(1)==0 and garden.display[1].visible and garden.data.cut[1]==1 and garden.flowers[0].visible and garden.flowers[2].visible,"harvest adds the chosen stem to a keepsake vase and leaves other pots flowering")
	await walk.tap(KEY_R)
	await walk.tap(KEY_E)
	t.check(garden.stage(1)==1 and garden.data.plots[1].seed==2,"cleared pot can be replanted with a different seed")
	var restore:RefCounted=g.Memory.new()
	g.save_game()
	restore.restore()
	t.check(restore.data.home.garden==garden.data,"seed, wet state, growth, and vase persist in a real save")
	if DisplayServer.get_name()!="headless":
		await pose(t,g,Vector3(17.75,0.,2.28),Vector3(18.52,1.04,2.19))
		await t.shot("courtyard-vase")
