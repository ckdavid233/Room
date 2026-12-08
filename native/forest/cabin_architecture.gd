extends Node3D
## Small wet-climate timber cabin. Metre units, re-used photographic CC0 lumber.
## The open architectural shell stays separate from the playable door and furnishings.
const WOOD_COLOR=preload("res://forest/cabin_plank.webp")
const WOOD_NORMAL=preload("res://forest/cabin_plank_normal.webp")
const STONE_COLOR=preload("res://forest/trail_light_stone.webp")
const STONE_NORMAL=preload("res://forest/trail_light_stone_normal.webp")
const GLASS=preload("res://forest/cabin_glass.gdshader")
const CENTER_X:=5.97
const CENTER_Z:=-3.72
const FRONT:=-1.58
const BACK:=-5.76
const LEFT:=3.76
const RIGHT:=8.18
const FLOOR_Y:=.65
const EAVE_Y:=3.06
const DOOR_L:=5.81
const DOOR_R:=6.83
const DOOR_TOP:=2.60
const FRONT_WINDOWS:=[4.67,7.56]
const WINDOW_HALF:=.40
const WINDOW_LO:=1.50
const WINDOW_HI:=2.30
var batches:Dictionary={}
var wood:StandardMaterial3D
var stone:StandardMaterial3D
var metal:StandardMaterial3D
var glaze:ShaderMaterial
var random:=RandomNumberGenerator.new()
var triangle_count:=0

func build() -> void:
	name="CabinArchitecture"
	random.seed=36017
	wood=finish(WOOD_COLOR, WOOD_NORMAL, .82, .0, .48)
	stone=finish(STONE_COLOR, STONE_NORMAL, .80, .0, .41)
	metal=finish(null,null,.59,.62,.0)
	glaze=ShaderMaterial.new()
	glaze.shader=GLASS
	footing()
	envelope()
	roofing()
	porch()
	for material in batches:
		var st:SurfaceTool=batches[material]
		st.generate_tangents()
		st.index()
		var instance:=MeshInstance3D.new()
		instance.name=["TimberShell","Stonework","SheetMetal","WindowGlass"][[wood,stone,metal,glaze].find(material)]
		instance.mesh=st.commit()
		instance.material_override=material
		if material==glaze:
			instance.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(instance)
	batches.clear()

func finish(diffuse:Texture2D, normal_map:Texture2D, rough:float, metallic_:float, strength:float) -> StandardMaterial3D:
	var value:=StandardMaterial3D.new()
	value.vertex_color_use_as_albedo=true
	value.vertex_color_is_srgb=true
	value.albedo_texture=diffuse
	value.normal_enabled=normal_map!=null
	value.normal_texture=normal_map
	value.normal_scale=strength
	value.roughness=rough
	value.metallic=metallic_
	value.metallic_specular=.37
	value.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return value

func face(m:Material, a:Vector3,b:Vector3,c:Vector3,d:Vector3, tint:Color, uv:Array[Vector2]) -> void:
	if not batches.has(m):
		var fresh:=SurfaceTool.new()
		fresh.begin(Mesh.PRIMITIVE_TRIANGLES)
		batches[m]=fresh
	var st:SurfaceTool=batches[m]
	var points:=[a,b,c,d]
	var n:=(c-a).cross(b-a).normalized()
	for i in [0,1,2,0,2,3]:
		st.set_color(tint.lightened(.39) if m==wood else tint)
		st.set_uv(uv[i])
		st.set_normal(n)
		st.add_vertex(points[i])
	triangle_count+=2

func grain(p:Vector3, axis:int) -> Vector2:
	# The upstream scan has vertical fibre and nine upright 110-px boards.
	# A board's transverse UV is cropped within that individual plank rather than
	# letting nine unrelated seams travel across every modeled course.
	if axis==0:return Vector2(p.y+p.z*.40,p.x)
	if axis==1:return Vector2(p.x+p.z*.42,p.y)
	return Vector2(p.x+p.y*.39,p.z)

func box(m:Material,p:Vector3,s:Vector3,tint:Color,axis:=0,rot:=Basis.IDENTITY,lap:=0.) -> void:
	if minf(minf(s.x,s.y),s.z)<.002:return
	var corners: Array[Vector3]=[]
	for signs in [Vector3(-1,1,-1),Vector3(1,1,-1),Vector3(1,1,1),Vector3(-1,1,1),Vector3(-1,-1,-1),Vector3(1,-1,-1),Vector3(1,-1,1),Vector3(-1,-1,1)]:
		var local:Vector3=signs*s*.5
		if lap!=0. and signs.y<0. and signs.z>0.:local.z+=lap
		corners.append(local)
	var plank:=float(random.randi_range(0,8))
	var phase:=random.randf()
	for ids in [[0,1,2,3],[7,6,5,4],[0,4,5,1],[1,5,6,2],[2,6,7,3],[3,7,4,0]]:
		var points:Array[Vector3]=[]
		var uv:Array[Vector2]=[]
		for idx in ids:
			var local:=corners[idx]
			points.append(p+rot*local)
			if m==wood:
				var g:=grain(local,axis)
				var width:=maxf(.008, maxf(absf(grain(s*.5,axis).x),absf(grain(s*Vector3(.5,-.5,.5),axis).x)))
				uv.append(Vector2((plank+.5)/9. + g.x/width*.043,phase+g.y*.52))
		if m!=wood or absf((uv[1]-uv[0]).cross(uv[2]-uv[0]))<.000001:
			var distance_u:=points[0].distance_to(points[3])*.89
			var distance_v:=points[0].distance_to(points[1])*.89
			uv.assign([Vector2(phase,phase),Vector2(phase,phase+distance_v),Vector2(phase+distance_u,phase+distance_v),Vector2(phase+distance_u,phase)])
		face(m,points[0],points[1],points[2],points[3],tint,uv)

func trim(p:Vector3,s:Vector3,axis:=1,rot:=Basis.IDENTITY) -> void:
	box(wood,p,s,Color("#c9aa80"),axis,rot)

func envelope() -> void:
	# Ventilated overlapping cedar over a darker backing, physically cut around
	# openings rather than pasting a fake window texture onto an opaque wall.
	for side in 4:
		var angled:=side==2 or side==3
		var span_lo:=BACK if angled else LEFT
		var span_hi:=FRONT if angled else RIGHT
		var location:=FRONT-.09 if side==0 else (BACK+.09 if side==1 else (LEFT+.09 if side==2 else RIGHT-.09))
		var turn:=Basis(Vector3.UP, [0.,PI,-PI*.5,PI*.5][side])
		for i in 14:
			var lo:=FLOOR_Y+i*.173
			var hi:=minf(lo+.173,EAVE_Y)
			var levels:Array[float]=[lo]
			for y in [WINDOW_LO,WINDOW_HI,DOOR_TOP]:
				if y>lo and y<hi:levels.append(y)
			levels.append(hi)
			for j in levels.size()-1:
				var low:=levels[j]
				var high:=levels[j+1]
				var breaks:Array=[[span_lo,span_hi]]
				if side==0:
					if low<DOOR_TOP:
						breaks=exclude_segment(breaks,DOOR_L,DOOR_R)
					if high>WINDOW_LO and low<WINDOW_HI:
						for x in FRONT_WINDOWS:
							breaks=exclude_segment(breaks,x-WINDOW_HALF,x+WINDOW_HALF)
				elif side==2 and high>WINDOW_LO and low<WINDOW_HI:
					breaks=exclude_segment(breaks,-3.63,-2.75)
				for span in breaks:
					var mid:=(float(span[0])+float(span[1]))*.5
					var width_:=float(span[1])-float(span[0])
					var at:=Vector3(location,(low+high)*.5,mid) if angled else Vector3(mid,(low+high)*.5,location)
					var tone:=Color("#a38362").lerp(Color("#68725a"),.28*(1.-smoothstep(.65,1.05,low)))
					box(wood,at,Vector3(width_,high-low,.18),tone*random.randf_range(.93,1.08),0,turn,.015)
		# Crown and sill have broad, real finish edges, with no timber across the doorway.
		var eave_at:=Vector3(location,EAVE_Y+.015,CENTER_Z-.02) if angled else Vector3(CENTER_X,EAVE_Y+.015,location)
		trim(eave_at,Vector3(span_hi-span_lo,.084,.24),0,turn)
	# Framed corners conceal the end-grain joins.
	for x in [LEFT,RIGHT]:
		for z in [BACK,FRONT]:
			trim(Vector3(x,1.84,z),Vector3(.125,2.42,.125))
	for x in [DOOR_L-.045,DOOR_R+.045]:
		trim(Vector3(x,1.625,FRONT+.012),Vector3(.085,1.95,.15))
	trim(Vector3((DOOR_L+DOOR_R)*.5,DOOR_TOP+.055,FRONT+.028),Vector3(1.20,.11,.17),0)
	box(metal,Vector3((DOOR_L+DOOR_R)*.5,DOOR_TOP+.122,FRONT+.061),Vector3(1.31,.019,.174),Color("#5a605a"))
	box(metal,Vector3((DOOR_L+DOOR_R)*.5,FLOOR_Y-.012,FRONT-.015),Vector3(1.02,.024,.31),Color("#575c57"))
	for x in FRONT_WINDOWS:
		window(Vector3(x,(WINDOW_LO+WINDOW_HI)*.5,FRONT),.8,.8,Basis.IDENTITY)
	window(Vector3(LEFT,(WINDOW_LO+WINDOW_HI)*.5,-3.19),.88,.8,Basis(Vector3.UP,-PI*.5))

func exclude_segment(spans:Array, low:float, high:float) -> Array:
	var out:Array=[]
	for span in spans:
		if span[0]<low:out.append([span[0],minf(span[1],low)])
		if span[1]>high:out.append([maxf(span[0],high),span[1]])
	return out

func window(p:Vector3,w:float,h:float,r:Basis) -> void:
	for x in [-w*.5-.025,w*.5+.025]:
		trim(p+r*Vector3(x,0,.015),Vector3(.081,h+.14,.17),1,r)
	for y in [-h*.5-.022,h*.5+.022]:
		trim(p+r*Vector3(0,y,.015),Vector3(w+.132,.080,.17),0,r)
	trim(p+r*Vector3(0,-h*.5-.054,.075),Vector3(w+.175,.048,.248),0,r)
	trim(p+r*Vector3(0,0,.009),Vector3(.036,h,.055),1,r)
	trim(p+r*Vector3(0,.068,.008),Vector3(w,.029,.055),0,r)
	box(metal,p+r*Vector3(0,h*.5+.071,.055),Vector3(w+.188,.019,.18),Color("#656d66"),0,r)
	var a:=p+r*Vector3(-w*.49,-h*.49,-.037)
	var b:=p+r*Vector3(-w*.49,h*.49,-.037)
	var c:=p+r*Vector3(w*.49,h*.49,-.037)
	var d:=p+r*Vector3(w*.49,-h*.49,-.037)
	face(glaze,a,b,c,d,Color.WHITE,[Vector2(0,0),Vector2(0,1),Vector2(1,1),Vector2(1,0)])

func chipped_stone(p:Vector3,s:Vector3,tint:Color,r:Basis) -> void:
	var x:=s.x*.5
	var y:=s.y*.5
	var edge:=minf(x*.23,y*.67)
	var ring:Array[Vector2]=[
		Vector2(-x+edge,-y), Vector2(-x,-y+edge), Vector2(-x,y-edge), Vector2(-x+edge,y),
		Vector2(x-edge,y), Vector2(x,y-edge), Vector2(x,-y+edge), Vector2(x-edge,-y)
	]
	var center:=p+r*Vector3(0,0,s.z*.55)
	var u0:=Vector2(random.randf(),random.randf())
	var edge_uv:Array[Vector2]=[Vector2(.1,.1),Vector2(.1,.24),Vector2(.25,.24),Vector2(.25,.1)]
	for i in 8:
		var a:=ring[i]
		var b:=ring[(i+1)%8]
		var v0:=p+r*Vector3(a.x*.87,a.y*.82,s.z*.53)
		var v1:=p+r*Vector3(b.x*.87,b.y*.82,s.z*.53)
		var deep0:=p+r*Vector3(a.x,a.y,-s.z*.5)
		var deep1:=p+r*Vector3(b.x,b.y,-s.z*.5)
		face(stone,v0,deep0,deep1,v1,tint*.93,edge_uv)
		# Emit one triangle instead of a degenerate triangle through the quad helper.
		var ma:=u0+Vector2(a.x,a.y)
		var mb:=u0+Vector2(b.x,b.y)
		var n:=(v1-center).cross(v0-center).normalized()
		var st:SurfaceTool=batches[stone]
		for j in 3:
			st.set_color(tint)
			st.set_normal(n)
			st.set_uv([u0,ma,mb][j])
			st.add_vertex([center,v0,v1][j])
		triangle_count+=1

func footing() -> void:
	box(stone,Vector3(CENTER_X,.385,CENTER_Z-.02),Vector3(4.68,.34,4.40),Color("#918b7c"))
	for row in 3:
		for side in 4:
			var long_:=side<2
			var r:=Basis(Vector3.UP,[0.,PI,-PI*.5,PI*.5][side])
			var start:=LEFT-.09 if long_ else BACK-.09
			var end:=RIGHT+.09 if long_ else FRONT+.07
			var p:=start
			while p<end-.07:
				var width_:=minf(end-p,random.randf_range(.26,.56))
				var y:=.28+row*.100+random.randf_range(-.012,.012)
				var face_at:=float([FRONT+.14,BACK-.17,LEFT-.12,RIGHT+.12][side])
				var at:=Vector3(p+width_*.5,y,face_at) if long_ else Vector3(face_at,y,p+width_*.5)
				var tint:=Color("#a6a096").lerp(Color("#718068"),random.randf_range(.04,.51) if row==0 else random.randf_range(.02,.22))
				chipped_stone(at,Vector3(width_-.010,random.randf_range(.084,.107),random.randf_range(.094,.149)),tint,r*Basis(Vector3.FORWARD,random.randf_range(-.021,.021)))
				p+=width_
	# Continuous sill cap and floorboards over stone. Making actual boards removes
	# the foundation's previous waffle-like top and keeps old finish elevation.
	box(stone,Vector3(CENTER_X,.565,CENTER_Z-.02),Vector3(4.70,.058,4.41),Color("#adb2a5"))
	for j in 30:
		var x:=LEFT+(j+.5)*(RIGHT-LEFT)/30.
		box(wood,Vector3(x,.615,(FRONT+BACK)*.5),Vector3((RIGHT-LEFT)/30.-.004,.070,FRONT-BACK+.05),Color("#cbaa86")*random.randf_range(.9,1.07),2)

func roofing() -> void:
	var x_half:=2.56
	var pitch:=.425
	var span:=sqrt(1.+pitch*pitch)*x_half
	for s in [-1.,1.]:
		var sign_:=float(s)
		var slope:=Basis(Vector3.BACK,atan(-sign_*pitch))
		var p:=Vector3(CENTER_X+sign_*x_half*.5,4.18-pitch*x_half*.5,CENTER_Z-.01)
		box(wood,p+Vector3(0,-.064,0),Vector3(span,.13,4.96),Color("#a08364"),2,slope)
		for j in 8:
			var v:=(j+.5)*span/8.-span*.5
			var sheet:=p+slope*Vector3(v,.041,0)
			var tint:=Color("#455555")*random.randf_range(.92,1.07)
			box(metal,sheet,Vector3(span/8.-.008,.024,5.02),tint,2,slope)
			box(metal,sheet+slope*Vector3(span/16.,.019,0),Vector3(.018,.033,5.04),Color("#536260"),2,slope)
		for z in [-2.52,2.52]:
			box(metal,p+slope*Vector3(0,-.037,z),Vector3(span+.054,.126,.055),Color("#4c5654"),0,slope)
		var x:=CENTER_X+sign_*(x_half+.028)
		box(metal,Vector3(x,3.052,CENTER_Z-.01),Vector3(.112,.088,5.14),Color("#515c54"),2)
		box(metal,Vector3(x,1.885,BACK+.18),Vector3(.073,2.32,.077),Color("#546359"),1)
		for y in [1.11,2.40]:
			box(metal,Vector3(x,y,BACK+.18),Vector3(.095,.026,.102),Color("#657069"))
		# Exposed rafter tails and rear drip edge under the deeper eaves.
		for j in 9:
			var z:=BACK-.20+j*.58
			trim(Vector3(CENTER_X+sign_*2.325,3.113,z),Vector3(.46,.137,.102),0,slope)
	for z in [FRONT-.071,BACK+.071]:
		for j in 27:
			var x:=LEFT+(j+.5)*(RIGHT-LEFT)/27.
			var top:=4.12-absf(x-CENTER_X)*pitch
			var h:=top-EAVE_Y
			if h>.023:
				box(wood,Vector3(x,EAVE_Y+h*.5,z),Vector3((RIGHT-LEFT)/27.-.006,h,.14),Color("#aa8d69")*random.randf_range(.87,1.09),1)
	box(metal,Vector3(CENTER_X,4.225,CENTER_Z-.01),Vector3(.21,.063,5.12),Color("#53615c"),2)
	var stack:=Vector3(4.61,4.253,-4.78)
	box(stone,stack,Vector3(.49,1.22,.50),Color("#a7aaa0"))
	for j in 9:
		for side in 4:
			var r:=Basis(Vector3.UP,side*PI*.5)
			for k in 2:
				# Offset the head joints on alternate rows to avoid ornamental stripes.
				var cut:=.125+float(j%2)*.091
				var l:=0. if k==0 else cut+.010
				var u:=cut if k==0 else .480
				var h:=3.71+j*.126
				box(stone,Vector3(stack.x,h,stack.z)+r*Vector3((l+u)*.5-.241,0,.252),Vector3(u-l,.115,.062),Color("#aaaea0")*random.randf_range(.81,1.12),0,r)
	box(metal,Vector3(stack.x,3.660,stack.z),Vector3(.71,.033,.71),Color("#59665c"),2,Basis(Vector3.BACK,atan(pitch)))
	box(stone,Vector3(stack.x,4.870,stack.z),Vector3(.66,.075,.66),Color("#aeb0a5"))
	box(metal,Vector3(stack.x,4.927,stack.z),Vector3(.29,.07,.300),Color("#313b3b"))
	box(metal,Vector3(stack.x,4.995,stack.z),Vector3(.386,.037,.390),Color("#596660"))

func porch() -> void:
	for i in 28:
		var x:=CENTER_X-1.985+(i+.5)*3.97/28.
		box(wood,Vector3(x,.580,-.988),Vector3(.136,.070,1.21),Color("#b7a384")*random.randf_range(.91,1.09),2)
	trim(Vector3(CENTER_X,.532,-.399),Vector3(4.02,.152,.115),0)
	trim(Vector3(6.32,.446,-.242),Vector3(1.43,.108,.260),0)
	for x in [4.13,7.81]:
		box(stone,Vector3(x,.494,-.458),Vector3(.34,.197,.32),Color("#a6aa9f"))
		trim(Vector3(x,1.642,-.458),Vector3(.139,2.08,.145))
		var delta:=Vector3(.338 if x<6. else -.338,.320,0)
		var r:=Basis(Vector3.BACK,-atan2(delta.x,delta.y))
		trim(Vector3(x,2.21,-.457)+delta*.5,Vector3(.083,delta.length(),.092),1,r)
	trim(Vector3(CENTER_X,2.684,-.462),Vector3(4.25,.160,.148),0)
	var r:=Basis(Vector3.RIGHT,.16)
	var top:=Vector3(CENTER_X,2.814,-.989)
	for i in 10:
		var x:=-1.95+i*.435
		trim(top+r*Vector3(x,-.067,0),Vector3(.084,.092,1.43),2,r)
		box(metal,top+r*Vector3(x,.022,0),Vector3(.429,.032,1.472),Color("#4a5551")*random.randf_range(.92,1.10),2,r)
		box(metal,top+r*Vector3(x-.214,.042,0),Vector3(.015,.032,1.472),Color("#545e57"),2,r)
	box(metal,Vector3(CENTER_X,2.683,-.244),Vector3(4.37,.070,.086),Color("#58635d"))
