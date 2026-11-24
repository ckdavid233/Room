extends RefCounted
## Compare successive display samples and spatial edge contrast at identical lighting.
var g
func sample() -> PackedFloat32Array:
	await RenderingServer.frame_post_draw
	var im:Image=g.get_viewport().get_texture().get_image()
	var pixels:=PackedFloat32Array()
	# A crop around the tile joints, paint and cabinet face, with real stationary edges.
	var pos:=Vector2i(im.get_width()*.31,im.get_height()*.29)
	for y in range(0,72,2):
		for x in range(0,256):
			pixels.append(im.get_pixel(pos.x+x,pos.y+y).get_luminance())
	return pixels
func noise(frames:int) -> Vector2:
	var last:=await sample()
	var change:=0.;var edge:=0.
	for f in frames:
		var current:=await sample()
		for i in range(1,current.size()):
			change+=pow(current[i]-last[i],2.)
			if i%256!=0:edge+=absf(current[i]-current[i-1])
		last=current
	return Vector2(sqrt(change/(frames*last.size())),edge/(frames*last.size()))
func run(t,g_) -> void:
	g=g_
	g.start_play();g.quiet_walk=true;g.hud.notice=""
	g.s.quality=3;g.configure_quality()
	g.budget.set_process(false)
	g.clockwork.data.speed=0;g.clockwork.set_minute(1150);g.apply_hour()
	g.clockwork.set_process(false);g.canopy.set_process(false)
	await t.face(Vector3(7.39,.01,-2.59),Vector3(6.87,1.35,-5.18))
	g.finish_resolve.enabled=false
	await t.settle(56)
	var native:=await noise(16)
	await t.shot("native-temporal")
	g.finish_resolve.invalidate();g.finish_resolve.enabled=true
	await t.settle(56)
	var filtered:=await noise(16)
	await t.shot("fine-temporal")
	print("QA RESOLVE rms_native=",native.x," rms_filtered=",filtered.x," local_gradient_native=",native.y," local_gradient_filtered=",filtered.y)
	t.check(filtered.x<native.x*.98,"temporal cleanup measurably reduces frame variation")
	t.check(filtered.y>native.y*.63,"texture and tile-edge contrast survives")
	# Continuously pan across a foreground edge, then stop at the same spot.
	for i in 45:
		g.yaw+=.006
		await g.get_tree().process_frame
	await t.settle(4);await t.shot("fine-pan")
	t.check(not g.finish_resolve.warned,"compute shaders and reprojection pipeline available")
	g.budget.set_process(true)
