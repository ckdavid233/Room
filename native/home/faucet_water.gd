extends Node3D
## The stream, impact film and droplets are local and only drawn when the tap is on.
const OUTLET:=Vector3(6.045,1.128,-5.239)
const SINK_Y:=.736
const PLATE_Y:=.755
const SIDES:=12
const SECTIONS:=13
const DROPS:=14
var stream:MeshInstance3D
var impact:MeshInstance3D
var column:ShaderMaterial
var fill:Tween
var running:=false

func set_running(active:bool,on_plate:bool) -> void:
	if not active:
		if fill:fill.kill();fill=null
		running=false
		hide()
		return
	if not stream:_build()
	var bottom:=PLATE_Y if on_plate else SINK_Y
	stream.scale.y=OUTLET.y-bottom
	impact.position.y=bottom+.001
	impact.scale=Vector3(.73,1.,.73) if on_plate else Vector3.ONE
	if running:return
	running=true
	show()
	impact.hide()
	column.set_shader_parameter("progress",0.)
	fill=create_tween()
	fill.tween_method(_set_progress,0.,1.,.24)
	fill.tween_callback(impact.show)

func _set_progress(value:float) -> void:
	column.set_shader_parameter("progress",value)

func _vertex(s:SurfaceTool,row:int,side:int) -> void:
	var u:=float(side)/SIDES
	var v:=float(row)/SECTIONS
	var a:=TAU*u
	var normal:=Vector3(cos(a),0.,sin(a))
	var radius:=lerpf(.0081,.0055,pow(v,.64))
	s.set_uv(Vector2(u,v))
	s.set_normal(normal)
	s.add_vertex(normal*radius+Vector3.DOWN*v)

func _build() -> void:
	var s:=SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in SECTIONS:
		for side in SIDES:
			_vertex(s,row,side)
			_vertex(s,row+1,side)
			_vertex(s,row+1,side+1)
			_vertex(s,row,side)
			_vertex(s,row+1,side+1)
			_vertex(s,row,side+1)
	column=ShaderMaterial.new()
	column.shader=preload("res://home/faucet_jet.gdshader")
	stream=_mesh(s.commit(),column)
	stream.position=OUTLET
	impact=_mesh(_impact_mesh(),_impact_material())
	impact.position=Vector3(OUTLET.x,SINK_Y,OUTLET.z)
	# The shader moves droplets outside their rest positions.
	impact.custom_aabb=AABB(Vector3(-.12,-.005,-.12),Vector3(.24,.09,.24))

func _mesh(mesh:Mesh,material:Material) -> MeshInstance3D:
	var m:=MeshInstance3D.new()
	m.mesh=mesh
	m.material_override=material
	m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	add_child(m)
	return m

func _impact_material() -> ShaderMaterial:
	var material:=ShaderMaterial.new()
	material.shader=preload("res://home/faucet_impact.gdshader")
	return material

func _impact_mesh() -> ArrayMesh:
	var s:=SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p:Vector2 in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,-1),Vector2(1,1),Vector2(-1,1)]:
		s.set_uv(p*.5+Vector2(.5,.5))
		s.set_uv2(Vector2.ZERO)
		s.set_normal(Vector3.UP)
		s.add_vertex(Vector3(p.x,0.,p.y)*.108)
	var ring:Array[Vector3]=[Vector3.RIGHT,Vector3.BACK,Vector3.LEFT,Vector3.FORWARD]
	for i in DROPS:
		var radius:=lerpf(.00115,.00205,float((i*5)%DROPS)/DROPS)
		for j in 4:
			var a:=ring[j]
			var b:=ring[(j+1)%4]
			for p:Vector3 in [Vector3.UP,a,b,Vector3.DOWN,b,a]:
				s.set_uv(Vector2(.5,.5))
				s.set_uv2(Vector2(float(i+1)/DROPS,1.))
				s.set_normal(p)
				s.add_vertex(p*radius)
	return s.commit()
