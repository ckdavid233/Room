extends Node3D
## Deterministic shader streams share the same anchors and time of impact with their droplets.
const HEAD:=Vector3(.867,2.127,-5.11)
const STONE_SURFACE:=.048
const FALL_COUNT:=138
const SPLASH_COUNT:=58
var emitting:=false:
	set(enabled):
		if enabled==emitting:return
		emitting=enabled
		visible=enabled
		if ramp:ramp.kill()
		if enabled and material:
			_start()
var water:MultiMeshInstance3D
var material:ShaderMaterial
var ramp:Tween

func _ready() -> void:
	position=HEAD
	var rng:=RandomNumberGenerator.new()
	rng.seed=46083
	material=ShaderMaterial.new()
	material.shader=preload("res://home/shower_motion.gdshader")
	material.set_shader_parameter("height",HEAD.y-STONE_SURFACE)
	water=MultiMeshInstance3D.new()
	var instances:=MultiMesh.new()
	instances.transform_format=MultiMesh.TRANSFORM_3D
	instances.use_custom_data=true
	instances.mesh=QuadMesh.new()
	instances.custom_aabb=AABB(Vector3(-.43,STONE_SURFACE-HEAD.y-.05,-.43),Vector3(.86,HEAD.y-STONE_SURFACE+.11,.86))
	instances.instance_count=FALL_COUNT+2*SPLASH_COUNT
	var nozzles:=PackedColorArray()
	for i in FALL_COUNT:
		var a:=TAU*float(i)*.381966
		var r:=sqrt((float(i)+.5)/float(FALL_COUNT))
		nozzles.append(Color(cos(a)*r,sin(a)*r,rng.randf(),0.))
	for i in instances.instance_count:
		var kind:=0 if i<FALL_COUNT else (1 if i<FALL_COUNT+SPLASH_COUNT else 2)
		var seed:Color=nozzles[i if kind==0 else ((i-FALL_COUNT)%SPLASH_COUNT)*2]
		seed.a=float(kind)
		instances.set_instance_transform(i,Transform3D.IDENTITY)
		instances.set_instance_custom_data(i,seed)
	water.multimesh=instances
	water.extra_cull_margin=.04
	water.material_override=material
	water.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	add_child(water)
	visible=emitting
	if emitting:_start()

func _start() -> void:
	material.set_shader_parameter("elapsed",0.)
	ramp=create_tween()
	ramp.tween_method(func(t:float):material.set_shader_parameter("elapsed",t),0.,1.1,1.1)
