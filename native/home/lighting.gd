extends Node3D
## Each practical has a luminous surface, a local light, a rocker and a saved level.
const CIRCUITS := {
	"Bedroom":["卧室顶灯",Vector3(.05,2.816,.15),Vector2(.38,.38),4.35,Color("#ffe6ba")],
	"Pendant":["岛台吊灯",Vector3(5.01,1.997,-3.20),Vector2(.35,.35),2.45,Color("#ffdfb1")],
	"Floor":["客厅落地灯",Vector3(4.10,1.318,2.68),Vector2(.38,.38),2.40,Color("#ffd8a6")],
	"Strip":["橱下工作灯",Vector3(4.34,1.754,-5.18),Vector2(1.80,.062),2.05,Color("#fff2e5")],
	"Vanity":["镜前灯",Vector3(1.91,2.095,-3.055),Vector2(.68,.075),2.80,Color("#ffead0")]
}
var home
var lamps:Dictionary={}
var level:Dictionary={}
var portal
var kitchen_portal
var bath_portal
var fridge_lamp:OmniLight3D
var media_lamp
var lounge_probe:=ReflectionProbe.new()
var bath_probe:=ReflectionProbe.new()
var dirty:=0.
func area(at:Vector3,size_:Vector2,colour:Color,toward:Vector3,reach:float) -> Light3D:
	var l:Light3D
	if ClassDB.class_exists("AreaLight3D"):
		l=ClassDB.instantiate("AreaLight3D")
		l.set("area_size",size_)
		l.set("area_range",reach)
		l.set("area_attenuation",1.25)
	else:
		var spot:=SpotLight3D.new()
		spot.spot_range=reach
		spot.spot_angle=77.
		l=spot
	add_child(l)
	l.position=at
	l.look_at(at+toward,Vector3.FORWARD if absf(toward.normalized().dot(Vector3.UP))>.995 else Vector3.UP)
	l.light_color=colour
	l.shadow_enabled=true
	l.shadow_bias=.018
	l.shadow_normal_bias=.46
	l.distance_fade_enabled=true
	l.distance_fade_begin=12.
	l.distance_fade_shadow=11.
	l.distance_fade_length=3.
	l.light_energy=0.
	return l

func setup(h) -> void:
	home=h
	for key in CIRCUITS:
		var spec:Array=CIRCUITS[key]
		var down:=Vector3.DOWN
		if key=="Vanity":down=Vector3(0,-.8,-.6)
		var lights:=[area(spec[1],spec[2],spec[4],down,7.)]
		if key=="Pendant":lights.append(area(Vector3(6.20,1.997,-3.20),spec[2],spec[4],down,6.))
		if key=="Strip":lights.append(area(Vector3(7.61,1.752,-5.18),Vector2(1.72,.062),spec[4],Vector3.DOWN,4.2))
		if key=="Floor":
			lights.append(area(Vector3(4.10,1.72,2.68),Vector2(.34,.34),Color("#ffe5bd"),Vector3.UP,4.0))
		lamps[key]=lights
		level[key]=float(home.d.circuits[key])
		apply(key)
	# Use the existing single large aperture pass; no second accent light.
	# Aim inward and across the rug/sofa at a shallow angle, rather than
	# washing the centre of the entire wing equally.
	var former:bool=preload("res://home/living_window_finish.gd").baseline()
	portal=area(Vector3(6.31,1.68,3.105),Vector2(4.19,1.77),Color.WHITE,Vector3(0,-.13,-1) if former else Vector3(-.30,-.23,-1),10. if former else 7.0)
	var original_kitchen:bool=preload("res://interior_finish.gd").material_baseline()
	kitchen_portal=area(Vector3(5.99,1.96,-5.485),Vector2(1.18,1.21),Color.WHITE,Vector3(0,-.12,1) if original_kitchen else Vector3(-.17,-.32,1),6. if original_kitchen else 5.55)
	if not original_kitchen:
		# Window spill now meets the counter / island instead of the back of
		# the room. Keep the under-cabinet practical and one aperture pass.
		kitchen_portal.light_specular=.25
	bath_portal=area(Vector3(.51,2.18,-4.53),Vector2(1.22,.84),Color.WHITE,Vector3(1,-.18,0),4.7)
	fridge_lamp=OmniLight3D.new()
	add_child(fridge_lamp)
	fridge_lamp.position=Vector3(9.00,2.13,-4.96)
	fridge_lamp.light_color=Color("#e2f1ff")
	fridge_lamp.omni_range=2.7
	fridge_lamp.light_size=.065
	fridge_lamp.shadow_enabled=true
	media_lamp=area(Vector3(9.34,1.43,1.13),Vector2(1.60,.86),Color("#bddbe3"),Vector3.LEFT,3.6)
	setup_probe(lounge_probe,Vector3(6.42,1.5,-1.2),Vector3(6.20,3.0,8.69))
	setup_probe(bath_probe,Vector3(1.84,1.5,-4.23),Vector3(2.73,3.0,2.64))
	sample_day()
func setup_probe(p:ReflectionProbe,at:Vector3,sz:Vector3) -> void:
	p.size=sz
	p.box_projection=true
	p.enable_shadows=true
	p.interior=true
	p.intensity=.76
	p.ambient_mode=ReflectionProbe.AMBIENT_DISABLED
	p.cull_mask&=~(1<<7)
	p.position=at
	add_child(p)
func sample_day() -> void:
	if not portal or not home.room.clockwork.solar.sky:return
	var solar=home.room.clockwork.solar
	var rain:float=.62 if home.room.s.weather else 1.
	var brightness:float=solar.value(solar.FILL)*rain
	for l:Light3D in [portal,bath_portal,kitchen_portal]:
		# The direct sun retains the warm cast; these apertures represent cooler sky bounce.
		var base:Color=solar.shade(solar.PORTAL)
		l.light_color=base.lerp(Color("#e1eeff"),.30 if l==portal else .38)
		l.light_energy=brightness*(.54 if l==portal else .45)
func apply(key:String) -> void:
	var fraction:float=level[key]/3.
	var spec:Array=CIRCUITS[key]
	var ls:Array=lamps[key]
	for i in ls.size():
		var lamp:Light3D=ls[i]
		lamp.visible=fraction>.001
		lamp.light_energy=fraction*float(spec[3])*(.39 if key=="Floor" and i==1 else 1.)
	var m:StandardMaterial3D=home.finishes.materials.get("Lit"+key)
	if m:
		m.emission=spec[4]
		m.emission_energy_multiplier=fraction*3.2
	if key=="Floor":
		var shade:StandardMaterial3D=home.finishes.materials.get("FloorShade")
		if shade:shade.emission_energy_multiplier=fraction*.48
	var rocker:Node3D=home.item("Rocker"+key)
	if rocker:
		if key=="Strip":rocker.rotation.x=lerpf(-.16,.16,fraction)
		else:rocker.rotation.z=lerpf(-.16,.16,fraction)
func change(key:String,dim:bool) -> void:
	home.room.finish_resolve.invalidate()
	var now:int=home.d.circuits[key]
	if dim:
		home.d.circuits[key]=now%3+1
		home.d.levels[key]=home.d.circuits[key]
	else:
		home.d.circuits[key]=0 if now>0 else int(home.d.levels.get(key,3))
	home.room.sfx("switch",home.item("Rocker"+key).global_position,-13)
	dirty=.50
	home.room.reflection_due=.51
	home.room.save_game()
func tick(dt:float) -> void:
	for key in CIRCUITS:
		var dest:=float(home.d.circuits[key])
		if not is_equal_approx(level[key],dest):
			level[key]=move_toward(level[key],dest,dt*16.)
			apply(key)
	if dirty>0:
		dirty-=dt
		if dirty<=0.:
			for p in [lounge_probe,bath_probe]:
				p.origin_offset.x=.002 if p.origin_offset.x<=0. else -.002
func appliance(fridge:float,channel:int) -> void:
	fridge_lamp.visible=fridge>.01
	fridge_lamp.light_energy=1.05*fridge
	media_lamp.visible=channel>0
	media_lamp.light_energy=.62 if channel>0 else 0.
	media_lamp.light_color=[Color.WHITE,Color("#d0e8ec"),Color("#ecd2ae")][channel]
	var m:StandardMaterial3D=home.finishes.materials.get("LitFridge")
	if m:m.emission_energy_multiplier=fridge*2.8
