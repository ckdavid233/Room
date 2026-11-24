extends Node3D
## Both curtain runners use the same measured position as their linen edge.
var room
var fraction:=PackedFloat32Array([0,0])
var target:=PackedFloat32Array([0,0])
var speed:=PackedFloat32Array([0,0])
var grips:Array[StaticBody3D]=[]
var rings:Array[MultiMesh]=[]
var grabbed:=-1
var travel:=0.
var sleeping:=true
var refresh:=0.

func setup(game) -> void:
	room=game
	var brass:StandardMaterial3D=room.props.material("a18a5e",.37,.72)
	var tape:StandardMaterial3D=room.props.material("b0a183",.88)
	var ring:=TorusMesh.new()
	ring.inner_radius=.014
	ring.outer_radius=.019
	ring.rings=18
	ring.ring_segments=6
	var hand_ring:=TorusMesh.new()
	hand_ring.inner_radius=.024
	hand_ring.outer_radius=.030
	hand_ring.rings=28
	hand_ring.ring_segments=8
	var stored:Array=room.s.drapes
	for i in 2:
		var runner:=MultiMesh.new()
		runner.transform_format=MultiMesh.TRANSFORM_3D
		runner.mesh=ring
		runner.instance_count=9
		var rail:=MultiMeshInstance3D.new()
		rail.multimesh=runner
		rail.material_override=brass
		add_child(rail)
		rings.append(runner)
		var body:=StaticBody3D.new()
		body.set_meta("action","curtain")
		body.set_meta("panel",i)
		add_child(body)
		grips.append(body)
		var loop:MeshInstance3D=room.props.visual(body,hand_ring,brass,Vector3(.008,-.032,0))
		loop.rotation.z=PI*.5
		loop.scale=Vector3(1.28,.92,.83)
		room.props.visual(body,room.props.box_model(Vector3(.010,.088,.023)),tape,Vector3(-.001,.021,0))
		room.props.visual(body,room.props.box_model(Vector3(.016,.018,.027)),brass,Vector3(.001,.056,0))
		var shape:=BoxShape3D.new()
		shape.size=Vector3(.125,.266,.158)
		room.props.collision(body,shape,Vector3.ZERO)
		var value:=0.
		if i<stored.size() and (stored[i] is float or stored[i] is int):value=clampf(float(stored[i]),0.,1.)
		fraction[i]=value
		target[i]=value
		display(i)
	set_physics_process(false)

func display(i:int) -> void:
	var f:=fraction[i]
	room.finish.draw_curtain(i,f)
	var u:=.978 if i==0 else .022
	var pt:Vector3=room.finish.curtain_sample(i,u,.515,f)
	grips[i].position=pt+Vector3(.043,-.012,0)
	for k in 9:
		var top:Vector3=room.finish.curtain_sample(i,(float(k)+.2)/8.4,1.,f)
		rings[i].set_instance_transform(k,Transform3D(Basis(Vector3.RIGHT,PI/2.),Vector3(-2.946,2.742,top.z)))

func settle(i:int,value:float) -> void:
	target[i]=clampf(value,0.,1.)
	sleeping=false
	set_physics_process(true)

func toggle(i:int) -> void:
	settle(i,1. if target[i]<.5 else 0.)
	room.hands.touch(grips[i].global_position,"dial",.52)
	room.sfx("curtain",grips[i].global_position,-11.)
	room.s.drapes=[target[0],target[1]]
	room.save_game()

func begin() -> bool:
	if room.action_id!="curtain" or room.props.held:return false
	grabbed=int(room.action_body.get_meta("panel"))
	travel=0.
	settle(grabbed,fraction[grabbed])
	return true

func release() -> void:
	if grabbed<0:return
	var i:=grabbed
	grabbed=-1
	if travel>.002:
		settle(i,target[i]+clampf(speed[i]*.041,-.055,.055))
	room.s.drapes=[target[0],target[1]]
	room.save_game()

func input(event:InputEvent) -> bool:
	if grabbed>=0 and event is InputEventMouseMotion:
		var line:=Vector3.BACK if grabbed==0 else Vector3.FORWARD
		var alignment:float=line.dot(room.camera.global_basis.x)
		var scale_:float=alignment if absf(alignment)>.25 else signf(-line.dot(room.camera.global_basis.z))*.42
		var amount:float=event.relative.x*scale_*.0038-event.relative.y*line.dot(-room.camera.global_basis.z)*.0027
		settle(grabbed,target[grabbed]+amount)
		if travel<.002 and absf(amount)>.002:room.sfx("curtain",grips[grabbed].global_position,-13.)
		travel+=absf(amount)
		return true
	var button:bool=event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT
	var hold_key:bool=event is InputEventKey and event.physical_keycode==KEY_G and not event.echo
	if button or hold_key:
		if event.pressed:return begin()
		if grabbed>=0:
			release()
			return true
	return false

func absorption() -> float:
	return (fraction[0]+fraction[1])*.5

func _physics_process(delta:float) -> void:
	var moving:=false
	for i in 2:
		var distance:=target[i]-fraction[i]
		if absf(distance)<.0006 and absf(speed[i])<.006:
			if fraction[i]!=target[i]:
				fraction[i]=target[i]
				display(i)
			speed[i]=0.
			continue
		var dt:=minf(delta,.033)
		speed[i]+=(94.*distance-17.*speed[i])*dt
		fraction[i]=clampf(fraction[i]+speed[i]*dt,0.,1.)
		display(i)
		moving=true
	refresh+=delta
	if refresh>.060 or not moving:
		refresh=0
		room.update_fills()
		room.refresh_audio()
	if not moving:
		if grabbed<0:
			sleeping=true
			room.reflection_due=.32
			set_physics_process(false)
