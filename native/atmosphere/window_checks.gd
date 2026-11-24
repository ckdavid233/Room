extends RefCounted

func wait_for_motion(room) -> void:
	await room.get_tree().create_timer(1.48).timeout

func run(t,room) -> void:
	room.start_play()
	room.hud.notice=""
	var drapes=room.drapes
	var canopy=room.canopy
	t.check(canopy.branches.size()==2 and canopy.blades[0].get_blend_shape_count()==1,"two articulated outside birch branches cast silhouette shadows")
	var rest:Vector3=canopy.branches[0].rotation
	await wait_for_motion(room)
	t.check(rest.distance_to(canopy.branches[0].rotation)>.0003,"breeze moves actual geometry outside the room")
	var standing:=Vector3(-1.64,.02,.62)
	var view:=Vector3(-3.27,1.77,-.08)
	await t.face(standing,view)
	await t.settle(25)
	await t.shot("27-open-casement")
	var original:Vector3=drapes.grips[0].global_position
	var fill:float=room.sky_fill.light_energy
	await t.face(Vector3(-1.99,.02,-1.12),original)
	t.check(room.action_id=="curtain","room ray can select the leading brass loop")
	if room.action_id!="curtain":return
	room.interact()
	await wait_for_motion(room)
	t.check(drapes.grips[0].global_position.z>original.z+1.05 and drapes.fraction[1]<.001 and room.sky_fill.light_energy<fill*.80,"one curtain travels independently and attenuates window light")
	await t.face(Vector3(-1.98,.02,.97),drapes.grips[1].global_position)
	t.check(room.action_id=="curtain" and int(room.action_body.get_meta("panel",-1))==1,"second independent grip remains available")
	if room.action_id!="curtain":return
	var click:=InputEventMouseButton.new()
	click.button_index=MOUSE_BUTTON_LEFT
	click.pressed=true
	room._unhandled_input(click)
	var drag:=InputEventMouseMotion.new()
	drag.relative=Vector2(124.,0)
	if Vector3.FORWARD.dot(room.camera.global_basis.x)<0.:drag.relative.x*=-1.
	room._unhandled_input(drag)
	await room.get_tree().create_timer(.40).timeout
	click.pressed=false
	room._unhandled_input(click)
	await wait_for_motion(room)
	t.check(drapes.grabbed<0 and drapes.fraction[1]>.18 and drapes.fraction[1]<.88,"mouse dragging leaves the curtain at a continuous intermediate opening")
	var memory=room.Memory.new()
	memory.restore()
	t.check(absf(memory.data.drapes[1]-drapes.fraction[1])<.01 and memory.data.drapes[0]>.99,"curtain stops are saved independently")
	drapes.toggle(1)
	if drapes.target[1]<.5:drapes.toggle(1)
	await wait_for_motion(room)
	await t.face(standing,view)
	await t.settle(28)
	await t.shot("28-drawn-linen")
	t.check(drapes.absorption()>.985 and room.sky_fill.light_energy<fill*.29,"paired panels close at the overlapping central hem")
	drapes.toggle(0)
	drapes.toggle(1)
	await wait_for_motion(room)
	await t.face(Vector3(.35,.02,1.47),Vector3(-2.44,1.23,-.61))
	await t.settle(23)
	await t.shot("29-courtyard-light")
