extends Node3D
const SUBJECTS:=[
	["res://optics/standard.glb","SurfaceStandard","Sample finish",1.00],
	["res://tea/harbour-tea.glb","TeaKettle","Hammered copper",1.09],
	["res://desk_details/vintage_video_camera.glb","vintage_video_camera","vintage_video_camera",1.06]
]
var env:=Environment.new()
var camera:=Camera3D.new()
var stage:=Node3D.new()
var rig:=Node3D.new()
var specimen:=MeshInstance3D.new()
var edges:=MeshInstance3D.new()
var bench:Node3D
var swatch:MeshInstance3D
var changed:StandardMaterial3D
var source_mat:StandardMaterial3D
var object_id:=-1
var triangles:=0
var vertices:=0
var surface_count:=0
var bounds_m:=Vector3.ZERO
var rt_capable:=false
var mode:=0
var divisions:=2

func block(parent:Node3D,at:Vector3,dims:Vector3,color:Color,finish:=.7) -> MeshInstance3D:
	var shape:=BoxMesh.new()
	shape.size=dims
	var m:=StandardMaterial3D.new()
	m.albedo_color=color
	m.roughness=finish
	var piece:=MeshInstance3D.new()
	piece.mesh=shape
	piece.material_override=m
	parent.add_child(piece)
	piece.position=at
	return piece

func sweep() -> void:
	var points:Array[Vector2]=[Vector2(2.8,0),Vector2(-.92,0)]
	for k in range(1,25):
		var a:=k*PI/48.
		points.append(Vector2(-.92-.68*sin(a),.68*(1.-cos(a))))
	points.append(Vector2(-1.60,2.93))
	var tool:=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in points.size()-1:
		for cut in [[0,0],[0,1],[1,1],[0,0],[1,1],[1,0]]:
			var q:=points[j+int(cut[0])]
			var x:float=(-1. if cut[1]==0 else 1.)*3.6
			tool.add_vertex(Vector3(x,q.y,q.x))
	tool.generate_normals()
	tool.index()
	var o:=MeshInstance3D.new()
	var m:=StandardMaterial3D.new()
	m.albedo_color=Color("#8d9d97")
	m.roughness=.79
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	o.mesh=tool.commit()
	o.material_override=m
	add_child(o)

func strip(parent:Node3D,from:Vector3,to:Vector3,extent:Vector2,color:Color,power:float) -> void:
	var board:=block(parent,from,Vector3(extent.x,extent.y,.012),color,.48)
	board.look_at(to)
	var m:StandardMaterial3D=board.material_override
	m.emission_enabled=true
	m.emission=color
	m.emission_energy_multiplier=power*.75
	var lum:=SpotLight3D.new()
	board.add_child(lum)
	lum.position.z=-.027
	lum.light_color=color
	lum.light_energy=power
	lum.light_size=minf(extent.x,extent.y)*.38
	lum.spot_range=6.
	lum.spot_attenuation=.85
	lum.spot_angle=57.
	lum.spot_angle_attenuation=.56
	lum.shadow_enabled=true
	lum.shadow_bias=.02

func setup() -> void:
	var wm:=WorldEnvironment.new()
	add_child(wm)
	wm.environment=env
	var sky:=PanoramaSkyMaterial.new()
	sky.panorama=preload("res://optics/softboxes.hdr")
	env.sky=Sky.new()
	env.sky.sky_material=sky
	env.background_mode=Environment.BG_SKY
	env.sky.radiance_size=Sky.RADIANCE_SIZE_128
	env.background_energy_multiplier=.94
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("#c6d0ca")
	env.ambient_light_energy=.28
	env.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode=Environment.TONE_MAPPER_ACES
	env.tonemap_exposure=.84
	env.ssao_enabled=true
	env.ssao_radius=.27
	env.ssao_intensity=.91
	add_child(camera)
	camera.current=true
	camera.position=Vector3(1.12,.83,1.78)
	camera.look_at(Vector3(0,.44,0))
	camera.fov=32.5
	camera.near=.04
	camera.far=14.
	add_child(stage)
	stage.add_child(specimen)
	specimen.add_child(edges)
	edges.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	edges.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	add_child(rig)
	sweep()
	strip(rig,Vector3(-1.48,1.56,.94),Vector3(0,.39,0),Vector2(.62,1.26),Color("#ffe8c8"),1.68)
	strip(rig,Vector3(1.28,1.65,-1.03),Vector3(0,.45,0),Vector2(.30,1.12),Color("#c5e0ef"),1.33)
	# The red card is visible in the subject's curved reflection and colours
	# the floor by an actual indirect bounce when a GI mode is selected.
	swatch=block(self,Vector3(-.84,.25,-.43),Vector3(.026,.50,.63),Color("#a64634"),.82)
	swatch.rotation.y=-.35
	for k in 7:
		block(self,Vector3(.48+k*.043,.004,-.28),Vector3(.042,.008,.093),Color.from_hsv(0,0,.08+k*.13),.75)
	var rd:=RenderingServer.get_rendering_device()
	rt_capable=rd!=null and "rtgi_enabled" in env
	if rt_capable and ClassDB.class_has_integer_constant("RenderingDevice","SUPPORTS_RAYTRACING_PIPELINE"):
		rt_capable=rd.call("has_feature",ClassDB.class_get_integer_constant("RenderingDevice","SUPPORTS_RAYTRACING_PIPELINE"))

func subject(id:int) -> void:
	if id==object_id:return
	object_id=id
	var scene:PackedScene=load(SUBJECTS[id][0])
	var original:=scene.instantiate()
	var src:=original.find_child(str(SUBJECTS[id][1]),true,false) as MeshInstance3D
	if not src and original is MeshInstance3D:src=original
	var basis_:Basis=src.transform.basis
	var node:Node=src.get_parent()
	while node and node!=original:
		if node is Node3D:basis_=node.transform.basis*basis_
		node=node.get_parent()
	for i in specimen.get_surface_override_material_count():specimen.set_surface_override_material(i,null)
	specimen.mesh=src.mesh
	var oriented:=Transform3D(basis_,Vector3.ZERO)*src.get_aabb()
	bounds_m=oriented.size
	var factor:float=float(SUBJECTS[id][3])/maxf(.001,maxf(oriented.size.x,maxf(oriented.size.y,oriented.size.z)))
	var base:=Vector3(oriented.get_center().x,oriented.position.y,oriented.get_center().z)
	specimen.transform=Transform3D(basis_.scaled(Vector3.ONE*factor),-base*factor+Vector3.UP*.012)
	triangles=0
	vertices=0
	surface_count=src.mesh.get_surface_count()
	var material_index:=0
	for i in surface_count:
		var current:=src.get_active_material(i)
		var count:int=src.mesh.surface_get_array_index_len(i)
		var verts:int=src.mesh.surface_get_array_len(i)
		vertices+=verts
		triangles+=int((count if count>0 else verts)/3.)
		if current and current.resource_name==str(SUBJECTS[id][2]):material_index=i
	source_mat=src.get_active_material(material_index)
	# The scalar samples multiply the model's remaining micro-normal detail.
	changed=source_mat.duplicate()
	changed.roughness_texture=null
	changed.metallic_texture=null
	specimen.set_surface_override_material(material_index,changed)
	original.free()
	edges.mesh=null
	edges.visible=false

func choose_renderer(selection:int,bounces:int) -> void:
	mode=selection if rt_capable else 0
	divisions=clampi(bounces,1,6)
	if "rtgi_enabled" in env:
		env.set("rtgi_quality_preset",0)
		env.set("rtgi_mode",1 if mode==2 else 2)
		env.set("rtgi_samples_per_pixel",1)
		env.set("rtgi_max_bounces",divisions)
		env.set("rtgi_resolution_scale",1.)
		env.set("rtgi_denoiser",8)
		env.set("rtgi_enabled",mode>0)
	env.ssr_enabled=false

func adjust(rough:float,metal:float,angle:float,lights:float,card:bool) -> void:
	changed.roughness=rough
	changed.metallic=metal
	stage.rotation.y=angle
	rig.rotation.y=lights
	env.sky_rotation.y=lights
	swatch.visible=card

func wire(show_:bool) -> void:
	if show_ and not edges.mesh:
		var points:=PackedVector3Array()
		for s in specimen.mesh.get_surface_count():
			var a:=specimen.mesh.surface_get_arrays(s)
			var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
			var n:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
			var ix:PackedInt32Array=a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
			if ix.is_empty():
				ix.resize(v.size())
				for i in v.size():ix[i]=i
			var seen:Dictionary={}
			var lift:=bounds_m.length()*.00047
			for face in range(0,ix.size()-2,3):
				for e in 3:
					var i:=ix[face+e]
					var j:=ix[face+(e+1)%3]
					var code:=(mini(i,j)<<32)|maxi(i,j)
					if seen.has(code):continue
					seen[code]=true
					points.append(v[i]+n[i]*lift)
					points.append(v[j]+n[j]*lift)
		var arrays:Array=[]
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=points
		var geometry:=ArrayMesh.new()
		geometry.add_surface_from_arrays(Mesh.PRIMITIVE_LINES,arrays)
		edges.mesh=geometry
		var ink:=StandardMaterial3D.new()
		ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		ink.albedo_color=Color("#246467")
		edges.material_override=ink
	edges.visible=show_
