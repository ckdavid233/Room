extends Node3D
## A forgiving garden. Root watering is shared with the house watering can.
const PREFIX:="garden_"
const BED_X:=18.48
const ZS:=[.35,1.02,1.69]
const NAMES:=["金盏花","蓝亚麻","白雏菊"]
const COLORS:=["ed9a42","777cc4","ece2be"]
const TIME_TO_BLOOM:=[48.,59.,69.]
const SIGN_AT:=Vector3(18.66,1.20,2.29)
const VASE_AT:=Vector3(18.51,.704,2.19)
const DRY:=Color("#c6aa8a")
const MOIST:=Color("#96816c")
var home
var room
var data:Dictionary
var dirt:Array[StandardMaterial3D]=[]
var pots:Array[Node3D]=[]
var shoots:Array[Node3D]=[]
var flowers:Array[Node3D]=[]
var display:Array[Node3D]=[]
var tags:Array[Label3D]=[]
var species:Array[ArrayMesh]=[]
var petal_materials:Array[StandardMaterial3D]=[]
var stem_mat:StandardMaterial3D
var ochre:StandardMaterial3D
var running:=0.
var last_stages:=[-1,-1,-1]
var plant_tweens:Array[Tween]=[null,null,null]
var rain_seconds:=[0.,0.,0.]
var static_groups:Dictionary={}
var phase_time:=0.
var habitat=preload("res://home/garden_habitat.gd").new()

func setup(h) -> void:
	home=h
	room=h.room
	if not home.d.get("garden") is Dictionary:home.d.garden={}
	data=home.d.garden
	var saved:Variant=data.get("plots")
	var plots:Array[Dictionary]=[]
	for i in 3:
		var p:Dictionary=saved[i] if saved is Array and i<saved.size() and saved[i] is Dictionary else {}
		var seed:=safe_int(p.get("seed",i),0,2,i)
		plots.append({"seed":seed,"sown":p.get("sown",false)==true,
			"watered":safe_int(p.get("watered",-1),-1,144000000,-1),
			"growth":safe_float(p.get("growth",0.),0.,TIME_TO_BLOOM[seed])})
	data.plots=plots
	var totals:Array[int]=[0,0,0]
	var old:Variant=data.get("cut")
	if old is Array and old.size()==3:
		for i in 3:totals[i]=safe_int(old[i],0,9999,0)
	data.cut=totals
	stem_mat=room.props.material("67774a",.79)
	ochre=room.props.material("a97a37",.75)
	for i in 3:
		petal_materials.append(room.props.material(COLORS[i],.72))
		species.append(head_mesh(i))
	build()
	for i in 3:refresh(i)
	refresh_vase()
	add_child(habitat)
	habitat.setup(self)
	habitat.append_border()

func safe_int(value:Variant,lo:int,hi:int,base:int) -> int:
	return clampi(int(value),lo,hi) if value is int else base

func safe_float(value:Variant,lo:float,hi:float) -> float:
	return clampf(float(value),lo,hi) if (value is float or value is int) and is_finite(float(value)) else lo

func soil_at(i:int) -> Vector3:
	return Vector3(BED_X,.78,ZS[i])

func mark() -> int:
	return int(room.s.day)*1440+int(room.clockwork.minute)

func box(parent:Node3D,p:Vector3,sz:Vector3,m:Material) -> MeshInstance3D:
	var b:=BoxMesh.new()
	b.size=sz
	if not static_groups.has(m):
		var batch:=SurfaceTool.new()
		batch.begin(Mesh.PRIMITIVE_TRIANGLES)
		static_groups[m]=batch
	var pose:=global_transform.affine_inverse()*parent.global_transform*Transform3D(Basis.IDENTITY,p)
	static_groups[m].append_from(b,0,pose)
	return null

func pot_shape(parent:Node3D,p:Vector3,top:float,bottom:float,h:float,m:Material,segments:=22) -> MeshInstance3D:
	var mesh_:=CylinderMesh.new()
	mesh_.top_radius=top
	mesh_.bottom_radius=bottom
	mesh_.height=h
	mesh_.radial_segments=segments
	return room.props.visual(parent,mesh_,m,p)

func letter(at:Vector3,text_:String,scale_:float) -> Label3D:
	var board:=Label3D.new()
	board.position=at
	board.rotation.y=-PI*.5
	board.text=text_
	board.font_size=42
	board.pixel_size=scale_/42.
	board.modulate=Color("#e9d6b2")
	board.outline_size=3
	board.outline_modulate=Color("#292421")
	add_child(board)
	return board

func build() -> void:
	var oak:StandardMaterial3D=room.props.material("b29d84",.84).duplicate()
	oak.albedo_texture=load("res://surfaces/walnut-color.jpg")
	oak.uv1_scale=Vector3(1.15,2.35,1.)
	var clay:StandardMaterial3D=room.props.material("a76448",.66)
	var linen:StandardMaterial3D=room.props.material("835a3e",.82)
	var ceramic:StandardMaterial3D=room.props.material("74866d",.45)
	box(self,Vector3(BED_X,.545,1.24),Vector3(.565,.065,2.49),oak)
	home.block(Vector3(BED_X,.295,1.24),Vector3(.545,.59,2.49))
	for z in [.12,2.39]:
		for x in [BED_X-.20,BED_X+.20]:
			box(self,Vector3(x,.266,z),Vector3(.063,.532,.066),oak)
	var litter:Texture2D=load("res://home/courtyard-soil-forest.jpg")
	for i in 3:
		var p:=soil_at(i)
		var family:=Node3D.new()
		add_child(family)
		family.position=p
		pots.append(family)
		pot_shape(family,Vector3(0.,-.101,0.),.212,.163,.194,clay)
		pot_shape(family,Vector3(0.,-.008,0.),.229,.224,.035,clay)
		var soil:StandardMaterial3D=room.props.material("584134",.94).duplicate()
		soil.albedo_texture=litter
		soil.uv1_scale=Vector3(1.72,1.72,1.)
		soil.uv1_offset=Vector3(.29*float(i),-.18*float(i),0.)
		dirt.append(soil)
		var surface:=pot_shape(family,Vector3(0.,.008,0.),.216,.215,.012,soil)
		surface.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var start:=build_shoot(family)
		shoots.append(start)
		var flowers_here:=Node3D.new()
		family.add_child(flowers_here)
		flowers.append(flowers_here)
		box(family,Vector3(-.205,-.018,0.),Vector3(.025,.080,.215),linen)
		tags.append(letter(p+Vector3(-.224,-.017,0.),"",.041))
		home.hit(p+Vector3(-.047,.071,0.),Vector3(.48,.34,.48),PREFIX+"pot"+str(i))
	box(self,SIGN_AT+Vector3(.018,0.,0.),Vector3(.050,.220,.435),oak)
	box(self,SIGN_AT+Vector3(.018,-.299,0.),Vector3(.031,.59,.036),oak)
	letter(SIGN_AT+Vector3(-.011,.027,0.),"院里的花圃",.047)
	letter(SIGN_AT+Vector3(-.011,-.037,0.),"选种  ·  养花  ·  插瓶",.032)
	home.hit(SIGN_AT,Vector3(.15,.235,.43),PREFIX+"sign")
	pot_shape(self,VASE_AT, .085,.102,.285,ceramic)
	pot_shape(self,VASE_AT+Vector3.UP*.155,.095,.088,.026,ceramic)
	pot_shape(self,VASE_AT+Vector3.UP*.168,.070,.070,.004,stem_mat)
	home.hit(VASE_AT+Vector3(-.023,.131,0.),Vector3(.24,.42,.22),PREFIX+"vase")
	for i in 3:
		var cut:=Node3D.new()
		add_child(cut)
		cut.position=VASE_AT+Vector3((i-1)*.039,.145,(1-i)*.045)
		cut.rotation.z=(i-1)*.17
		single(cut,i,.21+i*.04)
		display.append(cut)
	for mat:Material in static_groups:
		room.props.visual(self,static_groups[mat].commit(),mat,Vector3.ZERO)
	static_groups.clear()

func build_shoot(parent:Node3D) -> Node3D:
	var shoot:=Node3D.new()
	parent.add_child(shoot)
	var stem:=BoxMesh.new()
	stem.size=Vector3(.012,.080,.012)
	var oval:=SphereMesh.new()
	oval.radius=.038
	oval.height=.076
	oval.radial_segments=8
	oval.rings=4
	var batch:=SurfaceTool.new()
	batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	batch.append_from(stem,0,Transform3D(Basis.IDENTITY,Vector3(0.,.041,0.)))
	for f in [-1.,1.]:
		var matrix:=Basis(Vector3.BACK,-f*.65)*Basis.from_scale(Vector3(.85,.24,.50))
		batch.append_from(oval,0,Transform3D(matrix,Vector3(f*.035,.080,0.)))
	room.props.visual(shoot,batch.commit(),stem_mat,Vector3.ZERO)
	return shoot

func head_mesh(kind:int) -> ArrayMesh:
	var ellipse:=SphereMesh.new()
	ellipse.radius=1.
	ellipse.height=2.
	ellipse.radial_segments=9
	ellipse.rings=5
	var batch:=SurfaceTool.new()
	batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count:int=[10,5,12][kind]
	var spacing:=.041 if kind==1 else .043
	var petals:=1 if kind!=0 else 2
	for j in petals:
		for i in count:
			var seed:=float(i)+float(kind)*.47+float(j)*.93
			var aim:=sin(seed*2.41)*.07
			var a:=TAU*(float(i)+j*.54)/float(count)+aim
			var spin:=Basis(Vector3.UP,a)
			var droop:=.13*sin(seed*1.71)+(.08 if j==0 else -.13)
			var length_scale:=1.+.18*sin(seed*1.93)
			var dimensions:=Vector3((.021 if kind==1 else .012)*(1.+.11*cos(seed*3.12)),.0046,(.026 if kind!=0 else .021)*length_scale)*(1.-j*.34)
			var offset:=Vector3(0.,j*.012+.0025*sin(seed*2.67),(spacing-j*.017)*length_scale)
			batch.append_from(ellipse,0,Transform3D(spin*Basis(Vector3.RIGHT,droop)*Basis.from_scale(dimensions),spin*offset))
	return batch.commit()

func single(parent:Node3D,k:int,height:float) -> void:
	var stem:=CylinderMesh.new()
	stem.top_radius=.0039
	stem.bottom_radius=.0056
	stem.height=height
	stem.radial_segments=8
	var oval:=SphereMesh.new()
	oval.radius=1.
	oval.height=2.
	oval.radial_segments=8
	oval.rings=5
	var leaves:=SurfaceTool.new()
	leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
	leaves.append_from(stem,0,Transform3D(Basis.IDENTITY,Vector3.UP*height*.5))
	for f in [-1.,1.]:
		var dims:=Vector3(.051 if k!=1 else .037,.006,.017)
		var matrix:=Basis(Vector3.BACK,f*.51)*Basis(Vector3.UP,f*.29)*Basis.from_scale(dims)
		leaves.append_from(oval,0,Transform3D(matrix,Vector3(f*.027,height*(.49 if f<0 else .65),0.)))
	var greens:MeshInstance3D=room.props.visual(parent,leaves.commit(),stem_mat,Vector3.ZERO)
	greens.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var head:=Node3D.new()
	parent.add_child(head)
	head.position=Vector3.UP*height
	# Tilt the bloom toward the path, so petal silhouettes differ from eye level.
	head.rotation.z=.47 if k!=1 else .64
	room.props.visual(head,species[k],petal_materials[k],Vector3.ZERO)
	pot_shape(head,Vector3.UP*.007,.017 if k!=0 else .023,.014,.015,ochre,10)

func refresh_vase() -> void:
	for i in 3:display[i].visible=int(data.cut[i])>0

func stage(i:int) -> int:
	var plot:Dictionary=data.plots[i]
	if not plot.sown:return 0
	if int(plot.watered)<0:return 1
	return 3 if float(plot.growth)>=TIME_TO_BLOOM[plot.seed] else 2

func refresh(i:int) -> void:
	var p:Dictionary=data.plots[i]
	var phase:=stage(i)
	dirt[i].albedo_color=DRY if phase<2 else MOIST
	shoots[i].visible=phase==2
	var f:float=clampf(float(p.growth)/TIME_TO_BLOOM[p.seed],0.,1.)
	shoots[i].scale=Vector3.ONE*lerpf(.52,1.55,f)
	flowers[i].visible=phase==3
	if phase==3 and last_stages[i]!=3:
		for node in flowers[i].get_children():
			flowers[i].remove_child(node)
			node.queue_free()
		for k in 3:
			var stalk:=Node3D.new()
			flowers[i].add_child(stalk)
			stalk.position=Vector3((k-1)*.041,0.,(1-k)*.087+.008)
			stalk.rotation.z=(k-1)*.13
			single(stalk,int(p.seed),[.228,.363,.274][k])
		flowers[i].scale=Vector3.ONE*.85
		if plant_tweens[i]!=null and plant_tweens[i].is_valid():plant_tweens[i].kill()
		plant_tweens[i]=create_tween()
		plant_tweens[i].tween_property(flowers[i],"scale",Vector3.ONE,.55).set_trans(Tween.TRANS_CUBIC)
	if phase!=last_stages[i]:
		last_stages[i]=phase
	tags[i].text=NAMES[p.seed]+[" · 待种"," · 待水"," · 萌芽"," · 开花"][phase]

func focused(herbs) -> int:
	var p:Vector3=room.player.position
	if p.x<16.65 or p.x>=BED_X-.10 or p.z<-.40 or p.z>2.45:return -1
	var end_:Vector3=room.camera.global_position-room.camera.global_basis.z*1.95
	var query:=PhysicsRayQueryParameters3D.create(room.camera.global_position,end_)
	query.exclude=[room.player.get_rid(),herbs.can.get_rid()]
	query.collide_with_areas=true
	var hit:Dictionary=get_world_3d().direct_space_state.intersect_ray(query)
	var collider:Variant=hit.get("collider")
	var action:String=collider.get_meta("action","") if collider!=null else ""
	if not action.begins_with("home_garden_pot"):return -1
	var k:=int(action.right(1))
	return k if herbs.aim(soil_at(k)+Vector3.UP*.095,1.96,.84) else -1

func wet(i:int) -> bool:
	if stage(i)!=1:return false
	data.plots[i].watered=mark()
	data.plots[i].growth=0.
	refresh(i)
	room.save_game()
	return true

func _process(dt:float) -> void:
	if not room or not room.ready_for_play or room.mode not in ["play","home_sofa"]:return
	habitat.tick(dt)
	phase_time=fmod(phase_time+dt,TAU*20.)
	if room.player.position.x>14. and room.player.position.x<19.6 and not room.forest_visit.active:
		var wind:float=lerpf(.019,.065,clampf(room.air.rainfall,0.,1.))
		for i in 3:
			if not flowers[i].visible:continue
			for j in flowers[i].get_child_count():
				var stalk:Node3D=flowers[i].get_child(j)
				var offset:=float(i)*1.73+float(j)*1.19
				stalk.rotation.x=wind*sin(phase_time*1.45+offset)
				stalk.rotation.z=(j-1)*.13+wind*.80*cos(phase_time*1.20+offset)
	running+=dt
	if running<.25:return
	var elapsed:=running
	running=0.
	var rainy:bool=room.air.rainfall>.55
	var stamp:=mark()
	for i in 3:
		var phase:=stage(i)
		if phase==1:
			rain_seconds[i]=rain_seconds[i]+elapsed if rainy else 0.
			if rain_seconds[i]>=7.:
				rain_seconds[i]=0.
				wet(i)
			continue
		if phase!=2:continue
		var plot:Dictionary=data.plots[i]
		var age_minutes:=maxi(0,stamp-int(plot.watered))
		plot.growth=minf(TIME_TO_BLOOM[plot.seed],maxf(float(plot.growth)+elapsed,float(age_minutes)*1.75))
		refresh(i)
		if stage(i)==3:room.save_game()

func prompt(key:String) -> String:
	var suffix:=key.trim_prefix(PREFIX)
	if suffix in ["basin","watch"]:return habitat.hint(suffix)
	if suffix=="sign":return "E   查看花圃木牌"
	if suffix=="vase":return "E   查看庭院花瓶"
	var i:=int(suffix.right(1))
	var name_:String=NAMES[data.plots[i].seed]
	match stage(i):
		0:return "E   播种%s    R   换种子"%name_
		1:return "%s已播种   ·   持浇水壶按 F，或等雨浸湿"%name_
		2:return "E   看看发芽的%s   ·   随庭院时间生长"%name_
		_:return "E   剪一枝%s插瓶   ·   这盆让给下一轮"%name_

func held_prompt(i:int,fill:int) -> String:
	if stage(i)!=1:return "这盆暂不用浇   /   E 放下浇水壶"
	return ("F   给%s浇水"%NAMES[data.plots[i].seed]) if fill>0 else "壶空了   ·   回厨房水槽按 F 接水"

func use(key:String,alternate:bool) -> void:
	var suffix:=key.trim_prefix(PREFIX)
	if suffix in ["basin","watch"]:
		if not alternate:habitat.interact(suffix)
		return
	if suffix=="sign":
		if not alternate:room.hud.tell("R 选种，E 播种。拿屋里的搪瓷壶接水，或等雨；开花后按 E 剪一枝插瓶。")
		return
	if suffix=="vase":
		if not alternate:room.hud.tell("花瓶目前收着 %d 种你亲手种的花。"%[int(data.cut[0]>0)+int(data.cut[1]>0)+int(data.cut[2]>0)])
		return
	var i:=int(suffix.right(1))
	var p:Dictionary=data.plots[i]
	if alternate:
		if stage(i)!=0:return
		p.seed=(int(p.seed)+1)%NAMES.size()
	elif stage(i)==0:
		p.sown=true
		p.watered=-1
		p.growth=0.
		rain_seconds[i]=0.
		room.hud.tell("把%s种进土里了。可以用浇水壶，也可以等雨。"%NAMES[p.seed])
	elif stage(i)==1:
		room.hud.tell("土还是干的。拿卧室移门外的浇水壶，在厨房接水。")
		return
	elif stage(i)==2:
		room.hud.tell("这盆已经扎根了。可以先散散步，休息换时段也会长。")
		return
	else:
		var k:=int(p.seed)
		data.cut[k]=mini(9999,int(data.cut[k])+1)
		p.sown=false
		p.watered=-1
		p.growth=0.
		refresh_vase()
		room.hud.tell("剪了一枝%s插到旁边的花瓶。空下的陶盆可以换一种种子。"%NAMES[k])
	refresh(i)
	room.save_game()
