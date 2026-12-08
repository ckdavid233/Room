extends Node3D
## Small playable forest clearing; scenery and walkable geometry share positions.
const ORIGIN=Vector3(55.,0.,0.)
const SPAWN=Vector3(55.60,.38,8.7)
const EXIT=Vector3(57.42,1.14,10.28)
const OVERLOOK=Vector3(57.32,.46,4.76)
const BRIDGE=Vector3(54.15,.52,1.8)
const FLOOR=Rect2(-10.6,-15.3,22.0,27.35)
const STREAM=preload("res://forest/creek.gdshader")
const DETAIL=preload("res://forest/forest_surface.gdshader")
const MIST=preload("res://forest/spray.gdshader")
var built:=false
var bodies:Array[StaticBody3D]=[]
var batches:Dictionary={}
var rng:=RandomNumberGenerator.new()
var noise:=FastNoiseLite.new()
var soil:ShaderMaterial
var rock:ShaderMaterial
var bark:ShaderMaterial
var woods:ShaderMaterial
var roof:ShaderMaterial
var leaf:ShaderMaterial
var needles:ShaderMaterial
var hazel:ShaderMaterial
var scanned_needle_cards:=0
var exit_gateway:Node3D
var water:ShaderMaterial
var floor_mesh:MeshInstance3D
var stream_mesh:MeshInstance3D
var fall_mesh:MeshInstance3D
var view_environment:Environment
var local_sun:DirectionalLight3D
var tree_count:=0
var creek_scan_meshes:Array[Mesh]=[]
var near_scan_total:=0
var triangles:=0

func setup() -> void:
	if built:return
	built=true
	name="ForestCreek"
	position=ORIGIN
	rng.seed=13920
	noise.seed=7254
	noise.frequency=.45
	lighting()
	soil=surface(0,Color("#81785e"))
	rock=surface(1,Color("#949b8d"))
	bark=surface(2,Color("#7e6249"))
	woods=surface(3,Color("#a77543"))
	roof=surface(3,Color("#524331"))
	leaf=surface(4,Color("#829253"))
	if ResourceLoader.exists("res://forest/pine_needles.webp"):
		needles=ShaderMaterial.new()
		needles.shader=preload("res://forest/forest_needles.gdshader")
		needles.set_shader_parameter("sprouts",load("res://forest/pine_needles.webp"))
	var leaves_path:="res://atmosphere/courtyard-leaves.webp"
	if ResourceLoader.exists(leaves_path):
		hazel=ShaderMaterial.new()
		hazel.shader=preload("res://forest/forest_needles.gdshader")
		hazel.set_shader_parameter("sprouts",load(leaves_path))
	ground()
	stream()
	cache_creek_rock_scans()
	creek_rocks()
	place_scan_rocks()
	cabin()
	footbridge()
	grove()
	habitat_details()
	distant_woodland()
	downstream_bend()
	boundaries()
	make_exit()
	preload("res://forest/forest_fauna.gd").new().attach(self)
	flush()
	if OS.get_cmdline_user_args().has("--forest-visit-check"):
		print("QA FOREST cards=",scanned_needle_cards," trees=",tree_count," cabin_scan=",woods.get_shader_parameter("has_scan")," cabin_normal=",woods.get_shader_parameter("has_normal")," near_scan_rocks=",near_scan_total," forest_ferns=",find_children("FernScan*","MeshInstance3D",false,false).size()," moss_litter=",soil.get_shader_parameter("has_litter")," real_hdr=",view_environment.sky.sky_material is PanoramaSkyMaterial)

func set_active(on:bool) -> void:
	visible=on
	process_mode=Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	for body in bodies:
		body.collision_layer=1 if on else 0

func contains(at:Vector3,margin:=0.) -> bool:
	var p:=at-ORIGIN
	return p.y>-.14 and p.y<4.8 and FLOOR.grow(-margin).has_point(Vector2(p.x,p.z))

func surface(style:int,color:Color) -> ShaderMaterial:
	var m:=ShaderMaterial.new()
	m.shader=DETAIL
	m.set_shader_parameter("style",style)
	m.set_shader_parameter("tint",color)
	var entries: Array[String]=[]
	if style in [0,1]:entries.assign(["ground_diff.webp","ground_nor_gl.webp"])
	if style==2:entries.assign(["pine_bark.webp"])
	if style==3:entries.assign(["cabin_plank.webp","cabin_plank_normal.webp"])
	if not entries.is_empty():
		var path:="res://forest/"+entries[0]
		if ResourceLoader.exists(path):
			m.set_shader_parameter("has_scan",true)
			m.set_shader_parameter("scan",load(path))
		if entries.size()>1:
			var norm:="res://forest/"+entries[1]
			if ResourceLoader.exists(norm):
				m.set_shader_parameter("has_normal",true)
				m.set_shader_parameter("scan_normal",load(norm))
	if style==0:
		var trail_material := "res://forest/trail_scan.webp"
		var trail_normal := "res://forest/trail_normal.webp"
		if ResourceLoader.exists(trail_material) and ResourceLoader.exists(trail_normal):
			m.set_shader_parameter("has_trail_scan",true)
			m.set_shader_parameter("trail_scan",load(trail_material))
			m.set_shader_parameter("trail_normal",load(trail_normal))
	if style in [0,1]:
		var litter:="res://forest/moss_litter.webp"
		var litter_normal:="res://forest/moss_litter_normal.webp"
		if ResourceLoader.exists(litter) and ResourceLoader.exists(litter_normal):
			m.set_shader_parameter("has_litter",true)
			m.set_shader_parameter("litter_scan",load(litter))
			m.set_shader_parameter("litter_normal",load(litter_normal))
	return m

func channel(z:float) -> float:
	return -1.05+sin(z*.29+.67)*1.05-2.18*smoothstep(0.,1.,(1.-z)*.10)

func half_channel(z:float) -> float:
	return 1.15+.24*sin(z*.37+.5)+.38*smoothstep(2.,8.,z)

func trail_axis(z:float) -> float:
	# A bent arrival track reveals the bridge and then turns toward the cabin clearing.
	var lower:=2.26+sin(z*.52)*.55+sin(z*.22+.4)*.34
	var bend:=smoothstep(.0,1.,(4.90-z)*.19)
	return lerpf(lower,6.08+sin(z*.47)*.36,bend)

func terrain_y(x:float,z:float) -> float:
	var off:=absf(x-channel(z))
	var wet_foot:=half_channel(z)
	var edge:=smoothstep(wet_foot*.82,wet_foot+.96,off)
	var h:=lerpf(-.095,.43,edge)+noise.get_noise_2d(x,z)*lerpf(.069,.24,edge)
	var rise:=smoothstep(0.,1.,(-z-8.4)*.34)
	var left:=1.-smoothstep(-5.,1.2,x)
	h+=rise*left*(1.36+noise.get_noise_2d(x*.81,z*.78)*.49)
	var wider:=smoothstep(wet_foot+.60,wet_foot+3.2,off)
	var shelf:=.42 + .33*sin(z*.30-x*.47)+.22*noise.get_noise_2d(x*.58,z*.61)
	var side:=smoothstep(3.00,9.30,absf(x))
	h+=side*wider*shelf
	# Small natural hummocks behind the creek shoulder, not uniform flat planes.
	var hummock:=exp(-pow((x+5.12)/2.82,2.)-pow((z-3.06)/4.10,2.))*.56
	hummock+=exp(-pow((x-9.70)/1.72,2.)-pow((z-3.20)/4.44,2.))*.54
	h+=hummock*wider
	# Keep the established entrance, bridge ramps and planned physical cabin step traversable.
	if x>1. and x<3.6 and z>1.6 and z<10.3:h=lerpf(h,.39,.74)
	if z> -2.05 and z<2.4 and x>4.6 and x<7.56:
		var cabin_lane:float=(1.-smoothstep(.49,1.43,absf(x-6.32)))
		h=lerpf(h,.43,cabin_lane*.91)
	# The playable cabin's finished floor is y=.65. Terrain must stay under it,
	# even where the rise on the east bank passes behind the porch.
	var cabin_pc:float=smoothstep(3.30,3.60,x)*(1.-smoothstep(8.34,8.66,x))
	cabin_pc*=smoothstep(-6.25,-5.94,z)*(1.-smoothstep(-1.51,-1.10,z))
	h=lerpf(h,minf(h,.48),cabin_pc)
	# Sink the grade beneath the raised wood deck, with the shoulder beginning outside its beam.
	var porch_pc:float=smoothstep(3.58,3.92,x)*(1.-smoothstep(8.04,8.49,x))
	porch_pc*=smoothstep(-1.94,-1.63,z)*(1.-smoothstep(-.35,.12,z))
	h=lerpf(h,minf(h,.462),porch_pc)
	if absf(z-1.8)<.90 and off<wet_foot+1.35:
		h=lerpf(h,lerpf(-.10,.415,smoothstep(wet_foot*.84,wet_foot+.30,off)),.73)
	return h

func ground_tone(x:float,z:float) -> Color:
	var d:=absf(x-channel(z))-half_channel(z)
	var bank:=clampf(d*.79,0.,1.)
	var dirt:=.5+.5*noise.get_noise_2d(x*.81-8.,z*.71)
	var clearway:=smoothstep(-3.5,-.68,z)
	var trail:=1.-smoothstep(.31,1.19,absf(x-trail_axis(z))+.18*(dirt-.45))
	var bridge_trail:float=(1.-smoothstep(.32,.83,absf(z-1.82)))*smoothstep(-.60,2.01,x)*(1.-smoothstep(4.80,6.42,x))
	var path:=maxf(trail*clearway,bridge_trail)*bank
	var moss:=bank*(1.-path*.94)*smoothstep(.20,.70,dirt)
	var leaf_mix:=smoothstep(.14,.79,.43+.48*noise.get_noise_2d(x*.33+39.,z*.41))*(1.-path)
	return Color(.53+.15*bank+.07*leaf_mix,.43+.37*moss,path,.60+.34*bank)

func ground() -> void:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const NX:=77
	const NZ:=88
	for i in NX:
		for j in NZ:
			var a:=Vector2(lerpf(-11.,11.8,float(i)/NX),lerpf(-15.6,12.5,float(j)/NZ))
			var b:=Vector2(lerpf(-11.,11.8,float(i+1)/NX),lerpf(-15.6,12.5,float(j+1)/NZ))
			for q in [a,Vector2(b.x,a.y),b,a,b,Vector2(a.x,b.y)]:
				var p:=Vector3(q.x,terrain_y(q.x,q.y),q.y)
				var n:=Vector3(terrain_y(q.x-.028,q.y)-terrain_y(q.x+.028,q.y),.056,terrain_y(q.x,q.y-.028)-terrain_y(q.x,q.y+.028)).normalized()
				st.set_normal(n)
				st.set_uv(q*.37)
				st.set_color(ground_tone(p.x,p.z))
				st.add_vertex(p)
	st.generate_tangents()
	st.index()
	floor_mesh=model("CreekTerrain",st.commit(),soil,true)
	var body:=StaticBody3D.new()
	var shape:=CollisionShape3D.new()
	shape.shape=floor_mesh.mesh.create_trimesh_shape()
	body.name="WalkableGround"
	collider(body,shape,Vector3.ZERO)

func model(label_:String,mesh:Mesh,mat:Material,casts:=false) -> MeshInstance3D:
	var m:=MeshInstance3D.new()
	m.name=label_
	m.mesh=mesh
	m.material_override=mat
	m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if casts else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	add_child(m)
	return m

func collider(body:StaticBody3D,shape:CollisionShape3D,at:Vector3) -> void:
	body.add_child(shape)
	add_child(body)
	body.position=at
	body.collision_mask=0
	bodies.append(body)

func block(at:Vector3,size_:Vector3,action:="") -> void:
	var body:=StaticBody3D.new()
	var node:=CollisionShape3D.new()
	var geo:=BoxShape3D.new()
	geo.size=size_
	node.shape=geo
	if action!="":body.set_meta("action",action)
	collider(body,node,at)

func st_for(mat:Material) -> SurfaceTool:
	if not batches.has(mat):
		var st:=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		batches[mat]=st
	return batches[mat]

func tri(mat:Material,a:Vector3,b:Vector3,c:Vector3,color:Color,uv_a:=Vector2.ZERO,uv_b:=Vector2.RIGHT,uv_c:=Vector2.ONE) -> void:
	var st:=st_for(mat)
	var n:Vector3=(c-a).cross(b-a).normalized()
	var points:=[a,b,c]
	var uvs:=[uv_a,uv_b,uv_c]
	for i in 3:
		st.set_normal(n)
		st.set_uv(uvs[i])
		st.set_color(color)
		st.add_vertex(points[i])
	triangles+=1

func quad(mat:Material,a:Vector3,b:Vector3,c:Vector3,d:Vector3,color:=Color.WHITE) -> void:
	tri(mat,a,b,c,color)
	tri(mat,a,c,d,color,Vector2.ZERO,Vector2.ONE,Vector2.DOWN)

func cuboid(mat:Material,p:Vector3,s:Vector3,color:=Color.WHITE,rot:=Basis.IDENTITY) -> void:
	var a:=Vector3(-s.x,s.y,-s.z)*.5
	var b:=Vector3(s.x,s.y,-s.z)*.5
	var c:=Vector3(s.x,s.y,s.z)*.5
	var d:=Vector3(-s.x,s.y,s.z)*.5
	a=p+rot*a;b=p+rot*b;c=p+rot*c;d=p+rot*d
	var e:=rot*Vector3.DOWN*s.y
	quad(mat,a,b,c,d,color);quad(mat,d+e,c+e,b+e,a+e,color)
	quad(mat,a,a+e,b+e,b,color*.89);quad(mat,b,b+e,c+e,c,color*.93)
	quad(mat,c,c+e,d+e,d,color*.85);quad(mat,d,d+e,a+e,a,color*.90)

func pole(mat:Material,a:Vector3,b:Vector3,r0:float,r1:float,sides:=7,tint:=Color.WHITE) -> void:
	var axis:=(b-a).normalized()
	var side:=axis.cross(Vector3.FORWARD).normalized()
	if side.length_squared()<.04:side=axis.cross(Vector3.UP).normalized()
	var top:=axis.cross(side)
	for i in sides:
		var ar:=i*TAU/sides
		var br:=(i+1)*TAU/sides
		var f:=side*cos(ar)+top*sin(ar)
		var g:=side*cos(br)+top*sin(br)
		quad(mat,a+g*r0,a+f*r0,b+f*r1,b+g*r1,tint*rng.randf_range(.85,1.04))

func flush() -> void:
	for m:Material in batches:
		var st:SurfaceTool=batches[m]
		if m is ShaderMaterial and m!=needles and m!=hazel and m.get_shader_parameter("style") in [0,3]:st.generate_tangents()
		st.index()
		var patch:=model("Batch_"+str(get_child_count()),st.commit(),m,true)
		if m==leaf or m==needles or m==hazel:patch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	batches.clear()

func stream_strip(z0:float,z1:float,steps:int,fall:bool) -> ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in steps:
		var z:=lerpf(z0,z1,float(i)/steps)
		var next:=lerpf(z0,z1,float(i+1)/steps)
		for j in 10:
			var u:=j*.10
			var u2:=u+.10
			for q:Vector2 in [Vector2(u,z),Vector2(u2,z),Vector2(u2,next),Vector2(u,z),Vector2(u2,next),Vector2(u,next)]:
				var x:=channel(q.y)+half_channel(q.y)*(q.x*2.-1.)*(.76 if fall else 1.03)
				var y:=.113+.010*sin(q.y*.7+q.x*7.)
				var progress:=clampf((q.y-z0)/(z1-z0),0.,1.)
				var slope:=.007*cos(q.y*.7+q.x*7.)
				if fall:
					y+=1.89*(1.-smoothstep(z0,z1,q.y))
					slope-=1.89*6.*progress*(1.-progress)/(z1-z0)
				st.set_color(Color(1.,1.,1.,1. if fall else 0.))
				st.set_normal(Vector3(0,1.,-slope).normalized())
				st.set_uv(q)
				st.set_uv2(Vector2(y-terrain_y(x,q.y),progress))
				st.add_vertex(Vector3(x,y,q.y))
	st.index()
	return st.commit()

func stream() -> void:
	water=ShaderMaterial.new()
	water.shader=STREAM
	water.render_priority=-3
	stream_mesh=model("FlowingCreek",stream_strip(-8.83,12.42,96,false),water)
	fall_mesh=model("FallingWater",stream_strip(-10.24,-8.70,23,true),water)
	var p:=Vector3(channel(-8.85),.59,-8.62)
	for i in 4:
		var q:=QuadMesh.new()
		q.size=Vector2(1.62+.32*i,1.01)
		var vapor:=ShaderMaterial.new()
		vapor.shader=MIST
		vapor.render_priority=8
		vapor.set_shader_parameter("seed",i*.93)
		var mist:=model("FallSpray",q,vapor)
		mist.position=p+Vector3((i-1.5)*.40,.11*(i%2),.27*i)
		mist.rotation.y=-.29+.19*i

func boulder(at:Vector3,size_:Vector3,moss:float,solid:=false) -> void:
	var rings:Array[PackedVector3Array]=[]
	var yaw:=rng.randf_range(-PI,PI)
	const SIDES:=9
	for j in 4:
		var row:=PackedVector3Array()
		var lev:float=[-.74,-.30,.37,.73][j]
		var shape:float=[.58,1.,.88,.46][j]
		for i in SIDES:
			var r:=yaw+i*TAU/SIDES
			row.append(at+Vector3(cos(r)*size_.x*shape*rng.randf_range(.80,1.12),size_.y*(lev+rng.randf_range(-.12,.12)),sin(r)*size_.z*shape*rng.randf_range(.81,1.17)))
		rings.append(row)
	var use_scan:=not creek_scan_meshes.is_empty() and at.z>-8.95 and at.z<12.04 and (size_.x>.46 or (at.z>4.50 and size_.x>.274))
	if use_scan:
		for trial in 3*SIDES:rng.randf()
		place_boulder_scan(at,size_,yaw)
		if solid:block(at,Vector3(size_.x*1.46,size_.y*1.26,size_.z*1.42))
		return
	for j in 3:
		for i in SIDES:
			var k:=(i+1)%SIDES
			quad(rock,rings[j+1][i],rings[j][i],rings[j][k],rings[j+1][k],Color(.49+.13*j,moss, .49+.08*rng.randf(),.91))
	for i in SIDES:
		tri(rock,at+Vector3.UP*size_.y*.86,rings[3][i],rings[3][(i+1)%SIDES],Color(.68,moss,.56,1.))
	if solid:
		block(at,Vector3(size_.x*1.46,size_.y*1.26,size_.z*1.42))

func cache_creek_rock_scans() -> void:
	const SOURCE:="res://forest/cc0-creek-rocks.glb"
	if not ResourceLoader.exists(SOURCE):return
	var source:PackedScene=load(SOURCE)
	var lib:=source.instantiate()
	for mesh:MeshInstance3D in lib.find_children("*","MeshInstance3D",true,false):
		creek_scan_meshes.append(mesh.mesh)
	lib.free()

func place_boulder_scan(at:Vector3,dims:Vector3,yaw:float) -> void:
	var index:=posmod(floori((at.x*2.7+at.z*4.3)*37.5),creek_scan_meshes.size())
	var mesh:=creek_scan_meshes[index]
	var bounds:AABB=mesh.get_aabb()
	var size_:=Vector3(maxf(bounds.size.x,.1),maxf(bounds.size.y,.1),maxf(bounds.size.z,.1))
	var scale_:=dims*Vector3(1.94,1.62,1.90)/size_
	var rotation:=Basis(Vector3.UP,yaw)
	var prop:=model("BankRockScan",mesh,null,true)
	var embed:=0.
	# This long slab at the shallow crossing meets the bed on only its uphill lip.
	# Bury its channel-facing edge so it reads as a submerged bed stone, not a floating monolith.
	if Vector2(at.x,at.z).distance_squared_to(Vector2(-1.48338,5.07204))<.0004:
		embed=.155
	prop.transform=Transform3D(rotation*Basis.from_scale(scale_),at+Vector3.UP*(dims.y*.04-embed)-rotation*Basis.from_scale(scale_)*bounds.get_center())
	near_scan_total+=1

func creek_rocks() -> void:
	for i in 74:
		var z:=rng.randf_range(-8.80,11.8)
		var side:=1. if i%2==0 else -1.
		var x:=channel(z)+side*(half_channel(z)+rng.randf_range(-.33,.47))
		var r:=rng.randf_range(.13,.58)
		if i<14:r=rng.randf_range(.47,.83)
		if absf(z-1.8)<1.03:r*=.30
		# This natural shallow crossing is deliberately kept clear of blocking boulders.
		if absf(z-3.91)<.91:r=minf(.155,r*.31)
		boulder(Vector3(x,terrain_y(x,z)+r*.19,z),Vector3(r,r*rng.randf_range(.55,.92),r*rng.randf_range(.75,1.37)),rng.randf_range(.31,.98),r>.56)
	for i in 19:
		var z:=rng.randf_range(-11.65,-9.12)
		var s:=1. if i%2==0 else -1.
		var x:=channel(z)+s*rng.randf_range(.88,2.37)
		var size_:=rng.randf_range(.48,1.42)
		boulder(Vector3(x,terrain_y(x,z)+size_*.27,z),Vector3(size_,size_*.85,size_*1.27),rng.randf_range(.40,.88),size_>.74)
	for i in 4:
		var x:=channel(-10.25)+(i-1.5)*.56
		boulder(Vector3(x,1.80,-10.33),Vector3(.56,.67,.60),.71)
	for i in 7:
		var p:=Vector2(rng.randf_range(-8.1,-3.3),rng.randf_range(5.6,10.))
		boulder(Vector3(p.x,terrain_y(p.x,p.y)+.09,p.y),Vector3(.51,.36,.52)*rng.randf_range(.69,1.35),.9)

func place_scan_rocks() -> void:
	const SOURCE:="res://forest/cc0-creek-rocks.glb"
	if not ResourceLoader.exists(SOURCE):return
	var source:PackedScene=load(SOURCE)
	var library:=source.instantiate()
	for spec in [["rock03",1.15,4.62,.50,.32],["rock05",-2.81,7.29,.40,-.63],["rock01",-2.35,-5.68,.37,.24]]:
		var original:MeshInstance3D=library.find_child("*"+str(spec[0]),true,false)
		if not original:continue
		var x:float=spec[1]
		var z:float=spec[2]
		var slot:=model("MossyScan_"+str(spec[0]),original.mesh,null,true)
		slot.position=Vector3(x,terrain_y(x,z)+.088,z)
		slot.scale=Vector3.ONE*float(spec[3])
		slot.rotation.y=float(spec[4])
		if spec[0]=="rock03":
			block(slot.position+Vector3(0,.045,0),Vector3(.75,.34,.73))
	var shoulder:MeshInstance3D=library.find_child("*rock05",true,false)
	if shoulder:
		var at:=Vector3(4.15,terrain_y(4.15,3.45)+.039,3.45)
		var stone:=model("ForestShoulderScan",shoulder.mesh,null,true)
		stone.position=at
		stone.scale=Vector3.ONE*.687
		stone.rotation.y=-.27
		var body:=StaticBody3D.new()
		body.name="ForestShoulderStone"
		var shape:=CollisionShape3D.new()
		var top:=BoxShape3D.new()
		top.size=Vector3(.89,.516,1.21)
		shape.shape=top
		body.set_meta("mantle_anchor",Vector3(0,.258,0))
		body.set_meta("mantle_label","溪径苔石")
		collider(body,shape,at+Vector3(0,.151,0))
		body.rotation.y=-.27
	library.free()

func cabin() -> void:
	if OS.get_cmdline_user_args().has("--cabin-art-before") or OS.get_environment("AFTERLIGHT_CABIN_BEFORE")=="1":
		cabin_before()
		return
	var architecture=preload("res://forest/cabin_architecture.gd").new()
	add_child(architecture)
	architecture.build()
	for i in 1028:rng.randf()
	# Keep real collision on the architecture, not a single invisible block.
	# Front +Z, 1.02 m doorway. Door leaf and interior are independently owned.
	block(Vector3(5.97,.463,-3.67),Vector3(4.57,.374,4.37))
	block(Vector3(5.97,1.869,-5.67),Vector3(4.42,2.44,.18))
	for x in [3.85,8.09]:
		block(Vector3(x,1.869,-3.67),Vector3(.18,2.44,4.18))
	block(Vector3(4.785,1.869,-1.67),Vector3(2.05,2.44,.18))
	block(Vector3(7.505,1.869,-1.67),Vector3(1.35,2.44,.18))
	block(Vector3(6.32,2.83,-1.67),Vector3(1.02,.46,.18))
	block(Vector3(5.97,.53,-.988),Vector3(3.98,.17,1.22))
	block(Vector3(6.32,.410,-.242),Vector3(1.43,.18,.26))
	if OS.get_cmdline_user_args().has("--forest-visit-check"):
		print("QA CABIN architecture_batches=",architecture.get_child_count()," triangles=",architecture.triangle_count," open_width=1.02 floor_y=.65")

func cabin_before() -> void:
	var c:=Vector3(5.97,.55,-3.72)
	cuboid(rock,c+Vector3(0,-.19,0),Vector3(4.62,.56,4.29),Color(.63,.31,.62))
	cuboid(woods,c+Vector3(0,.01,0),Vector3(4.52,.18,4.25),Color("#bda783"))
	var endgrain:=surface(6,Color("#97744c"))
	var iron:=surface(7,Color("#4e625e"))
	var millwork:=surface(3,Color("#8d7558"))
	# Shot-specific detail lives on top of the existing collision footprint.
	for i in 11:
		var y:=.17+i*.227
		for px in [-2.33,2.33]:
			for pz in [-2.,2.]:
				log_cap(endgrain,c+Vector3(px,y,pz),Vector3(signf(px),0,0),.125)
		for pz in [-2.20,2.20]:
			for px in [-2.18,2.18]:
				log_cap(endgrain,c+Vector3(px,y,pz),Vector3(0,0,signf(pz)),.120)
	# Real courses, timber end grain, rafters and porch. Exterior specimen, not a traversable interior.
	for i in 11:
		var y:=.17+i*.227
		for u in [-2.0,2.0]:
			pole(woods,c+Vector3(-2.33,y,u),c+Vector3(2.33,y,u),.132,.124,9,Color("#cbbb97")*rng.randf_range(.8,1.13))
		for u in [-2.18,2.18]:
			pole(woods,c+Vector3(u,y,-2.20),c+Vector3(u,y,2.20),.127,.121,9,Color("#cbbb97")*rng.randf_range(.8,1.13))
	# Weathered cedar, mismatched overlapping shingles and capping.
	for s in [-1.,1.]:
		var sx:=float(s)
		var angle:=-sx*.48
		var basis:=Basis(Vector3.BACK,angle)
		cuboid(roof,c+Vector3(sx*1.32,3.11,0.),Vector3(3.00,.135,5.14),Color("#ab9175"),basis)
		for j in 6:
			var x:=sx*(.22+j*.44)
			var y:=3.80-absf(x)*.52
			for i in 16:
				var z:=-2.53+i*.324+(.10 if j%2 else 0.)
				cuboid(roof,c+Vector3(x+rng.randf_range(-.02,.02),y+rng.randf_range(-.015,.014),z),Vector3(.53,.038,.314),Color("#a78d72")*rng.randf_range(.67,1.19),basis)
	for s in [-1.,1.]:
		tri(woods,c+Vector3(-2.17,2.55,2.025*float(s)),c+Vector3(0,3.78,2.025*float(s)),c+Vector3(2.17,2.55,2.025*float(s)),Color("#ba9e7d"))
	cuboid(roof,c+Vector3(0,3.84,0),Vector3(.17,.12,5.16),Color("#997b61"))
	# Dark reveals lie just forward of solid log walls, dyed glass behind timber muntins.
	var glass:=surface(5,Color("#697775"))
	cuboid(roof,c+Vector3(.35,1.03,2.150),Vector3(.91,1.81,.069),Color("#665546"))
	for i in 6:
		var xx:=.35+(i-2.5)*.129
		cuboid(millwork,c+Vector3(xx,1.03,2.192),Vector3(.121,1.75,.035),Color("#af9276")*lerpf(.82,1.07,float(i%3)/2.))
	for h in [.46,1.61]:
		cuboid(roof,c+Vector3(.35,h,2.217),Vector3(.82,.076,.032))
	for x in [-.118,.818]:
		cuboid(woods,c+Vector3(x,1.04,2.201),Vector3(.089,1.90,.094),Color("#b39d84"))
	cuboid(woods,c+Vector3(.35,1.98,2.203),Vector3(1.025,.092,.11),Color("#b9a389"))
	cuboid(iron,c+Vector3(.61,1.06,2.228),Vector3(.059,.149,.035))
	cuboid(iron,c+Vector3(.57,1.09,2.255),Vector3(.121,.028,.050))
	for h in [.46,1.61]:
		cuboid(iron,c+Vector3(.003,h,2.242),Vector3(.165,.057,.029))
	for z in [Vector3(-1.34,1.49,2.155),Vector3(1.48,1.49,2.155)]:
		cuboid(roof,c+z+Vector3(0,0,.005),Vector3(.92,.84,.070),Color("#bba187"))
		cuboid(glass,c+z+Vector3(0,0,.044),Vector3(.75,.68,.022),Color("#c8beae"))
		for dx in [-.435,.435]:
			cuboid(millwork,c+z+Vector3(dx,0,.061),Vector3(.115,.91,.087),Color("#c6b397"))
		for dy in [-.390,.395]:
			cuboid(millwork,c+z+Vector3(0,dy,.060),Vector3(.835,.092,.088),Color("#c6b397"))
		cuboid(roof,c+z+Vector3(0,.005,.048),Vector3(.059,.73,.059))
		cuboid(roof,c+z+Vector3(0,.011,.051),Vector3(.81,.045,.061))
		cuboid(woods,c+z+Vector3(0,-.39,.064),Vector3(.94,.072,.17),Color("#ad8d5d"))
	cuboid(woods,c+Vector3(0,-.02,2.63),Vector3(3.98,.17,1.22))
	for x in [-1.83,1.83]:
		cuboid(woods,c+Vector3(x,1.11,3.14),Vector3(.143,2.24,.16))
	cuboid(roof,c+Vector3(0,2.285,2.65),Vector3(4.30,.10,1.38),Color("#ac8f77"))
	for i in 9:
		cuboid(millwork,c+Vector3(-1.9+i*.47,2.205,2.65),Vector3(.078,.082,1.34),Color("#9b836a"))
	for x in [-1.83,1.83]:
		var sign_:=signf(x)
		var from:=c+Vector3(x,1.95,3.14)
		var to:=c+Vector3(x-sign_*.34,2.25,3.14)
		pole(millwork,from,to,.060,.056,6,Color("#b49a7b"))
	# Chimney flashing, staggered rubble and a weather cap add roof silhouette.
	cuboid(rock,c+Vector3(-1.25,3.57,-.77),Vector3(.49,1.38,.51),Color(.55,.30,.47))
	cuboid(rock,c+Vector3(-1.25,4.29,-.77),Vector3(.58,.090,.61),Color(.65,.25,.54))
	for j in 9:
		var height:=3.03+j*.136
		cuboid(rock,c+Vector3(-1.245,height,-.506),Vector3(.51,.106,.078),Color(.48+float(j%3)*.08,.31,.52))
	cuboid(woods,c+Vector3(.26,-.19,3.32),Vector3(1.02,.15,.30))
	block(c+Vector3(0,1.26,0),Vector3(4.60,2.86,4.22))
	block(c+Vector3(0,-.02,2.65),Vector3(3.98,.17,1.21))

func log_cap(mat:Material,at:Vector3,out:Vector3,r:float) -> void:
	var u:=out.cross(Vector3.UP).normalized()
	var v:=Vector3.UP
	var center:=at+out*.003
	for i in 9:
		var a:=i*TAU/9.
		var b:=(i+1)*TAU/9.
		var f:=Vector2(cos(a),sin(a))
		var g:=Vector2(cos(b),sin(b))
		tri(mat,center,center+r*(u*f.x+v*f.y),center+r*(u*g.x+v*g.y),Color.WHITE,Vector2(.5,.5),f*.5+Vector2(.5,.5),g*.5+Vector2(.5,.5))

func footbridge() -> void:
	var z:=1.80
	var center:=channel(z)
	var reach:=half_channel(z)+.40
	# Two buried stone shoes visibly load the slopes; the bridge walk collider stays unchanged.
	for side in [-1.,1.]:
		var foot:=center+float(side)*(reach-.13)
		var toe:=foot-float(side)*.22
		var bottom:=minf(terrain_y(toe,z-.41),terrain_y(toe,z+.41))-.16
		var crown:=.355
		for course in 2:
			var span:=lerpf(.56,.48,float(course))
			var height:=(crown-bottom)*.5
			var y:=bottom+(float(course)+.5)*height
			for tile in 3:
				var depth:=1.29/3.
				var jitter:=.018*sin(float(tile*7+course*11)+float(side))
				cuboid(rock,Vector3(foot+jitter,y,z+(float(tile)-1.)*depth),Vector3(span,height*.998,depth-.012),Color(.45+float(tile)*.06,.35+float(course)*.07,.48))
		cuboid(roof,Vector3(foot,.368,z),Vector3(.52,.084,1.26),Color("#5d5144"))
	for s in [-1.,1.]:
		cuboid(roof,Vector3(center,.343,z+float(s)*.397),Vector3(reach*2.-.10,.099,.112),Color("#77604a"))
	for i in 20:
		var x:=center-reach+(i+.5)*2.*reach/20.
		cuboid(woods,Vector3(x,.428,z),Vector3((reach*.10)-.007,.087,1.19),Color("#c0a583")*rng.randf_range(.83,1.14))
	for sign_ in [-1.,1.]:
		var s:=float(sign_)
		for x in [center-reach+.08,center+reach-.08]:
			cuboid(woods,Vector3(x,.72,z+s*.63),Vector3(.105,.64,.122),Color("#b58454"))
		cuboid(woods,Vector3(center,1.05,z+s*.63),Vector3(reach*2.,.088,.099),Color("#b58454"))
		block(Vector3(center,.79,z+s*.63),Vector3(reach*2.,.63,.073))
	block(Vector3(center,.408,z),Vector3(reach*2.,.122,1.19))

func spruce(at:Vector3,height:float,radius:float,shade:float,far:=false) -> void:
	tree_count+=1
	var seed:=fposmod(at.x*3.721+at.z*2.345,TAU)
	var lean:=Vector3(sin(seed),0.,cos(seed))
	var bend:=lean*(.16+radius*.19)
	var bulk:=.15*radius
	var stump:=at+Vector3.UP*height*.22+bend*.19
	var rib:=at+Vector3.UP*height*.58+bend*.42
	var top:=at+Vector3.UP*height+bend
	pole(bark,at-Vector3.UP*.10,stump,bulk*1.33,bulk*.84,8,Color("#a28e69"))
	pole(bark,stump,rib,bulk*.84,bulk*.51,7,Color("#9b8368"))
	pole(bark,rib,top,bulk*.51,.014,6,Color("#9d8269"))
	if not far:
		for i in 4:
			var a:=seed+i*1.77
			var end:=at+Vector3(cos(a)*bulk*3.7,sin(i*2.2)*.035,sin(a)*bulk*3.8)
			end.y=terrain_y(end.x,end.z)-.015
			pole(bark,at+Vector3.UP*bulk*.72,end,bulk*.48,.012,5,Color("#937f62"))
	var layers:=6 if far else 9
	var low:=lerpf(.24,.44,shade)
	var high:=lerpf(.94,.991,1.-shade)
	for i in layers:
		var f:=float(i)/float(layers-1)
		var h:=height*lerpf(low,high,f)+(1.-f)*sin(seed+i*3.73)*height*.054
		var cycle:=(.82+.21*sin(seed+i*1.9))*(1.11-.24*absf(sin(seed*.47+i*.66)))
		var r:=radius*(1.-pow(f,.82)*.83)*cycle
		var origin:=at+Vector3.UP*h+bend*f
		var branches:=6 if far else (8 + (i%3))
		for j in branches:
			var alpha:=seed+i*2.399+j*TAU/branches+.17*sin(j*4.43+seed)
			var az:=Vector3(cos(alpha),0.,sin(alpha))
			var side:=Vector3(-az.z,0.,az.x)
			var radial:float=(.78+.25*sin(seed+j*3.1+i*1.9))*(1.+.24*az.dot(lean))
			var tip:=origin+az*r*radial+Vector3.DOWN*r*(.08+.31*absf(sin(j*2.19+seed)))
			var color:=Color(.42+.26*shade,.56+.20*shade,.32+.14*shade,.91)*( .87+.16*sin(seed+alpha*2.2+i))
			if needles:
				photo_sprig(origin,tip,az,side.rotated(az,.12+.36*sin(seed+j*2.41)),r*.71,color,j%2==0)
				if not far or (i<3 and j%2==0):
					var index:=0
					for lean_ in [-1.,1.]:
						var sign_:=float(lean_)
						var joint:=origin.lerp(tip,.24+float(index)*.16)
						var end:=joint.lerp(tip,.74)+side*sign_*r*.42+Vector3.UP*r*(.079+.11*absf(sin(alpha*2.7+i)))
						var direction:=(end-joint).normalized()
						var tilted:=Vector3(-direction.z,0.,direction.x).normalized().rotated(direction,sign_*.79)
						photo_sprig(joint,end,direction,tilted,r*.41,color*.92,sign_>0.)
						index+=1
			else:
				needle_spray(origin,tip,az,side,r,color)
	if not far and at.z>-8.5 and absf(at.x)<8.3:
		block(at+Vector3.UP*1.24,Vector3(radius*.30,2.5,radius*.30))


func photo_sprig(stem:Vector3,tip:Vector3,along:Vector3,right:Vector3,width:float,color:Color,alternate:bool) -> void:
	var pivot:=.66 if alternate else .57
	var a:=stem-along*.06-right*width*pivot
	var b:=stem-along*.06+right*width*(1.-pivot)
	var c:=tip+right*width*.52
	var d:=tip-right*width*.48
	var left:=.525 if alternate else .025
	var high:=left+.45
	tri(needles,a,b,c,color,Vector2(left,.962),Vector2(high,.962),Vector2(high,.038))
	tri(needles,a,c,d,color,Vector2(left,.962),Vector2(high,.038),Vector2(left,.038))
	scanned_needle_cards+=1

func needle_spray(root_:Vector3,tip:Vector3,az:Vector3,right:Vector3,r:float,tint:Color) -> void:
	# Near branches are split into radial fine sprays; no solid fans up close.
	var thin:=r*.013
	quad(leaf,root_-right*thin,root_+right*thin,tip+right*thin*.37,tip-right*thin*.37,tint*.60)
	for j in range(1,6):
		var f:=j*.16
		var p:=root_.lerp(tip,f)
		var reach:=r*(.085+.27*sin(PI*f))
		for sign_ in [-1.,1.]:
			var side:=float(sign_)
			var twig_dir:=(az*.55+right*side).normalized()
			var end:=p+twig_dir*reach+Vector3.UP*reach*.30
			var v:=Vector3(-twig_dir.z,0.,twig_dir.x)
			var waist:=p.lerp(end,.48)
			var branch_tint:=tint*lerpf(.82,1.12,.5+.5*sin(root_.x*8.9+root_.z*3.7+j*1.88+side))
			tri(leaf,p,waist+v*reach*.13,end,branch_tint)
			tri(leaf,p,end,waist-v*reach*.14+Vector3.UP*reach*.06,branch_tint*.88)
			for k in 2:
				var w:=.25+k*.33
				var start:=p.lerp(end,w)
				var take:=reach*(.29-.046*k)
				var needle:=start+v*side*take+twig_dir*take*.48+Vector3.UP*take*.50
				tri(leaf,start,start+twig_dir*take*.34,needle,branch_tint*.96)
				var other:=start-v*side*take*.86+twig_dir*take*.57-Vector3.UP*take*.21
				tri(leaf,start,other,start+twig_dir*take*.30,branch_tint*.80)

func fern(at:Vector3,size_:float) -> void:
	for i in 7:
		var a:=i*2.399+rng.randf_range(-.26,.26)
		var horizontal:=Vector3(cos(a),0.,sin(a))
		var side:=Vector3(-horizontal.z,0.,horizontal.x)
		var old:=at
		for j in range(1,7):
			var f:=j/6.
			var p:=at+horizontal*size_*f*.76+Vector3.UP*size_*(.56*sin(2.12*f))
			tri(leaf,old-side*.008,old+side*.008,p,Color("#759457"))
			if j>1:
				var r:=size_*(.062+.20*sin(PI*f))
				for sign_ in [-1.,1.]:
					var branch:=side*float(sign_)
					var end:=p+horizontal*r*.36+branch*r
					var fold:=p.lerp(end,.48)+Vector3.UP*r*.20
					var green:=Color("#719343").lerp(Color("#9aa75d"),f*.69)*rng.randf_range(.76,1.1)
					tri(leaf,p,fold-horizontal*r*.32,end,green)
					tri(leaf,p,end,fold+horizontal*r*.28,green*.89)
			old=p

func grove() -> void:
	# Keep one opening over the creek. Cluster by depth instead of lining up the trunks.
	for point in [Vector2(-3.17,7.42),Vector2(-4.49,4.37),Vector2(-6.84,6.35),Vector2(-4.74,11.04),Vector2(-4.52,-.42),Vector2(-7.14,-3.83),Vector2(7.62,9.78),Vector2(9.05,5.73),Vector2(9.72,3.08),Vector2(11.36,-1.86),Vector2(10.98,-7.88)]:
		var size_:=rng.randf_range(1.59,2.52)
		spruce(Vector3(point.x,terrain_y(point.x,point.y)-.09,point.y),rng.randf_range(8.5,12.7),size_,rng.randf_range(.24,.73))
	for group in [[-6.8, -2.5, 2.54, 3.63, 20],[-7.8,5.3,2.58,5.30,22],[8.1,-8.3,2.82,4.8,21],[9.6,6.0,1.4,3.55,17],[-2.,-12.0,7.8,3.07,27]]:
		for i in int(group[4]):
			var x:float=group[0]+rng.randf_range(-1.,1.)*group[2]
			var z:float=group[1]+rng.randf_range(-1.,1.)*group[3]
			if absf(x-channel(z))<half_channel(z)+.74 and z>-11.1:continue
			if x>1.18 and x<10.78 and z>-7.82 and z<1.01:continue
			if x>1. and x<7.71 and z>-6.2:continue
			var h:=rng.randf_range(3.95,9.9)
			spruce(Vector3(x,terrain_y(x,z)-.072,z),h,rng.randf_range(.92,1.89)*lerpf(.82,1.10,h/10.),rng.randf())
	for i in 38:
		var z:=rng.randf_range(-9.8,11.8)
		var side:=1. if i%2==0 else -1.
		var x:=channel(z)+side*(half_channel(z)+rng.randf_range(.48,2.08))
		if absf(z-1.8)<1.04 or (x>1.25 and x<3.65 and z>1.5):continue
		fern(Vector3(x,terrain_y(x,z),z),rng.randf_range(.23,.57))


func add_habitat_scan(asset:PackedScene,at:Vector3,size_:float,yaw:float,label_:String,variant:=-1) -> void:
	var item:Node3D=asset.instantiate()
	if variant>=0:
		var pieces:=item.find_children("*","MeshInstance3D",true,false)
		if not pieces.is_empty():
			var origin:MeshInstance3D=pieces[variant%pieces.size()]
			var single:=model(label_,origin.mesh,null,true)
			single.position=at
			single.rotation.y=yaw
			single.scale=Vector3.ONE*size_
		item.free()
		return
	item.name=label_
	add_child(item)
	item.position=at
	item.rotation.y=yaw
	item.scale=Vector3.ONE*size_
	for mesh:MeshInstance3D in item.find_children("*","MeshInstance3D",true,false):
		mesh.gi_mode=GeometryInstance3D.GI_MODE_DISABLED

func habitat_details() -> void:
	const FERN_PATH:="res://forest/wild_fern.glb"
	var scan:PackedScene=load(FERN_PATH) if ResourceLoader.exists(FERN_PATH) else null
	var plots:=[Vector2(-2.85,8.34),Vector2(-4.10,7.11),Vector2(-3.15,5.68),Vector2(-4.30,3.36),Vector2(-4.23,-.70),Vector2(-5.45,-2.12),Vector2(-4.82,-5.00),Vector2(3.77,7.92),Vector2(4.73,6.60),Vector2(5.65,5.20),Vector2(6.80,3.55),Vector2(8.20,2.17),Vector2(8.79,.21),Vector2(1.09,-4.78),Vector2(.86,-6.92)]
	for i in plots.size():
		var q:Vector2=plots[i]
		var ground_:=terrain_y(q.x,q.y)
		if scan:
			add_habitat_scan(scan,Vector3(q.x,ground_-.047,q.y),rng.randf_range(.58,1.17),rng.randf_range(-PI,PI),"FernScan%d"%i,i)
		else:
			fern(Vector3(q.x,ground_,q.y),rng.randf_range(.49,.85))
	# Frame the route in deliberate banks, not random single blades in the dirt.
	for q:Vector2 in [Vector2(4.41,8.71),Vector2(4.60,7.29),Vector2(5.37,7.06),Vector2(5.29,6.11),Vector2(6.38,5.39),Vector2(6.89,4.29),Vector2(7.75,3.06),Vector2(8.44,2.34),Vector2(8.74,1.33),Vector2(9.13,.25),Vector2(9.00,-.53),Vector2(-2.96,7.82),Vector2(-3.38,5.44),Vector2(-4.03,4.18)]:
		var hue:=posmod(floori(q.x*38.+q.y*26.),3)
		for j in 3:
			var shift:=q+Vector2(float(j-1)*.165,float((j+1)%3)*.138-.10)
			woodland_grass(Vector3(shift.x,terrain_y(shift.x,shift.y)-.026,shift.y),.28+float(j)*.10,hue)
	for i in 141:
		var z:=rng.randf_range(-9.8,11.6)
		var x:=rng.randf_range(-9.8,9.65)
		var by_water:=absf(x-channel(z))-half_channel(z)
		var path:float=absf(x-trail_axis(z))
		if by_water<.39 or path<1.2 or (z<-.91 and z>-6.42 and x>3.5 and x<8.9):continue
		if absf(x-4.15)<.88 and absf(z-3.45)<.91:continue
		if rng.randf()<.41 and by_water>2.15:continue
		woodland_grass(Vector3(x,terrain_y(x,z)-.009,z),rng.randf_range(.18,.53),i%3)
	if hazel:
		for c in [Vector2(-5.30,5.81),Vector2(-4.30,8.88),Vector2(-6.82,1.35),Vector2(8.42,4.14),Vector2(9.03,.45),Vector2(-4.66,-6.10),Vector2(1.7,-7.82)]:
			woodland_hazel(Vector3(c.x,terrain_y(c.x,c.y),c.y),rng.randf_range(.54,1.18))
	for spec in [["fallen_pine.glb",Vector2(-4.64,4.31),.89,.81],["rooted_stump.glb",Vector2(4.98,7.56),.83,.39],["rooted_stump.glb",Vector2(-5.06,-1.70),.75,-1.4]]:
		var path:String="res://forest/"+str(spec[0])
		if ResourceLoader.exists(path):
			var q:Vector2=spec[1]
			var source:PackedScene=load(path)
			add_habitat_scan(source,Vector3(q.x,terrain_y(q.x,q.y)-.087,q.y),spec[2],spec[3],"ScannedHabitat")

func woodland_hazel(at:Vector3,size_:float) -> void:
	for i in 7:
		var angle:=i*2.399+rng.randf_range(-.26,.25)
		var direction:=Vector3(cos(angle),0.,sin(angle))
		var side:=Vector3(-direction.z,0.,direction.x)
		var stem:=at+direction*size_*.37+Vector3.UP*size_*rng.randf_range(.42,.81)
		pole(bark,at,stem,size_*.025,.006,5,Color("#8b7961"))
		for j in 2:
			var base:=at.lerp(stem,.54+.18*j)
			var term:=stem+direction*size_*(.42+.19*j)+Vector3.UP*size_*(.16+.12*j)
			var tilt:=side.rotated(direction,.58 if j%2==0 else -.67)
			var extent:=tilt*size_*(.29+.06*j)
			var color:=Color("#b2b67a")*rng.randf_range(.78,1.06)
			tri(hazel,base-extent,base+extent,term+extent,color,Vector2(0,1),Vector2.ONE,Vector2.RIGHT)
			tri(hazel,base-extent,term+extent,term-extent,color,Vector2(0,1),Vector2.RIGHT,Vector2.ZERO)

func woodland_grass(at:Vector3,tall:float,variant:int) -> void:
	var pal:Color=[Color("#5e7141"),Color("#7c7446"),Color("#73804b")][variant]
	var count:=9 if variant==1 else 13
	for i in count:
		var a:=i*2.399+rng.randf_range(-.24,.25)
		var direction:=Vector3(cos(a),0.,sin(a))
		var side:=Vector3(-direction.z,0.,direction.x)
		var f:=rng.randf_range(.47,1.25)
		var old:=at+direction*rng.randf_range(.032,.145)
		old.y=terrain_y(old.x,old.z)-.021
		var how_wide:=tall*rng.randf_range(.031,.058)
		var end:=old+direction*tall*rng.randf_range(.40,.72)+Vector3.UP*tall*f
		var bend:=old.lerp(end,.46)+Vector3.UP*tall*.22
		var edge:=side*how_wide
		var tint:=pal*lerpf(.71,1.13,f*.63)
		tri(leaf,old-edge*.67,old+edge*.67,bend+edge,tint)
		tri(leaf,old-edge*.67,bend+edge,bend-edge,tint*.82)
		tri(leaf,bend-edge,bend+edge,end,tint*1.04)

func distant_y(x:float,z:float) -> float:
	var near:=terrain_y(clampf(x,-10.95,11.74),clampf(z,-15.53,12.46))
	var outward:=maxf(maxf(-11.-x,x-11.8),maxf(-15.6-z,z-12.5))
	var profile:=smoothstep(-.37,7.2,outward)
	var wave:=.60+sin(x*.21+z*.16)*.39+.57*noise.get_noise_2d(x*.41,z*.45)
	var screen:=1.34 if z< -16. else 1.16
	return lerpf(near,maxf(.24,screen+1.49*wave),profile)

func distant_woodland() -> void:
	# Gently rising exterior relief masks the exposed terrain edge without stalling
	# the player against a visual cliff or adding collision to the nonplayable skirt.
	var far_soil:=surface(0,Color("#78815e"))
	for band:Rect2 in [Rect2(-22.,-28.,44.,12.49),Rect2(-22.,-15.52,11.13,31.),Rect2(11.66,-15.52,12.54,31.),Rect2(-10.87,12.36,22.53,10.10)]:
		var slices:=ceili(band.size.x/.73)
		var rows:=ceili(band.size.y/.81)
		for i in slices:
			for j in rows:
				var a:=band.position+Vector2(i*band.size.x/slices,j*band.size.y/rows)
				var b:=band.position+Vector2((i+1)*band.size.x/slices,(j+1)*band.size.y/rows)
				var s:=Vector3(a.x,distant_y(a.x,a.y)-.034,a.y)
				var t:=Vector3(b.x,distant_y(b.x,a.y)-.034,a.y)
				var u:=Vector3(b.x,distant_y(b.x,b.y)-.034,b.y)
				var v:=Vector3(a.x,distant_y(a.x,b.y)-.034,b.y)
				var tone:=Color(.60,rng.randf_range(.60,.77),0.,.97)
				tri(far_soil,s,t,u,tone,a*.34,Vector2(b.x,a.y)*.34,b*.34)
				tri(far_soil,s,u,v,tone,a*.34,b*.34,Vector2(a.x,b.y)*.34)
	for i in 39:
		var x:=rng.randf_range(-18.5,20.0)
		var z:=rng.randf_range(-25.3,-15.8)
		if i>24:
			x=rng.randf_range(12.72,21.8)*(1. if i%3 else -1.)
			z=rng.randf_range(-16.1,9.8)
		spruce(Vector3(x,distant_y(x,z)-.12,z),rng.randf_range(6.8,12.4),rng.randf_range(.84,1.90),rng.randf_range(.05,.69),true)

func downstream_bend() -> void:
	# The visible channel dives behind a low rock roll at the playable boundary.
	# From bridge/return angles there is solid wooded terrain, not a straight sky/ocean cut.
	var center:=channel(12.48)
	for i in 6:
		var shift:=float(i)-2.55
		var x:=center+shift*.49
		var near:=absf(shift)
		var z:=12.36+.26*cos(shift*1.7)+near*.15
		var dims:=Vector3(.43+.074*near,.31+.078*near,.68)*rng.randf_range(.90,1.13)
		boulder(Vector3(x,terrain_y(x,12.43)+dims.y*.20,z),dims,.84)
	for i in 16:
		var x:=rng.randf_range(-9.92,10.14)
		var z:=rng.randf_range(13.42,21.38)
		if i<5:
			x=lerpf(-5.8,5.0,float(i)/4.)+rng.randf_range(-.35,.38)
			z=14.05+rng.randf_range(-.38,1.09)
		spruce(Vector3(x,distant_y(x,z),z),rng.randf_range(5.7,10.9),rng.randf_range(.97,1.66),rng.randf_range(.06,.61),true)

func boundaries() -> void:
	for x in [-10.73,11.55]:
		block(Vector3(x,1.76,-1.7),Vector3(.27,6.,27.50))
	for z in [-15.34,12.13]:
		block(Vector3(.37,1.76,z),Vector3(22.20,6.,.28))

func make_exit() -> void:
	var p:=EXIT-ORIGIN
	block(p,Vector3(.82,.45,.24),"forest_exit")
	exit_gateway=preload("res://forest/forest_gateway.gd").new()
	exit_gateway.name="ForestReturnLight"
	exit_gateway.position=p
	exit_gateway.rotation.y=-PI*.5
	add_child(exit_gateway)

func lighting() -> void:
	view_environment=Environment.new()
	view_environment.background_mode=Environment.BG_SKY
	var sky:=Sky.new()
	var dome:=ProceduralSkyMaterial.new()
	dome.sky_top_color=Color("#839a9e")
	dome.sky_horizon_color=Color("#cfd5bc")
	dome.ground_bottom_color=Color("#435343")
	dome.ground_horizon_color=dome.sky_horizon_color
	dome.sun_angle_max=13.
	sky.sky_material=dome
	var photo:="res://forest/deep_forest_sky.hdr"
	if ResourceLoader.exists(photo):
		var forest_sky:=PanoramaSkyMaterial.new()
		forest_sky.panorama=load(photo)
		sky.sky_material=forest_sky
		view_environment.sky_rotation=Vector3(0.,-1.10,0.)
		view_environment.background_energy_multiplier=.63
	sky.radiance_size=Sky.RADIANCE_SIZE_128
	view_environment.sky=sky
	view_environment.tonemap_mode=Environment.TONE_MAPPER_AGX
	view_environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	view_environment.ambient_light_color=Color("#bdc6ad")
	view_environment.ambient_light_energy=.58
	view_environment.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	view_environment.fog_enabled=true
	view_environment.fog_density=.013
	view_environment.fog_light_color=Color("#a1b19b")
	view_environment.fog_light_energy=.55
	view_environment.fog_sun_scatter=.17
	view_environment.fog_sky_affect=.13
	view_environment.ssao_enabled=true
	view_environment.ssao_radius=.52
	view_environment.ssao_intensity=1.09
	local_sun=DirectionalLight3D.new()
	local_sun.rotation_degrees=Vector3(-49.,-38.,0.)
	local_sun.light_color=Color("#ffe1b6")
	local_sun.light_energy=1.68
	local_sun.light_angular_distance=1.20
	local_sun.shadow_enabled=true
	local_sun.directional_shadow_max_distance=35.
	local_sun.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
	local_sun.shadow_normal_bias=.70
	add_child(local_sun)
