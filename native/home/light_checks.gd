extends RefCounted
func run(t,g) -> void:
	var h=g.home
	var a=preload("res://home/home_checks.gd").new()
	a.t=t;a.room=g;a.home=h
	g.start_play();g.quiet_walk=true;g.hud.notice=""
	g.s.quality=3;g.configure_quality()
	g.clockwork.data.speed=0;g.clockwork.set_minute(1268);g.apply_hour()
	g.clockwork.set_process(false);g.canopy.set_process(false);h.lighting.sample_day()
	g.budget.set_process(false)
	await a.tap(KEY_F4)
	for k in h.lighting.CIRCUITS:
		if h.d.circuits[k]:h.lighting.change(k,false)
	var sites:={
		"Bedroom":[Vector3(2.49,.01,1.04),Vector3(-.36,.24,-.50)],
		"Pendant":[Vector3(6.96,.01,-1.94),Vector3(5.58,.96,-3.20)],
		"Floor":[Vector3(6.53,.01,1.56),Vector3(4.31,1.10,2.47)],
		"Strip":[Vector3(7.32,.01,-3.75),Vector3(7.55,1.10,-5.29)],
		"Vanity":[Vector3(2.67,.01,-4.40),Vector3(1.91,1.19,-3.13)]
	}
	for k in sites:
		var spec:Array=sites[k]
		await t.face(spec[0],spec[1])
		g.hud.notice=""
		await a.wait_real(.55);await t.settle(18)
		var hdr_off:float=g.spotmeter.value
		g.spotmeter.toggle(true)
		await a.wait_real(.48)
		var dark:float=await a.luminance(Rect2(.32,.31,.36,.37))
		if k=="Floor":
			var shade:StandardMaterial3D=h.finishes.materials.get("FloorShade")
			t.check(shade!=null and is_zero_approx(shade.emission_energy_multiplier),"floor lamp cloth stays nonemissive when off")
		h.lighting.change(k,false)
		await a.wait_real(.68);await t.settle(21)
		var hdr_on:float=g.spotmeter.value
		var bright:float=await a.luminance(Rect2(.32,.31,.36,.37))
		if k=="Floor":
			var shade:StandardMaterial3D=h.finishes.materials.get("FloorShade")
			t.check(shade!=null and shade.emission_energy_multiplier>.15 and shade.emission_energy_multiplier<.60,"warm cloth transmission follows the floor circuit")
			g.hud.notice=""
			await t.shot("lounge-floor-light-close")
		var ev:=log(maxf(.0001,bright)/maxf(.0001,dark))/log(2.)
		print("QA CIRCUIT ",k," off=",snappedf(dark,.0001)," on=",snappedf(bright,.0001)," display_EV=",snappedf(ev,.01)," HDR_delta_EV=",snappedf(g.spotmeter.ev,.01)," spot_before=",snappedf(hdr_off,.0001)," spot_after=",snappedf(hdr_on,.0001))
		t.check(g.spotmeter.samples>1 and g.spotmeter.ev>.08,"live HDR spot responds to "+str(k))
		t.check(ev>.18,"lit surfaces respond to "+str(k))
		var one:=true
		for other in sites:
			if other!=k and int(h.d.circuits[other])!=0:one=false
		t.check(one,"independent circuit "+str(k))
		h.lighting.change(k,false)
	await a.tap(KEY_F4)
	# Weather and the moving glass share a continuous material transition in play.
	g.s.weather=1;g.clockwork.solar.sample(946);h.lighting.sample_day()
	await t.face(Vector3(7.66,.01,1.51),Vector3(6.21,1.11,3.70))
	await a.wait_real(2.2)
	t.check(h.loggia.spray.visible and h.loggia.glass[2].visible and h.loggia.wet>.95,"rain reaches glazing and deck finish")
	var door_pose:Vector3=h.loggia.glass[2].global_position
	h.use("home_balcony")
	await a.wait_real(1.1)
	t.check(h.loggia.glass[2].global_position.distance_to(door_pose)>1.0 and h.loggia.aperture>.90,"beads follow sliding door and exterior audio opens")
	g.hud.notice="";await t.shot("house-rain-loggia")
	g.s.weather=0;g.clockwork.solar.sample(946)
	await a.wait_real(2.2)
	t.check(not h.loggia.spray.visible and not h.loggia.glass[2].visible,"dry weather releases rain render passes")
	g.budget.set_process(true)
