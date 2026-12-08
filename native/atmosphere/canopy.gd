extends Node3D
var room
var courtyard: Node3D
var branches:Array[Node3D]=[]
var blades:Array[MeshInstance3D]=[]
var clock:=0.
var elapsed:=0.
var daylight:=1.
var shade:=1.

func setup(game) -> void:
	room=game
	courtyard=preload("res://atmosphere/exterior.gd").new()
	add_child(courtyard)
	courtyard.setup()
	var crown:=preload("res://atmosphere/birch.glb").instantiate()
	add_child(crown)
	for prefix in ["EastBirch","HighBirch"]:
		var stem:Node3D=crown.find_child(prefix+"Wood",true,false)
		var foliage:MeshInstance3D=crown.find_child(prefix+"Blades",true,false)
		branches.append(stem)
		blades.append(foliage)
		var material:StandardMaterial3D=foliage.get_active_material(0).duplicate()
		material.cull_mode=BaseMaterial3D.CULL_DISABLED
		material.backlight_enabled=true
		material.backlight=Color("#43512a")
		material.roughness=.70
		foliage.material_override=material
		foliage.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	clock=37.+float(room.s.day)*9.56

func _process(delta:float) -> void:
	if not room or not room.ready_for_play or room.saving_photo:return
	if room.mode in ["computer","album","harbour_ticket"]:return
	clock+=delta
	elapsed+=delta
	var cadence:=.11 if room.quality_in_use==0 else .074
	if elapsed<cadence:return
	elapsed=0.
	var wet:float=room.air.rainfall
	var gust:float=(.59+.25*sin(clock*.77)+.16*sin(clock*.27))*lerpf(.63,1.48,wet)
	for i in branches.size():
		var phase:=i*1.61
		branches[i].rotation=Vector3(.011*gust*sin(clock*1.56+phase),.009*gust*cos(clock*.97+phase),.017*gust*sin(clock*1.17+phase))
		blades[i].set_blend_shape_value(0,.49+.44*gust*sin(clock*3.2+phase))
	var cloud:=smoothstep(.16,.86,.55*sin(clock*.054)+.45*sin(clock*.091+.90))
	shade=1.-cloud*lerpf(.15,.055,wet)
	if not room.atelier.session_lit:room.sun.light_energy=daylight*shade
	courtyard.sync_light((.045 if room.s.hour==3 else clampf(.55+.26*daylight, .55, 1.))*lerpf(1.,.78,wet))
