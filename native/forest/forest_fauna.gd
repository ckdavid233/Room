extends Node3D
## A single non-colliding bullfrog at a shaded east-bank eddy.
## Asset and dedication: forest_fauna.SOURCES.txt.
const MODEL:="res://forest/forest_fauna_frog.glb"
const Z:=3.20
const REST:=0
const ALERT:=1
const HOP:=2
const WAIT:=3
const HIDDEN:=4
var bank
var frog:Node3D
var location:=Vector3.ZERO
var trip:Array[Vector3]=[]
var state:=REST
var elapsed:=0.
var step:=0.
var index:=0

func attach(forest:Node3D) -> void:
	bank=forest
	forest.add_child(self)
	name="CreekBankFrog"
	var packed:=load(MODEL) as PackedScene if ResourceLoader.exists(MODEL) else null
	if not packed:
		queue_free()
		return
	frog=packed.instantiate() as Node3D
	if not frog:
		queue_free()
		return
	add_child(frog)
	frog.scale=Vector3.ONE*.088
	frog.position.y=.054
	for mesh:MeshInstance3D in frog.find_children("*","MeshInstance3D",true,false):
		mesh.visibility_range_end=8.0
		mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		var skin:=mesh.get_active_material(0) as StandardMaterial3D
		if skin:
			var matte:StandardMaterial3D=skin.duplicate()
			matte.metallic=0.
			matte.roughness=.82
			mesh.material_override=matte
	var edge:float=bank.channel(Z)+bank.half_channel(Z)
	location=grounded(edge+.51,Z)
	trip.assign([location,grounded(edge+.34,Z+.47),grounded(edge+.05,Z+.96)])
	reset_pose()

func grounded(x:float,z:float) -> Vector3:
	return Vector3(x,maxf(.055,float(bank.terrain_y(x,z)))+.012,z)

func reset_pose() -> void:
	position=location
	rotation=Vector3(0.,1.42,0.)
	state=REST
	elapsed=0.
	index=0
	show()

func _process(dt:float) -> void:
	var camera:=get_viewport().get_camera_3d()
	if not camera or not is_instance_valid(frog):return
	advance(dt,Vector2(camera.global_position.x,camera.global_position.z).distance_to(Vector2(global_position.x,global_position.z)))

func advance(dt:float,range_:float) -> void:
	if not is_instance_valid(frog):return
	elapsed+=minf(.10,dt)
	match state:
		REST:
			if range_>5.0:return
			frog.scale.y=.088*(1.+.016*sin(elapsed*2.4))
			if range_<1.38:
				elapsed=0.
				state=ALERT
		ALERT:
			if elapsed>=.27:begin_hop()
		HOP:
			step=clampf(elapsed/(.38 if index==0 else .35),0.,1.)
			var eased:=smoothstep(0.,1.,step)
			position=trip[index].lerp(trip[index+1],eased)+Vector3.UP*sin(step*PI)*(.104 if index==0 else .074)
			rotation.x=-.15*sin(step*TAU)
			frog.scale.y=.088*(1.-.10*sin(step*PI))
			if step>=1.:
				index+=1
				elapsed=0.
				state=WAIT if index==1 else HIDDEN
				if index==2:hide()
		WAIT:
			if elapsed>=.39:begin_hop()
		HIDDEN:
			if elapsed>=15. and range_>=6.:reset_pose()

func begin_hop() -> void:
	var direction:=trip[index+1]-trip[index]
	rotation.y=atan2(direction.x,direction.z)
	elapsed=0.
	state=HOP
