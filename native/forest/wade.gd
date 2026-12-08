extends Node3D
## All contacts are derived from the playable forest mesh coordinates and actual player height.
## Bounded instanced marks are local visit state; clothes dry on the player after leaving.
const MARK_SHADER=preload("res://forest/wade_marks.gdshader")
const FOREST_FLOOR_MASK=1
const PRINTS=28
const RINGS=12
const DROPS=48
var room
var forest:Node3D
var visuals:Node3D
var pools:Array[MultiMesh]=[]
var prints:Array[Dictionary]=[]
var rings:Array[Dictionary]=[]
var drops:Array[Dictionary]=[]
var voices:Array[AudioStreamPlayer3D]=[]
var wet_audio:Array[AudioStreamWAV]=[]
var rng:=RandomNumberGenerator.new()
var elapsed:=0.
var moisture:=0.
var soaked_height:=0.
var water_depth:=0.
var sole:=0.
var boot_water:=0.
var step_count:=0
var wade_count:=0
var print_count:=0
var was_wet:=false
var ripple_uniforms:=PackedVector4Array([Vector4.ZERO,Vector4.ZERO,Vector4.ZERO,Vector4.ZERO])
var had_shader_contacts:=false

func setup(game) -> void:
	room=game
	rng.seed=37896

func attach(scene:Node3D) -> void:
	detach()
	forest=scene
	visuals=Node3D.new()
	visuals.name="LocalWaterContacts"
	forest.add_child(visuals)
	for i in 3:
		var cap:int=[PRINTS,RINGS,DROPS][i]
		var q:=QuadMesh.new()
		q.size=Vector2.ONE
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_custom_data=true
		mm.mesh=q
		mm.instance_count=cap
		mm.visible_instance_count=0
		mm.custom_aabb=AABB(Vector3(-12.,-1.,-12.),Vector3(24.,5.,25.))
		var batch:=MultiMeshInstance3D.new()
		batch.multimesh=mm
		batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var material:=ShaderMaterial.new()
		material.shader=MARK_SHADER
		material.set_shader_parameter("effect",i)
		material.render_priority=2+i
		batch.material_override=material
		visuals.add_child(batch)
		pools.append(mm)
	if wet_audio.is_empty():
		for i in 3:wet_audio.append(make_step_sound(i))
	for i in 4:
		var player:=AudioStreamPlayer3D.new()
		player.bus="Room"
		player.unit_size=1.35
		player.max_distance=15.
		visuals.add_child(player)
		voices.append(player)

func detach() -> void:
	forest=null
	if is_instance_valid(visuals):visuals.queue_free()
	visuals=null
	pools.clear()
	voices.clear()
	prints.clear()
	rings.clear()
	drops.clear()
	water_depth=0.
	was_wet=false
	had_shader_contacts=false

func water_height(at:Vector3) -> float:
	if not is_instance_valid(forest):return -100.
	var p:Vector3=forest.to_local(at)
	if p.z< -8.83 or p.z>12.42:return -100.
	var u:float=(p.x-float(forest.channel(p.z)))/(float(forest.half_channel(p.z))*2.06)+.5
	if u<.015 or u>.985:return -100.
	var local_y:=.113+.010*sin(p.z*.7+u*7.)
	if local_y-float(forest.terrain_y(p.x,p.z))<.016:return -100.
	return forest.global_position.y+local_y

func _physics_process(dt:float) -> void:
	if not is_instance_valid(room) or not room.ready_for_play or not is_instance_valid(room.player):return
	elapsed+=dt
	var feet:Vector3=room.player.global_position
	sole=feet.y
	water_depth=0.
	if is_instance_valid(forest) and not room.in_transition:
		var surface:=water_height(feet)
		if room.player.is_on_floor():
			water_depth=clampf(surface-feet.y,0.,.62)
		if water_depth>.024:
			moisture=move_toward(moisture,maxf(moisture,smoothstep(.011,.145,water_depth)*.48+.52),dt*2.8)
			soaked_height=maxf(soaked_height,water_depth+.045)
			boot_water=maxf(boot_water,smoothstep(.013,.12,water_depth)*.65+.35)
			if not was_wet:add_ripple(Vector3(feet.x,surface,feet.z),.45)
			was_wet=true
		elif water_depth<.011:was_wet=false
	if water_depth<=.024:
		moisture=move_toward(moisture,0.,dt/62.)
		boot_water=move_toward(boot_water,0.,dt/23.)
		if moisture<.004:soaked_height=0.
	if not pools.is_empty():update_visuals()

func add_ripple(at:Vector3,intensity:float) -> void:
	remember(rings,{"at":forest.to_local(at),"born":elapsed,"strength":intensity,"seed":rng.randf()*6.28},RINGS)

func remember(records:Array[Dictionary],record:Dictionary,limit:int) -> void:
	if records.size()>=limit:records.pop_front()
	records.append(record)

func step(at:Vector3, heading:Vector3, speed:float, right:bool) -> bool:
	if not is_instance_valid(forest) or room.in_transition:return false
	step_count+=1
	var solid:=ground_at(at)
	var y:float=float(solid.position.y) if not solid.is_empty() else room.player.global_position.y
	var surface:=water_height(at)
	var depth:=maxf(0.,surface-y)
	if depth>.026:
		wade_count+=1
		var water_point:=Vector3(at.x,surface,at.z)
		var power:=clampf(.27+depth*2.5+speed*.13,.40,1.)
		add_ripple(water_point,power)
		var side:=heading.cross(Vector3.UP)
		var start:Vector3=forest.to_local(water_point)
		for n in range(4+roundi(power*6.)):
			var az:=rng.randf_range(-PI,PI)
			var spread:=heading*cos(az)+side*sin(az)
			var motion:=spread*rng.randf_range(.22,1.26)*power+heading*.29
			motion.y=rng.randf_range(.71,1.91)*sqrt(power)
			remember(drops,{"at":start+spread*rng.randf_range(.012,.08),"born":elapsed,
				"v":motion,"power":power,"size":rng.randf_range(.014,.035)},DROPS)
		var voice:=voices[step_count%voices.size()]
		voice.stream=wet_audio[step_count%wet_audio.size()]
		voice.position=start
		voice.pitch_scale=1.07-depth*.43+rng.randf_range(-.07,.07)
		voice.volume_db=lerpf(-17.,-8.,power)
		voice.play()
		return true
	if boot_water>.09 and not solid.is_empty() and solid.normal.y>.62 and surface<y+.012:
		print_count+=1
		var wood:=absf(y-.48)<.15 and absf(forest.to_local(solid.position).z-1.8)<.76
		var center:Vector3=solid.position
		var normal:Vector3=solid.normal
		var forward:=(heading-normal*heading.dot(normal)).normalized()
		if forward.length_squared()<.5:forward=Vector3.FORWARD
		var x:=forward.cross(normal).normalized()
		var geometry:=Basis(x*.112,forward*.267,normal)
		var point:Vector3=forest.to_local(center+normal*.009)
		remember(prints,{"at":point,"basis":geometry,"born":elapsed,"side":float(right),
			"power":clampf(.30+boot_water*.56,.30,.84),"wood":float(wood)},PRINTS)
		boot_water=maxf(boot_water-.095,0.)
	return false

func ground_at(at:Vector3) -> Dictionary:
	var query:=PhysicsRayQueryParameters3D.create(at+Vector3.UP*.34,at-Vector3.UP*.43,FOREST_FLOOR_MASK,[room.player.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query)

func update_visuals() -> void:
	while not prints.is_empty() and elapsed-prints[0].born>22.:prints.pop_front()
	while not rings.is_empty() and elapsed-rings[0].born>1.06:rings.pop_front()
	while not drops.is_empty() and elapsed-drops[0].born>.47:drops.pop_front()
	for m in 3:pools[m].visible_instance_count=0
	for i in prints.size():
		var e:Dictionary=prints[i]
		pools[0].set_instance_transform(i,Transform3D(e.basis,e.at))
		pools[0].set_instance_custom_data(i,Color(e.power*(1.-smoothstep(5.,22.,elapsed-e.born)),e.side,e.wood,1.))
	pools[0].visible_instance_count=prints.size()
	if had_shader_contacts or not rings.is_empty():
		for i in 4:
			var index:=rings.size()-1-i
			if index<0:
				ripple_uniforms[i]=Vector4.ZERO
			else:
				var ring:Dictionary=rings[index]
				var p:Vector3=ring.at
				ripple_uniforms[i]=Vector4(p.x,p.z,elapsed-float(ring.born),float(ring.strength))
		var material:ShaderMaterial=forest.water
		material.set_shader_parameter("boot_contacts",ripple_uniforms)
		had_shader_contacts=not rings.is_empty()
	var count:=0
	for e in rings:
		var age:=elapsed-float(e.born)
		var radius:=lerpf(.10,.63,sqrt(age/1.06))*lerpf(.68,1.,float(e.strength))
		var point:Vector3=e.at+Vector3(0,.019,age*.25)
		var scale_:=Basis(Vector3.RIGHT*radius*2.,Vector3.FORWARD*radius*2.15,Vector3.UP)
		pools[1].set_instance_transform(count,Transform3D(scale_,point))
		pools[1].set_instance_custom_data(count,Color(e.strength*(1.-smoothstep(.21,1.06,age)),age,e.seed,1.))
		count+=1
	pools[1].visible_instance_count=count
	count=0
	for e in drops:
		var age:=elapsed-float(e.born)
		var at:Vector3=e.at+e.v*age+Vector3.DOWN*4.905*age*age
		if at.y<float(e.at.y)+.011:continue
		var size_:float=e.size*(1.-.31*age/.47)
		var look:Vector3=(room.camera.global_position-forest.to_global(at)).normalized()
		var right:=Vector3.UP.cross(look).normalized()
		if right.length_squared()<.5:right=Vector3.RIGHT
		var up:=look.cross(right)
		pools[2].set_instance_transform(count,Transform3D(Basis(right*size_,up*size_*1.50,look),at))
		pools[2].set_instance_custom_data(count,Color(e.power*(1.-smoothstep(.13,.47,age)),0.,0.,1.))
		count+=1
	pools[2].visible_instance_count=count

func make_step_sound(seed_:int) -> AudioStreamWAV:
	# Original molded water flutter: rounded main splash plus seed-specific delayed beads.
	var s:=AudioStreamWAV.new()
	s.format=AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate=22050
	var bytes:=PackedByteArray()
	bytes.resize(10840)
	var random:=RandomNumberGenerator.new()
	random.seed=19381+seed_*317
	var slow:=0.
	var fast:=0.
	for i in 5420:
		var t:=float(i)/22050.
		var noise:=random.randf_range(-1.,1.)
		fast=lerpf(fast,noise,.41)
		slow=lerpf(slow,noise,.066)
		var splash:=(fast-slow)*.50*exp(-t*24.)+slow*.37*exp(-t*18.)
		var glup:=sin(TAU*(202.*t-197.*t*t)+seed_*.5)*.095*exp(-t*38.)
		var bead:=0.
		for j in 3:
			var at:=t-(.035+.032*j+.007*seed_)
			if at>0.:bead+=sin(TAU*(735.+129.*j+37.*seed_)*at)*exp(-at*74.)*minf(at*470.,1.)*.032
		var gain:=smoothstep(0.,.008,t)*(1.-smoothstep(.19,.245,t))
		bytes.encode_s16(i*2,roundi(clampf((splash+glup+bead)*gain,-1.,1.)*32766.))
	s.data=bytes
	return s
