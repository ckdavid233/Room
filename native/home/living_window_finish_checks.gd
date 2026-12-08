extends RefCounted
const EYE:=Vector3(7.92,.010,-.26)
const TARGET:=Vector3(5.48,.88,2.20)
const DETAIL_EYE:=Vector3(7.72,.010,1.65)
const DETAIL_TARGET:=Vector3(6.55,.20,1.45)

func set_clock(g,minute:float) -> void:
	g.clockwork.set_minute(minute)
	g.apply_hour()

func spikes(g) -> int:
	await RenderingServer.frame_post_draw
	var im:Image=g.get_viewport().get_texture().get_image()
	var w:=im.get_width()
	var h:=im.get_height()
	var total:=0
	for y in range(roundi(h*.59),roundi(h*.86),2):
		for x in range(roundi(w*.18),roundi(w*.81),2):
			var mid:=im.get_pixel(x,y).get_luminance()
			if mid<.48:continue
			var neighbors:float=(im.get_pixel(x-3,y).get_luminance()+im.get_pixel(x+3,y).get_luminance()+im.get_pixel(x,y-3).get_luminance()+im.get_pixel(x,y+3).get_luminance())*.25
			if mid-neighbors>.31:total+=1
	return total

func run(t,g) -> void:
	g.start_play()
	var house=g.home
	var finish=house.household.lounge_finish
	var baseline:bool=finish.baseline()
	var tag:="before" if baseline else "after"
	g.quiet_walk=true
	g.clockwork.set_process(false)
	g.s.weather=0
	set_clock(g,946.)
	var old:=bool(house.d.settee)
	if baseline:
		t.check(finish.hems==null and finish.floor_finish==null,"baseline has no added lounge finish or hem mesh")
	else:
		var stock:StandardMaterial3D=house.finishes.materials.get("Oak")
		t.check(finish.floor_finish!=null and finish.floor_finish!=stock and finish.floor_finish.albedo_texture==stock.albedo_texture and finish.floor_finish.ao_texture==stock.ao_texture,"lounge floor clone retains the original scan and contact AO")
		t.check(finish.floor_finish.roughness_texture==finish.MATTE and finish.floor_finish.normal_scale<stock.normal_scale and finish.floor_finish.metallic_specular<stock.metallic_specular,"local floor calibrates roughness and reduces grazing normal and specular spikes")
		t.check(finish.hems!=null and finish.hems.mesh.get_surface_count()==1 and finish.textile_count>=3 and finish.timber_finish and finish.stone_finish,"single bound wool detail and separate textile, walnut and stone finish")
		t.check(finish.leather_finish!=null and finish.leather_finish.metallic==0. and finish.leather_finish.roughness>.7 and finish.leather_finish.albedo_texture!=null,"settee uses calibrated satin leather and keeps its scan colour")
	t.check(house.household.sofa.visible==old and house.sofa_base.get_child(0).shape.size.z>2.1,"existing couch style and its collider remain authoritative")
	t.check(house.lighting.portal.shadow_enabled and house.lighting.portal.position.is_equal_approx(Vector3(6.31,1.68,3.105)),"existing single south aperture still provides shadowed window light")
	await t.face(EYE,TARGET)
	g.hud.notice=""
	await t.settle(25)
	print("QA LOUNGE ",tag," hero bright isolated hits=",await spikes(g)," quality=",g.quality_in_use)
	await t.shot("lounge-window-"+tag+"-afternoon")
	await t.measure_frames("lounge_window_"+tag)
	await t.face(DETAIL_EYE,DETAIL_TARGET)
	g.hud.notice=""
	await t.settle(22)
	print("QA LOUNGE ",tag," floor-detail bright isolated hits=",await spikes(g))
	await t.shot("lounge-window-"+tag+"-floor-detail")
	set_clock(g,1104.)
	await t.face(EYE,TARGET)
	await t.settle(22)
	await t.shot("lounge-window-"+tag+"-dusk")
