extends Node3D
## A small sheltered path light; the visual is independent of the interaction collider.
var flame:StandardMaterial3D
var dust:=MultiMeshInstance3D.new()
var dust_mat:=ShaderMaterial.new()
var last_focus:=-1.
var last_pulse:=-1.
var pairs:=0

func _ready() -> void:
	var granite:=stone_finish(Color("#9e9a90"),.92,Vector3(.27,.11,.05))
	var slate:=stone_finish(Color("#c1bbad"),.87,Vector3(.62,.32,.81))
	var bronze:=material(Color("#5f604a"),.54,.50)
	var rubbed:=material(Color("#a58a5c"),.47,.52)
	flame=material(Color("#c8b381"),.68,.06)
	flame.emission_enabled=true
	flame.emission=Color("#c6a368")
	flame.emission_energy_multiplier=.32
	# The top is sealed by a bronze collar; the path glyph is cut into ceramic rather than hung on a stake.
	stone(Vector3(.04,-1.034,0.),Vector3(.42,.15,.48),granite, -.058)
	stone(Vector3(.08,-.902,.015),Vector3(.305,.28,.32),slate,.026)
	stone(Vector3(.065,-.629,-.015),Vector3(.218,.307,.268),granite,.033)
	stone(Vector3(.061,-.366,.014),Vector3(.261,.266,.297),slate,-.038)
	stone(Vector3(.063,-.158,0.),Vector3(.298,.096,.317),bronze,.0)
	stone(Vector3(.045,-.035,0.),Vector3(.245,.180,.245),granite,.0)
	disk(Vector3(-.088,-.030,0.),.119,.025,bronze)
	disk(Vector3(-.105,-.030,0.),.102,.018,rubbed)
	disk(Vector3(-.117,-.030,0.),.088,.010,slate)
	for z in [-.083,.083]:
		disk(Vector3(-.119,-.030,z),.008,.008,rubbed)
	# A shallow descending contour in the coin reads well at the real interact distance.
	contour([Vector2(-.072,-.034),Vector2(-.048,-.027),Vector2(-.016,.031),Vector2(.011,.054),Vector2(.035,.028),Vector2(.072,-.014)],flame)
	contour([Vector2(-.068,-.044),Vector2(-.033,-.051),Vector2(-.010,-.038),Vector2(.023,-.027),Vector2(.043,-.032),Vector2(.071,-.021)],flame)
	var lens:=SphereMesh.new()
	lens.radius=.023
	lens.height=.035
	lens.radial_segments=12
	lens.rings=5
	piece(lens,flame,Vector3(.045,.081,0.))
	make_dust()

func material(tone:Color,rough:float,metal:=0.) -> StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.albedo_color=tone
	m.roughness=rough
	m.metallic=metal
	return m

func stone_finish(tone:Color,rough:float,variation:Vector3) -> StandardMaterial3D:
	var m:=material(tone,rough)
	m.albedo_texture=preload("res://forest/trail_light_stone.webp")
	m.normal_enabled=true
	m.normal_texture=preload("res://forest/trail_light_stone_normal.webp")
	m.normal_scale=.42
	m.uv1_triplanar=true
	m.uv1_scale=Vector3(1.25,1.25,1.25)
	m.uv1_offset=variation
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

func piece(mesh:Mesh,mat:Material,at:Vector3) -> MeshInstance3D:
	var n:=MeshInstance3D.new()
	n.mesh=mesh
	n.material_override=mat
	n.position=at
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	add_child(n)
	return n

func stone(at:Vector3,size_:Vector3,mat:Material,yaw:float) -> void:
	var half:=size_*.5
	var bevel:=minf(.015,half.y*.42)
	var base:=stone_ring(half.x-bevel,half.z-bevel,-half.y,bevel)
	var lower:=stone_ring(half.x,half.z,-half.y+bevel,bevel*1.17)
	var upper:=stone_ring(half.x,half.z,half.y-bevel,bevel*1.28)
	var top:=stone_ring(half.x-bevel,half.z-bevel,half.y,bevel)
	var rings:Array[PackedVector3Array]=[base,lower,upper,top]
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for k in 3:
		var a:=rings[k]
		var b:=rings[k+1]
		for i in 8:
			var j:=(i+1)%8
			for p:Vector3 in [a[i],a[j],b[j],a[i],b[j],b[i]]:
				st.add_vertex(p)
	for i in range(1,7):
		for p:Vector3 in [top[0],top[i],top[i+1],base[0],base[i+1],base[i]]:
			st.add_vertex(p)
	st.generate_normals()
	var n:=piece(st.commit(),mat,at)
	n.rotation.y=yaw

func stone_ring(x:float,z:float,y:float,c:float) -> PackedVector3Array:
	return PackedVector3Array([Vector3(x-c,y,z),Vector3(-x+c,y,z),Vector3(-x,y,z-c),Vector3(-x,y,-z+c),Vector3(-x+c,y,-z),Vector3(x-c,y,-z),Vector3(x,y,-z+c),Vector3(x,y,z-c)])

func disk(at:Vector3,r:float,h:float,mat:Material) -> void:
	var mesh:=CylinderMesh.new()
	mesh.top_radius=r
	mesh.bottom_radius=r
	mesh.height=h
	mesh.radial_segments=28
	var n:=piece(mesh,mat,at)
	n.rotation.z=PI*.50

func contour(points:Array,mat:Material) -> void:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in points.size()-1:
		var a:Vector2=points[i]
		var b:Vector2=points[i+1]
		var s:Vector2=(b-a).normalized().orthogonal()*.0024
		for p:Vector2 in [a+s,b+s,b-s,a+s,b-s,a-s]:
			st.set_normal(Vector3.LEFT)
			st.add_vertex(Vector3(-.124,p.y-.03,p.x))
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	piece(st.commit(),mat,Vector3.ZERO)

func make_dust() -> void:
	var cards:=QuadMesh.new()
	cards.size=Vector2(.024,.024)
	dust_mat.shader=preload("res://forest/forest_gateway_motes.gdshader")
	dust_mat.render_priority=10
	cards.material=dust_mat
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_custom_data=true
	mm.mesh=cards
	mm.instance_count=24
	var rng:=RandomNumberGenerator.new()
	rng.seed=39175
	for i in mm.instance_count:
		var at:=Vector3(rng.randf_range(-.41,.13),rng.randf_range(-.94,-.17),rng.randf_range(-.245,.245))
		var yaw:=PI/2.+rng.randf_range(-.43,.43)
		var b:=Basis(Vector3.UP,yaw).scaled(Vector3.ONE*rng.randf_range(.60,1.13))
		mm.set_instance_transform(i,Transform3D(b,at))
		mm.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),rng.randf(),rng.randf()))
	mm.custom_aabb=AABB(Vector3(-.63,-1.02,-.45),Vector3(1.,1.94,.90))
	dust.multimesh=mm
	dust.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dust.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	add_child(dust)
	dust.hide()

func appearance(focus:float,pulse:float,budget:int) -> void:
	if absf(focus-last_focus)>.019 or absf(pulse-last_pulse)>.019:
		last_focus=focus
		last_pulse=pulse
		flame.emission_energy_multiplier=.23 + .47*focus + .67*pulse
		dust_mat.set_shader_parameter("focus",focus)
		dust_mat.set_shader_parameter("pulse",pulse)
	if pairs!=budget:
		pairs=budget
		dust.multimesh.visible_instance_count=budget
	dust.visible=budget>0 and focus>.045
