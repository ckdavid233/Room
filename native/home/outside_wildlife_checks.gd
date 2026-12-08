extends RefCounted

func fixture(t,w) -> void:
	var lookout:=Vector3(14.24,1.47,-1.66)
	w.sample(.016,lookout,895.,0.,false)
	t.check(not w.bird.visible and not w.copper.visible,"closed doorway releases all wildlife draw work")
	w.sample(.016,lookout,895.,0.,true)
	t.check(w.bird.visible and w.copper.visible and w.bird_state=="perch" and w.bird.position.distance_to(w.BENCH)<.012,"fair afternoon reveals a grounded bench sparrow and a resting butterfly")
	t.check(w.bird.find_child("AlertHead",true,false)!=null and w.folded[0].visible and not w.wings[0].visible and w.copper_wings.size()==2,"full bird model and two patterned membrane wings exist")
	var near:Vector3=w.BENCH+Vector3(0.,.52,.82)
	for i in 16:w.sample(.0167,near,895.,0.,true)
	t.check(w.bird_state=="flight" and w.wings[0].visible and not w.folded[0].visible,"near footsteps trigger a delayed alert and articulated launch")
	var rising:float=w.bird.position.y
	for i in 32:w.sample(.0167,near,895.,0.,true)
	t.check(w.bird.position.y>maxf(w.BENCH.y,rising)+.22,"sparrow takes a visible aerial path without snapping to the next perch")
	for i in 120:w.sample(.0167,lookout,895.,0.,true)
	t.check(w.bird_state=="perch" and w.bird.position.distance_to(w.FENCE)<.016 and w.folded[0].visible,"sparrow brakes, lands on the fence cap and folds the wings")
	w.sample(.016,lookout,896.,.92,true)
	t.check(not w.copper.visible and w.bird_state=="flight" and w.bird_dest==-1,"heavy rain removes the butterfly and sends active bird to shelter")
	for i in 130:w.sample(.0167,lookout,896.,.92,true)
	t.check(not w.bird.visible and not w.copper.visible,"heavy rain does not respawn either animal")
	w.sample(.016,lookout,1285.,0.,true)
	t.check(not w.bird.visible and not w.copper.visible,"night prevents day wildlife from spawning")
	w.sample(.016,lookout,895.,0.,true)
	var landing:Vector3=w.STONES[w.copper_place]
	w.sample(.02,landing+Vector3(0,.7,.1),895.,0.,true)
	t.check(w.copper_is_flying,"butterfly leaves its stone when approached")
	for i in 78:w.sample(.0167,lookout,895.,0.,true)
	t.check(w.copper.position.y>landing.y+.29,"independent meandering butterfly path rises above the planting edge")
	for i in 235:w.sample(.0167,lookout,895.,0.,true)
	t.check(not w.copper_is_flying and w.copper.position.distance_to(w.STONES[w.copper_place])<.004,"butterfly brakes and rests back on the stone rim")

func run(t,g) -> void:
	g.start_play()
	var w=g.home.courtyard.wildlife
	fixture(t,w)
	var lookout:=Vector3(14.24,1.47,-1.66)
	g.clockwork.set_minute(895.)
	g.s.weather=0
	g.apply_hour()
	await t.face(Vector3(lookout.x,.006,lookout.z),w.BENCH+Vector3.UP*.057)
	w.settle_bird(0)
	await t.settle(9)
	t.check(w.bird.visible and w.bird_state=="perch","actual daytime running courtyard keeps visible bird while camera watches from a distance")
	g.hud.notice=""
	await t.shot("garden-wildlife-sparrow")
	var controls=preload("res://home/home_checks.gd").new()
	controls.t=t
	controls.room=g
	controls.home=g.home
	controls.press(KEY_W)
	for i in 63:await g.get_tree().physics_frame
	controls.press(KEY_W,false)
	await t.settle(16)
	t.check(w.bird_state=="flight" or w.bird_place==1,"ordinary forward walking flushes the real in-game bird")
	await t.face(Vector3(13.77,.006,-.39),w.STONES[0])
	w.copper_place=0
	w.copper.position=w.STONES[0]
	w.copper_t=0.
	w.copper_is_flying=false
	await t.settle(6)
	await t.shot("garden-wildlife-butterfly")
