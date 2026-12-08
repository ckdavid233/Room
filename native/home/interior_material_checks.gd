extends RefCounted
const BED_EYE:=Vector3(2.22,.010,.72)
const BED_LOOK:=Vector3(-1.72,.76,-.60)
const KITCHEN_EYE:=Vector3(7.87,.010,-1.97)
const KITCHEN_LOOK:=Vector3(5.60,1.02,-4.36)

func visit(t,g,at:Vector3,aim:Vector3,file:String) -> void:
	await t.face(at,aim)
	g.hud.notice=""
	await t.settle(28)
	await t.shot(file)

func run(t,g) -> void:
	g.start_play()
	var base:bool=g.finish.material_baseline()
	var tag:="before" if base else "after"
	var floor_:StandardMaterial3D=g.finish.bedroom_oak
	var house=g.home
	var tile:StandardMaterial3D=house.finishes.materials.Terrazzo
	var light:Light3D=house.lighting.kitchen_portal
	g.quiet_walk=true
	g.clockwork.set_process(false)
	g.s.weather=0
	g.clockwork.set_minute(946.)
	g.apply_hour()
	t.check(floor_ and floor_.ao_enabled and floor_.ao_on_uv2 and floor_.ao_texture and floor_.albedo_texture,"bedroom preserves plank scan and separate room-space contact AO")
	t.check(light.shadow_enabled and light.position.distance_to(Vector3(5.99,1.96,-5.485))<.002,"still uses the existing shadowed kitchen window aperture, no new light")
	if base:
		t.check(house.finishes.kitchen_overrides==0 and floor_.normal_scale>.40,"same-scene A/B baseline has no indoor material pass")
	else:
		var k:Dictionary=house.finishes.kitchen_finishes
		var matte:StandardMaterial3D=k.get("Terrazzo")
		t.check(floor_.roughness_texture.resource_path.ends_with("bedroom-oak-matte.png") and floor_.normal_scale<.28 and g.finish.walnut.clearcoat<.08,"bedroom uses separate satin oak and subdued walnut rather than lacquer glare")
		t.check(matte and matte.albedo_texture==tile.albedo_texture and matte.ao_texture==tile.ao_texture and matte!=tile and matte.normal_scale<tile.normal_scale,"kitchen floor retains aggregate and baked contact while changing local surface response")
		t.check(house.finishes.kitchen_overrides>=10 and k.has("Marble") and k.has("Glaze0") and k.has("QuarterOak") and k.has("Brushed"),"kitchen locally separates honed stone, glazed backsplash, wood and sink")
		t.check(-light.global_basis.z.y<-.23,"existing aperture angles down toward counter and island")
	await visit(t,g,BED_EYE,BED_LOOK,"indoor-"+tag+"-bedroom-afternoon")
	await visit(t,g,KITCHEN_EYE,KITCHEN_LOOK,"indoor-"+tag+"-kitchen-afternoon")
	await t.measure_frames("indoor_kitchen_"+tag)
	g.clockwork.set_minute(1104.)
	g.apply_hour()
	await visit(t,g,BED_EYE,BED_LOOK,"indoor-"+tag+"-bedroom-dusk")
	await visit(t,g,KITCHEN_EYE,KITCHEN_LOOK,"indoor-"+tag+"-kitchen-dusk")
