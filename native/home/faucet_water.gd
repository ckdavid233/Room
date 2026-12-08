extends Node3D
## The stream, impact film and droplets are local and only drawn when the tap is on.
const OUTLET:=Vector3(6.045,1.128,-5.239)
const SINK_Y:=.736
const PLATE_Y:=.755
const SIDES:=12
const SECTIONS:=18
const DROPS:=22
const PLATE_BAKE=preload("res://home/faucet_plate_sph.gd")
var stream:MeshInstance3D
var impact:MeshInstance3D
var column:ShaderMaterial
var splash_material:ShaderMaterial
var jet_length:=.392
var fill:Tween
var running:=false
var baked_plate:=false
var baked_texture:ImageTexture
const SIMPLE_BOUNDS:=AABB(Vector3(-.12,-.005,-.12),Vector3(.24,.086,.24))
const BAKED_BOUNDS:=AABB(Vector3(-.25,-.024,-.25),Vector3(.50,.115,.50))

func set_running(active:bool,on_plate:bool,simulate:bool=true) -> void:
	if not active:
		if fill:fill.kill();fill=null
		running=false
		baked_plate=false
		hide()
		return
	if not stream:_build()
	var bottom:=PLATE_Y if on_plate else SINK_Y
	stream.scale.y=OUTLET.y-bottom
	jet_length=stream.scale.y*global_basis.y.length()
	impact.position.y=bottom+.0018
	impact.scale=Vector3(.73,1.,.73) if on_plate else Vector3.ONE
	column.set_shader_parameter("fall_length",jet_length)
	splash_material.set_shader_parameter("plate_contact",float(on_plate))
	baked_plate=simulate and on_plate
	if baked_plate and not baked_texture:
		baked_texture=PLATE_BAKE.texture()
		splash_material.set_shader_parameter("sph_paths",baked_texture)
	impact.custom_aabb=BAKED_BOUNDS if baked_plate else SIMPLE_BOUNDS
	splash_material.set_shader_parameter("baked_plate",baked_plate)
	if running:return
	running=true
	show()
	impact.hide()
	splash_material.set_shader_parameter("wet_age",0.)
	column.set_shader_parameter("progress",0.)
	fill=create_tween()
	var contact_time:float=(sqrt(.42*.42+19.62*jet_length)-.42)/9.81
	fill.tween_method(_set_progress,0.,contact_time,contact_time)
	fill.tween_callback(impact.show)
	fill.tween_method(_set_wet_time,0.,.19,.19)

func _set_progress(seconds:float) -> void:
	column.set_shader_parameter("progress",clampf((.42*seconds+4.905*seconds*seconds)/jet_length,0.,1.))

func _set_wet_time(seconds:float) -> void:
	splash_material.set_shader_parameter("wet_age",seconds)

func _vertex(s:SurfaceTool,row:int,side:int) -> void:
	var u:=float(side)/SIDES
	var v:=float(row)/SECTIONS
	var a:=TAU*u
	var normal:=Vector3(cos(a),0.,sin(a))
	var radius:=.0091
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
	splash_material=_impact_material()
	impact=_mesh(_impact_mesh(),splash_material)
	impact.position=Vector3(OUTLET.x,SINK_Y,OUTLET.z)
	# The shader moves droplets outside their rest positions.
	impact.custom_aabb=SIMPLE_BOUNDS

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
