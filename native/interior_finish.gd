extends Node3D

const SURF:="res://surfaces/"
var by_label:Dictionary={}
var walnut:StandardMaterial3D
var linen:StandardMaterial3D
var plaster:StandardMaterial3D
var metal:StandardMaterial3D
var drapes:Array[MeshInstance3D]=[]
var ties:Array[Node3D]=[]
var bedroom_oak:StandardMaterial3D

static func material_baseline() -> bool:
	return OS.get_cmdline_user_args().has("--interior-material-before") or OS.get_environment("AFTERLIGHT_INTERIOR_MATERIAL_BEFORE")=="1"

func tex(name_:String) -> Texture2D:
	return load(SURF+name_+".jpg")

func base(color:Color,rough:float) -> StandardMaterial3D:
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=color
	mat.roughness=rough
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return mat

func scan(prefix:String, color:Color, normal:float) -> StandardMaterial3D:
	var mat:=base(color,1)
	mat.albedo_texture=tex(prefix+"-color")
	mat.normal_enabled=true
	mat.normal_texture=tex(prefix+"-normal")
	mat.normal_scale=normal
	mat.roughness_texture=tex(prefix+"-rough")
	mat.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
	return mat

func part(label:String) -> MeshInstance3D:
	return by_label.get(label)

func place(geo:Mesh,mat:Material,at:Vector3) -> MeshInstance3D:
	var obj:=MeshInstance3D.new()
	obj.mesh=geo
	obj.material_override=mat
	obj.position=at
	add_child(obj)
	return obj

func block(at:Vector3,dims:Vector3,mat:Material) -> MeshInstance3D:
	var geo:=BoxMesh.new()
	geo.size=dims
	return place(geo,mat,at)

func contact_map(node:MeshInstance3D,mat:StandardMaterial3D,is_floor:bool) -> void:
	# UV1 keeps the material's physical weave or board repeat. Only the baked
	# visibility lookup uses room-space UV2, shared by floorboards and the rug.
	var path:=SURF+("floor-visibility.png" if is_floor else "back-visibility.png")
	if not ResourceLoader.exists(path):return
	var arrays:=node.mesh.surface_get_arrays(0)
	var uv2:=PackedVector2Array()
	for vertex in arrays[Mesh.ARRAY_VERTEX]:
		var p:Vector3=node.global_transform*vertex
		uv2.append(Vector2(p.x/6.4+.5,p.z/5.6+.5 if is_floor else 1.0-p.y/3.0))
	arrays[Mesh.ARRAY_TEX_UV2]=uv2
	var receiver:=ArrayMesh.new()
	receiver.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	node.mesh=receiver
	mat.ao_enabled=true
	mat.ao_on_uv2=true
	mat.ao_texture=load(path)
	mat.ao_light_affect=.8

func setup(model:Node3D,meta:Dictionary) -> void:
	for id in meta.labels:
		var label:String=meta.labels[id]
		if not by_label.has(label):
			var n:=model.find_child(id,true,false)
			if n is MeshInstance3D:by_label[label]=n
	plaster=scan("plaster",Color.WHITE,.22)
	plaster.albedo_texture=tex("limewash")
	plaster.uv1_scale=Vector3(3.7,2.2,1)
	part("plaster").material_override=plaster
	var flooring:=scan("parquet",Color("#d4c9b7"),.48)
	flooring.roughness_texture=tex("satin-wood-rough")
	flooring.uv1_scale=Vector3(3.25,2.85,1)
	part("European oak floorboards").material_override=flooring
	contact_map(part("European oak floorboards"),flooring,true)
	bedroom_oak=flooring
	if not material_baseline():
		flooring.roughness_texture=preload("res://surfaces/bedroom-oak-matte.png")
		flooring.normal_scale=.24
		flooring.metallic_specular=.18
		flooring.ao_light_affect=.84
	walnut=scan("walnut",Color("#d5c3aa"),.55)
	walnut.roughness=.78
	walnut.clearcoat_enabled=true
	walnut.clearcoat=.22
	walnut.clearcoat_roughness=.48
	if not material_baseline():
		walnut.roughness=.96
		walnut.normal_scale=.32
		walnut.metallic_specular=.22
		walnut.clearcoat=.067
		walnut.clearcoat_roughness=.62
	for id in ["Mesh066","Mesh074"]:
		var piece:=model.find_child(id,true,false) as MeshInstance3D
		if piece:veneer(piece,id=="Mesh074")
	metal=base(Color("#a38c66"),.33)
	metal.metallic=.77
	make_back_wall()
	make_cornice()
	linen=scan("linen",Color("#d9cbb5"),.58)
	linen.cull_mode=BaseMaterial3D.CULL_DISABLED
	linen.backlight_enabled=true
	linen.backlight=Color("#b9a382")
	linen.uv1_scale=Vector3(3.7,11.5,1)
	linen.metallic_specular=.19
	if not material_baseline():
		linen.normal_scale=.35
		linen.metallic_specular=.13
		linen.backlight=Color(.32,.26,.18)
	linen.diffuse_mode=BaseMaterial3D.DIFFUSE_BURLEY
	linen.detail_enabled=true
	linen.detail_uv_layer=BaseMaterial3D.DETAIL_UV_2
	linen.detail_albedo=preload("res://atmosphere/linen-tailoring.png")
	part("linen").hide()
	var quilt:=base(Color.WHITE,.95)
	quilt.albedo_texture=preload("res://bedding/estuary-indigo.jpg")
	quilt.normal_enabled=true
	quilt.normal_texture=preload("res://bedding/estuary-normal.jpg")
	quilt.normal_scale=.84
	quilt.roughness_texture=preload("res://bedding/estuary-rough.jpg")
	quilt.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
	quilt.cull_mode=BaseMaterial3D.CULL_DISABLED
	if part("水洗亚麻羽绒被"):part("水洗亚麻羽绒被").material_override=quilt
	for side in [-1,1]:drapery(side)
	for label in ["Flatwoven wool","rugEdge"]:
		if part(label):part(label).hide()
	carpet()
	var gallery:=base(Color.WHITE,.80)
	gallery.albedo_texture=tex("framed-tetons")
	part("Les marées · screen print").material_override=gallery
	radiator()
	balcony()

func veneer(node:MeshInstance3D,reed:bool) -> void:
	var result:=ArrayMesh.new()
	for s in node.mesh.get_surface_count():
		var arrays:=node.mesh.surface_get_arrays(s)
		var verts:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
		var coords:=PackedVector2Array()
		var tangents:=PackedFloat32Array()
		for i in verts.size():
			var n:=normals[i]
			var u:=Vector3.RIGHT
			var v:=Vector3.DOWN
			if absf(n.y)>.61:
				v=Vector3.BACK
			elif reed:
				u=Vector3.UP
				v=Vector3.BACK if absf(n.x)>.56 else Vector3.RIGHT
			elif absf(n.x)>.56:u=Vector3.BACK
			coords.append(Vector2(verts[i].dot(u),verts[i].dot(v))*1.14+Vector2(.213,.112))
			var tangent:=(u-n*n.dot(u)).normalized()
			tangents.append_array(PackedFloat32Array([tangent.x,tangent.y,tangent.z,signf(n.cross(tangent).dot(v))]))
		arrays[Mesh.ARRAY_TEX_UV]=coords
		arrays[Mesh.ARRAY_TANGENT]=tangents
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	node.mesh=result
	node.material_override=walnut

func make_back_wall() -> void:
	var lime:StandardMaterial3D=plaster.duplicate()
	lime.albedo_color=Color("#85968a")
	lime.normal_scale=.41 if material_baseline() else .25
	lime.uv1_scale=Vector3(4.1,1.94,1)
	var plane:=QuadMesh.new()
	plane.size=Vector2(6.39,2.99)
	contact_map(place(plane,lime,Vector3(0,1.50,-2.793)),lime,false)
	# Shadow grooves divide veneered panels and the cap overhangs the top edge.
	var backing:=base(Color("#392d25"),.73)
	block(Vector3(-1.41,.552,-2.769),Vector3(3.52,1.07,.041),backing)
	for i in 7:
		var veneer:StandardMaterial3D=walnut.duplicate()
		veneer.uv1_offset=Vector3(i*.173,i*.061,0)
		veneer.uv1_scale=Vector3(.58,1.35,1)
		block(Vector3(-2.92+i*.501,.557,-2.739),Vector3(.497,1.055,.028),veneer)
	block(Vector3(-1.416,1.097,-2.739),Vector3(3.52,.021,.073),walnut)
	var black:=base(Color("#4e4f46"),.45)
	block(Vector3(-1.416,1.116,-2.765),Vector3(3.52,.009,.052),black)

func make_cornice() -> void:
	var painted:=base(Color("#d6d0c1"),.78)
	for i in 3:
		var y:float=[2.925,2.952,2.981][i]
		var depth:float=[.027,.047,.075][i]
		for z in [-1,1]:
			block(Vector3(0,y,z*(2.8-depth*.5)),Vector3(6.40,.028,depth),painted)
		for x in [-1,1]:
			block(Vector3(x*(3.2-depth*.5),y,0),Vector3(depth,.028,5.6),painted)

func curtain_point(u:float,v:float,side:int) -> Vector3:
	var low:=1.0-v
	var gathered:=exp(-pow((v-.41)/.18,2))
	var span:=.67+.18*low-.35*gathered
	var center:float=-1.72 if side==-1 else 1.54
	center+=side*(.12*gathered-.06*low)
	var phase:=TAU*(6.4*u+.15*sin(5*v+u*4.4)+.20*low*sin(3.1*u+2.8*v)+.116*sin(11.3*u+v*2.1+side))
	var fold:=cos(phase)+.19*cos(phase*2.0-.52)
	var fullness:=(.047+.055*low-.035*gathered)*(.89+.19*cos(12.2*u+.82*v)+.12*sin(20.3*u-1.41*v+side))
	var puddle:=pow(low,7)
	var z:=center+(u-.5)*span+.050*low*sin(u*7.2+v*4.0)
	var y:=.037+2.689*v+puddle*(.009+.028*cos(phase+.55))-.027*sin(PI*u)*v
	var x:=-2.943+fullness*fold+.027*sin(2.6*v+3.2*u)+puddle*(.092+.045*sin(13*u))
	# Tension lines fan from the tied waist. Below it the heavy free hem buckles.
	var fan:=sqrt(pow((v-.41)*2.5,2)+pow((u-.48)*.44,2))
	x+=.012*sin(51.*fan+2.6*u+side)*exp(-6.8*absf(v-.41))*(.36+.64*absf(sin(PI*u)))
	x+=puddle*(.041*sin(19.2*u+3.*v+side)+.016*cos(35.8*u))
	y+=puddle*.019*(1.-cos(17.*u+side))+.009*sin(PI*v)*sin(9.1*u+7.2*v)
	return Vector3(x,maxf(.018,y),z)

func drapery(side:int) -> void:
	var cols:=92
	var rows:=62
	var vertices:=PackedVector3Array()
	var uv:=PackedVector2Array()
	var idx:=PackedInt32Array()
	for j in rows+1:
		for i in cols+1:
			var u:=float(i)/cols
			var v:=float(j)/rows
			vertices.append(curtain_point(u,v,side))
			uv.append(Vector2(u,1-v))
			if j<rows and i<cols:
				var n:=j*(cols+1)+i
				idx.append_array(PackedInt32Array([n,n+cols+2,n+cols+1,n,n+1,n+cols+2]))
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ix in idx:
		st.set_uv(uv[ix])
		st.set_uv2(uv[ix])
		st.add_vertex(vertices[ix])
	st.generate_normals()
	st.generate_tangents()
	st.index()
	var still:=st.commit()
	var arrays:=still.surface_get_arrays(0)
	var morph:Array=[]
	morph.resize(Mesh.ARRAY_MAX)
	var spread:Array=[]
	spread.resize(Mesh.ARRAY_MAX)
	var travel:=PackedVector3Array()
	var turn:=PackedVector3Array()
	var slide:=PackedFloat32Array()
	var offsets:=PackedVector3Array()
	var normals:=PackedVector3Array()
	var tangents:=PackedFloat32Array()
	for i in arrays[Mesh.ARRAY_VERTEX].size():
		var pt:Vector3=arrays[Mesh.ARRAY_VERTEX][i]
		var uv_pt:Vector2=arrays[Mesh.ARRAY_TEX_UV][i]
		var u:=uv_pt.x
		var v:=1.-uv_pt.y
		travel.append(drawn_point(u,v,side)-pt)
		var across:=(drawn_point(u+.0008,v,side)-drawn_point(u-.0008,v,side)).normalized()
		var up:=(drawn_point(u,v+.0008,side)-drawn_point(u,v-.0008,side)).normalized()
		var normal:=up.cross(across).normalized()
		var old_normal:Vector3=arrays[Mesh.ARRAY_NORMAL][i]
		var tangent:=Vector3(arrays[Mesh.ARRAY_TANGENT][i*4],arrays[Mesh.ARRAY_TANGENT][i*4+1],arrays[Mesh.ARRAY_TANGENT][i*4+2])
		var open_u:=(curtain_point(u+.0008,v,side)-curtain_point(u-.0008,v,side)).normalized()
		var open_v:=(curtain_point(u,v+.0008,side)-curtain_point(u,v-.0008,side)).normalized()
		if open_v.cross(open_u).dot(old_normal)<0.:normal=-normal
		if open_u.dot(tangent)<0.:across=-across
		turn.append(normal-old_normal)
		slide.append_array(PackedFloat32Array([across.x-tangent.x,across.y-tangent.y,across.z-tangent.z,0]))
		var t:=clampf(pt.y/2.72,0,1)
		var hold:=1.-.85*exp(-pow((t-.41)/.12,2))
		var wave:=hold*(1.-t)*(.42+.58*sin(pt.z*11.2+t*3.8))
		offsets.append(Vector3(.057*wave,.003*absf(wave),.024*wave*side))
		normals.append(Vector3.ZERO)
		tangents.append_array(PackedFloat32Array([0,0,0,0]))
	morph[Mesh.ARRAY_VERTEX]=offsets
	morph[Mesh.ARRAY_NORMAL]=normals
	morph[Mesh.ARRAY_TANGENT]=tangents
	spread[Mesh.ARRAY_VERTEX]=travel
	spread[Mesh.ARRAY_NORMAL]=turn
	spread[Mesh.ARRAY_TANGENT]=slide
	var cloth:=ArrayMesh.new()
	cloth.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_RELATIVE
	cloth.add_blend_shape("Air")
	cloth.add_blend_shape("Draw")
	cloth.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[morph,spread])
	var fabric:=place(cloth,linen,Vector3.ZERO)
	fabric.custom_aabb=AABB(Vector3(-3.20,-.025,-2.32),Vector3(.57,2.86,4.50))
	drapes.append(fabric)
	var at:=curtain_point(.5,.41,side)
	var tie:=preload("res://atmosphere/linen-ties.glb").instantiate() as Node3D
	add_child(tie)
	tie.position=Vector3(-2.953,at.y,at.z)
	ties.append(tie)

func drawn_point(u:float,v:float,side:int) -> Vector3:
	var outside:float=-2.06 if side<0 else 1.89
	var inner:float=-.078 if side<0 else -.100
	var lead:=u if side<0 else 1.-u
	var phase:=TAU*(6.4*u+.17*sin(4.2*v+u*4.4)+.07*(1.-v)*sin(4.1*u+2.8*v))
	var fold:=cos(phase)+.18*cos(2.*phase-.40)
	var z:=lerpf(outside,inner,lead)+.017*sin(6.*u+v*6.)*(1.-v)
	var y:=.036+2.689*v+.019*pow(1.-v,6)*(1.+cos(phase+.4))-.018*sin(PI*u)*v
	var x:=-2.949+(.038+.031*(1.-v))*fold*(.91+.18*sin(u*14.+v))+.020*sin(3.5*v+3.2*u)+.061*pow(1.-v,7)
	x+=.018*sin(17.*u+v*14.+side)*pow(1.-v,3)+.008*sin(u*26.-v*17.)*sin(PI*v)
	return Vector3(x,maxf(.017,y),z)

func curtain_sample(index:int,u:float,v:float,draw:float) -> Vector3:
	var side:=-1 if index==0 else 1
	return curtain_point(u,v,side).lerp(drawn_point(u,v,side),draw)

func draw_curtain(index:int,amount:float) -> void:
	drapes[index].set_blend_shape_value(1,amount)
	# Once the panel moves, the loose tie hangs against the outside return.
	var side:=-1 if index==0 else 1
	var at:=curtain_point(.5,.41,side)
	var release:=smoothstep(0.,.24,amount)
	var anchor:=Vector3(-3.058,at.y-.07,(-2.07 if side<0 else 1.89))
	ties[index].position=Vector3(-2.953,at.y,at.z).lerp(anchor,release)
	ties[index].rotation.z=release*1.32

func breeze(t:float,amount:float) -> void:
	for i in drapes.size():
		var wave:=.48+.31*sin(1.18*t+i*1.78)+.19*sin(2.51*t+.47+i)
		drapes[i].set_blend_shape_value(0,wave*amount)

func carpet() -> void:
	var mat:=base(Color("#e7ddca"),.98)
	mat.albedo_texture=tex("ushak-wool")
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w:=3.36
	var d:=2.04
	var cols:=48
	var rows:=32
	for j in rows:
		for i in cols:
			for corner in [Vector2i(0,0),Vector2i(1,0),Vector2i(1,1),Vector2i(0,0),Vector2i(1,1),Vector2i(0,1)]:
				var u:float=float(i+corner.x)/cols
				var v:float=float(j+corner.y)/rows
				var edge:=pow(maxf(absf(2*u-1),absf(2*v-1)),16)
				var ripple:=.002+edge*(.004+.003*sin(22*u+17*v))
				st.set_uv(Vector2(v,u))
				st.set_normal(Vector3.UP)
				st.add_vertex(Vector3((u-.5)*w+edge*.006*sin(26*v),.009+ripple,(v-.5)*d+edge*.006*sin(17*u)))
	st.index()
	st.generate_tangents()
	var obj:=place(st.commit(),mat,Vector3(-.62,0,.01))
	obj.rotation.y=-.018
	contact_map(obj,mat,true)
	var fringe:=SurfaceTool.new()
	fringe.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng:=RandomNumberGenerator.new()
	rng.seed=917
	for side in [-1,1]:
		for i in 230:
			var z:float=(float(i)/230-.5)*d
			var x:float=side*w*.5
			var tip:=Vector3(x+side*rng.randf_range(.015,.038),.007,z+rng.randf_range(-.005,.005))
			for point in [Vector3(x-.003*side,.013,z-.0028),tip,Vector3(x-.003*side,.013,z+.0028)]:
				fringe.set_normal(Vector3.UP)
				fringe.add_vertex(point)
	var fringe_mat:=base(Color("#bba78c"),.99)
	fringe_mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	var knots:=place(fringe.commit(),fringe_mat,obj.position)
	knots.rotation=obj.rotation

func radiator() -> void:
	var enamel:=base(Color("#b8b9af"),.39)
	enamel.metallic=.23
	for y in [.209,.604]:
		var tube:=CylinderMesh.new()
		tube.radial_segments=20
		tube.top_radius=.026
		tube.bottom_radius=.026
		tube.height=1.27
		place(tube,enamel,Vector3(-3.04,y,-.755)).rotation.x=PI/2
	var geo:=CapsuleMesh.new()
	geo.radial_segments=12
	geo.rings=5
	geo.radius=.053
	geo.height=.46
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 22:
		for row in 2:
			var t:=Transform3D(Basis.from_scale(Vector3(.83,1,.34)),Vector3(-3.078+.062*row,.405,-1.315+i*.053))
			st.append_from(geo,0,t)
	place(st.commit(),enamel,Vector3.ZERO)
	for z in [-1.40,-.08]:
		var valve:=CylinderMesh.new()
		valve.top_radius=.027
		valve.bottom_radius=.027
		valve.height=.071
		var v:=place(valve,metal,Vector3(-3.045,.208,z))
		v.rotation.x=PI/2

func balcony() -> void:
	var iron:=base(Color("#47514e"),.69)
	iron.metallic=.45
	block(Vector3(-3.86,-.104,0),Vector3(1.42,.15,4.28),plaster)
	block(Vector3(-4.52,.835,0),Vector3(.048,.047,4.31),iron)
	block(Vector3(-4.52,.15,0),Vector3(.031,.028,4.23),iron)
	for i in 25:
		block(Vector3(-4.52,.47,-2.11+i*.176),Vector3(.021,.69,.018),iron)

