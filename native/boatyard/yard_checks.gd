extends RefCounted
func key(room,k:int,pressed:=true) -> void:
	var e:=InputEventKey.new()
	e.physical_keycode=k
	e.pressed=pressed
	room._unhandled_input(e)

func wait(t,seconds:float) -> void:
	await t.get_tree().create_timer(seconds).timeout

func run(t,room) -> void:
	room.start_play()
	var yard=room.boatyard
	key(room,KEY_F1)
	t.check(room.guide.visible and room.mode=="guide","resident's illustrated floor plan opens from real play")
	room.guide.select(10)
	await t.settle(8)
	await t.shot("43-resident-handbook")
	key(room,KEY_ENTER)
	t.check(room.guide.marked==10 and room.mode=="play","handbook places a navigable marker in the room")
	await t.face(Vector3(2.195,.015,-1.46),yard.body.global_position)
	await t.settle(10)
	t.check(room.action_id=="boatyard","shelf model is accessible from beside the desk")
	key(room,KEY_E)
	await wait(t,.69)
	t.check(yard.active and yard.global_position.distance_to(yard.WORK)<.006,"drawing board deploys to its physical runners")
	key(room,KEY_SPACE)
	await wait(t,.78)
	t.check(yard.state.fitted==0,"unregistered parts cannot be pressed into the hull")
	key(room,KEY_SPACE,false)
	for i in 6:
		if i==2:
			key(room,KEY_ESCAPE)
			await wait(t,.5)
			await t.face(Vector3(2.195,.015,-1.46),yard.body.global_position)
			key(room,KEY_E)
			await wait(t,.65)
			t.check(yard.state.fitted==2 and yard.pieces[0].visible,"two installed assemblies survive leaving and returning to the shipyard")
		if i==3:key(room,KEY_TAB)
		if i==1:await t.shot("44-shipwrights-bench")
		var target:Vector3=yard.rests[i].origin+Vector3.UP*yard.lift
		var current:Vector3=target+Vector3(yard.offset.x,0,yard.offset.y)
		var here:Vector2=room.camera.unproject_position(yard.to_global(current))
		var dest:Vector2=room.camera.unproject_position(yard.to_global(target))
		var down:=InputEventMouseButton.new()
		down.button_index=MOUSE_BUTTON_LEFT
		down.pressed=true
		down.position=here
		room._unhandled_input(down)
		var move:=InputEventMouseMotion.new()
		move.position=dest
		room._unhandled_input(move)
		down.pressed=false
		down.position=dest
		room._unhandled_input(down)
		var turns:=roundi(absf(rad_to_deg(yard.theta))/15.)
		for k in turns:key(room,KEY_Q if yard.theta>0 else KEY_E)
		key(room,KEY_R)
		t.check(yard.aligned(),"normal drag, rotation and depth register part "+str(i+1))
		key(room,KEY_SPACE)
		await wait(t,.82)
		key(room,KEY_SPACE,false)
		if yard.state.fitted!=i+1:
			t.check(false,"lock assembly "+str(i))
			return
	if yard.plan_view:key(room,KEY_TAB)
	key(room,KEY_3)
	await t.settle(16)
	await t.shot("45-aoi-launch")
	t.check(yard.state.fitted==6 and yard.state.paint==2,"six independent assemblies form a repainted passenger launch")
	key(room,KEY_ESCAPE)
	await wait(t,.49)
	await t.face(Vector3(2.08,.015,-1.46),room.vec(room.meta.screenView.lookAt))
	key(room,KEY_E)
	key(room,KEY_N)
	await t.settle(24)
	var dock=room.terminal.harbour
	t.check(dock.active and dock.scene and dock.scene.built_hull and dock.scene.built_hull.find_child("Mast",true,false).visible,"the same six-piece custom model becomes the navigable PC vessel")
	if dock.active:
		key(room,KEY_ENTER)
		await t.settle(10)
		key(room,KEY_UP)
		await wait(t,1.1)
		t.check(dock.nav.velocity.length()>.15,"fitted launch responds to the engine telegraph")
	key(room,KEY_ESCAPE)
	var restored=room.Memory.new()
	restored.restore()
	t.check(restored.data.boatyard.fitted==6 and restored.data.boatyard.paint==2,"assembly progress and livery persist")
