extends Node3D

const Story=preload("res://archive/ferry_story.gd")
const Goods=preload("res://archive/ferry_objects.gd")
const Lab=preload("res://archive/lab.gd")
const Inspection=preload("res://archive/inspection.gd")
const ART="res://archive/"
const STATION=Vector3(1.28,0,2.52)
const DRAWER_AT=Vector3(1.12,.649,-2.034)
const RECORD_AT=Vector3(2.674,.523,.875)
const DRY_X=[-.425,0,.425]
var room
var data:Dictionary
var objects=Goods.new()
var lab=Lab.new()
var inspection=Inspection.new()
var bench:=Node3D.new()
var drawer:=AnimatableBody3D.new()
var packet:=StaticBody3D.new()
var shade:MeshInstance3D
var safety:=OmniLight3D.new()
var drawer_fraction:=0.
var rack:Dictionary={}
var thumbs:Dictionary={}
var originals:Dictionary={}
var custom_texture:Texture2D
var pc_textures:Array=[]
var previous_pose:Transform3D
var previous_fov:=64.
var photo_folder:String
var session_lit:=false
var sheets
var in_handoff:=false
var door_paper:MeshInstance3D

func setup(game) -> void:
	room=game
	objects.props=room.props
	data=Story.normalize(room.s.get("archive",{}))
	room.s.archive=data
	photo_folder=room.state.root_dir.path_join("darkroom")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(photo_folder))
	add_child(bench)
	bench.name="DarkroomWorkbench"
	bench.position=STATION
	bench.rotation.y=PI
	bench.add_child(preload("res://archive/enlarger.glb").instantiate())
	room.make_block(STATION+Vector3(0,.414,0),Vector3(1.45,.828,.52),"darkroom")
	room.make_block(bench.to_global(Vector3(-.38,1.16,.04)),Vector3(.47,.68,.39),"darkroom")
	room.make_block(bench.to_global(Vector3(.24,.91,-.02)),Vector3(.83,.17,.45),"darkroom")
	bench.add_child(safety)
	safety.position=Vector3(-.565,1.74,-.11)
	safety.light_color=Color("#ff5635")
	safety.light_energy=0
	safety.omni_range=4.6
	safety.omni_attenuation=1.1
	safety.light_specular=.32
	var canvas_mat:StandardMaterial3D=room.props.material("222521",.98)
	shade=objects.block(self,Vector3(-3.013,1.70,-.07),Vector3(.009,1.94,3.16),canvas_mat)
	shade.hide()
	install_drawer()
	install_sleeve()
	install_book()
	room.layer.add_child(lab)
	lab.host=self
	room.layer.add_child(inspection)
	inspection.host=self
	for id in 3:
		if data.prints.has(str(id)):hang(id,data.prints[str(id)])
	sheets=preload("res://archive/edition.gd").new()
	sheets.host=self
	room.layer.add_child(sheets)
	room.terminal.archive_order_changed.connect(func(order:Array):
		data.order=order
		store())
	room.terminal.archive_publish_requested.connect(sheets.publish)
	install_letter()
	update_terminal()
	
func store() -> void:
	room.s.archive=data
	room.save_game()

func effect(id:String) -> void:
	room.sfx(id if room.sounds.has(id) else "switch")

func install_drawer() -> void:
	add_child(drawer)
	drawer.name="DeskNegativeDrawer"
	drawer.sync_to_physics=false
	drawer.set_meta("action","archive_drawer")
	var timber:StandardMaterial3D=room.finish.walnut.duplicate()
	timber.uv1_scale=Vector3(.65,.31,1)
	objects.block(drawer,Vector3(0,0,.151),Vector3(.392,.118,.024),timber)
	var lining:=objects.color("626558",.91)
	objects.block(drawer,Vector3(0,-.047,-.015),Vector3(.36,.014,.309),lining)
	for sign_ in [-1,1]:
		objects.block(drawer,Vector3(.178*sign_,-.009,-.004),Vector3(.012,.082,.314),timber)
	objects.block(drawer,Vector3(0,-.009,-.157),Vector3(.366,.082,.012),timber)
	for x in [-.042,.042]:
		objects.block(drawer,Vector3(x,.005,.173),Vector3(.011,.012,.026),room.finish.metal)
	objects.block(drawer,Vector3(0,.005,.187),Vector3(.095,.011,.008),room.finish.metal)
	var front:=BoxShape3D.new()
	front.size=Vector3(.395,.122,.041)
	room.props.collision(drawer,front,Vector3(0,0,.16))
	drawer.add_child(packet)
	packet.set_meta("action","negative_packet")
	packet.position=Vector3(0,-.022,.045)
	var doc:=objects.make_document(0,0 in data.found)
	doc.rotation.x=-PI/2
	doc.rotation.y=-.12
	packet.add_child(doc)
	var film_shape:=BoxShape3D.new()
	film_shape.size=Vector3(.201,.026,.132)
	room.props.collision(packet,film_shape,Vector3.UP*.006)
	drawer_fraction=float(data.drawer)
	place_drawer()

func place_drawer() -> void:
	drawer.position=DRAWER_AT+Vector3.BACK*.334*smoothstep(0,1,drawer_fraction)
	packet.collision_layer=1 if drawer_fraction>.78 else 0
	packet.visible=drawer_fraction>.02

func install_sleeve() -> void:
	var holder:=StaticBody3D.new()
	add_child(holder)
	holder.name="FerryRecordSleeve"
	holder.position=RECORD_AT
	holder.rotation.y=-PI/2
	holder.rotation.x=-.075
	holder.set_meta("action","record_sleeve")
	holder.add_child(objects.make_document(1,1 in data.found))
	var shape:=BoxShape3D.new()
	shape.size=Vector3(.309,.308,.022)
	room.props.collision(holder,shape,Vector3.ZERO)
	objects.block(holder,Vector3(0,-.155,-.015),Vector3(.244,.013,.048),objects.color("765534",.55))

func install_book() -> void:
	var book:RigidBody3D=room.props.loose["靛蓝速写本"]
	for child in book.get_children():
		if child is MeshInstance3D:child.hide()
	var doc:=objects.make_document(2,2 in data.found)
	doc.rotation.x=-PI/2
	book.add_child(doc)

func install_letter() -> void:
	var note:=StaticBody3D.new()
	add_child(note)
	note.name="MessageFromTheTenant"
	note.position=Vector3(-1.72,1.52,2.695)
	note.rotation=Vector3(0,PI,-.04)
	note.set_meta("action","delivery")
	objects.block(note,Vector3.ZERO,Vector3(.221,.163,.007),objects.color("d2bea0"))
	door_paper=objects.plane(note,Vector3(0,0,.004),Vector2(.216,.157),objects.printed("file-cover"))
	objects.block(note,Vector3(.004,.078,.006),Vector3(.069,.025,.0018),objects.color("d8cda5"))
	var shape:=BoxShape3D.new()
	shape.size=Vector3(.23,.18,.034)
	room.props.collision(note,shape,Vector3.ZERO)
	if data.sheet!="":
		var photo:=load_jpeg(photo_folder.path_join(data.sheet),680)
		if photo:display_edition(photo)

func display_edition(photo:Texture2D) -> void:
	var mat:=StandardMaterial3D.new()
	mat.albedo_texture=photo
	mat.roughness=.88
	door_paper.material_override=mat
	door_paper.scale=Vector3(1.82,1.62,1.)

func _physics_process(delta:float) -> void:
	if data.is_empty():return
	if drawer_fraction!=float(data.drawer):
		drawer_fraction=move_toward(drawer_fraction,float(data.drawer),delta*2.15)
		place_drawer()

func prompt(id:String) -> String:
	match id:
		"darkroom":return "E   坐到放大机前"
		"archive_drawer":return "E   推回抽屉" if data.drawer else "E   拉开底片抽屉"
		"negative_packet":return "E   检查牛皮纸袋"
		"record_sleeve":return "E   查看唱片套"
		"ferry_print":return "E   查看晾线上的印相"
		"delivery":return "E   翻阅门上的展签" if data.edition>0 else "E   读门上的留言"
	return ""

func use(id:String) -> bool:
	match id:
		"darkroom":enter_station()
		"archive_drawer":
			data.drawer=not data.drawer
			effect("drawer")
		"negative_packet":enter_inspection(0)
		"record_sleeve":enter_inspection(1)
		"ferry_print":sheets.open(false,int(room.action_body.get_meta("slot",0)))
		"delivery":
			sheets.open(true)
			if data.edition>0:sheets.activate("sheet")
		_:return false
	store()
	return true

func enter_inspection(id:int) -> void:
	if room.mode!="play":return
	room.set_mode("inspect")
	inspection.open(id)

func leave_inspection() -> void:
	if room.mode=="inspect":
		room.set_mode("play")
		room.follow_player(.16)
		store()

func obtain(id:int) -> void:
	if id in data.found:return
	data.found.append(id)
	var doc:Node=null
	if id==0:doc=packet
	if id==1:doc=get_node_or_null("FerryRecordSleeve")
	if id==2:doc=room.props.loose.get("靛蓝速写本")
	var insert:=doc.find_child("FilmInsert",true,false) if doc else null
	if insert:insert.hide()
	effect("paper")
	update_terminal()
	store()

func setup_custom() -> void:
	var files:PackedStringArray=room.state.photo_files()
	if not data.chosen_file.is_empty() and not files.has(data.chosen_file):data.chosen_file=""
	var active_custom:bool=not data.draft.is_empty() and int(data.draft.get("slot",-1))==Story.CUSTOM
	if not files.is_empty() and (not active_custom or not FileAccess.file_exists(room.state.photo_dir.path_join(data.custom_file))):
		var selected:String=files[0] if data.chosen_file.is_empty() else data.chosen_file
		if data.custom_file!=selected:custom_texture=null
		data.custom_file=selected
	if data.custom_file!="" and not FileAccess.file_exists(room.state.photo_dir.path_join(data.custom_file)):
		data.custom_file=""
		custom_texture=null

func choose_custom(file:String) -> bool:
	if file!=file.get_file() or not room.state.photo_files().has(file):return false
	data.chosen_file=file
	setup_custom()
	store()
	return true

func photo_for(id:int) -> Texture2D:
	if id==Story.CUSTOM:
		if custom_texture==null and data.custom_file!="":
			custom_texture=load_jpeg(room.state.photo_dir.path_join(data.custom_file))
		return custom_texture
	if not originals.has(id):originals[id]=load(ART+Story.KEYS[id]+".jpg")
	return originals[id]

func available_slots() -> Array:
	var slots:Array=data.found.duplicate()
	slots.sort()
	if data.custom_file!="":slots.append(Story.CUSTOM)
	return slots

func save_camera() -> void:
	previous_pose=room.camera.transform
	previous_fov=room.camera.fov

func enter_station() -> void:
	if room.mode!="play":return
	setup_custom()
	save_camera()
	room.set_mode("lab")
	room.camera.position=Vector3(1.37,1.41,1.70)
	room.camera.look_at(STATION+Vector3(0,1.1,0))
	room.camera.fov=54
	session_lit=true
	set_dark_light()
	effect("switch")
	lab.open()

func set_dark_light() -> void:
	shade.show()
	room.sun.light_energy=.008
	room.sky_fill.light_energy=.02
	room.wall_fill.light_energy=.13
	room.wall_fill.light_color=Color("#fa5a3c")
	room.lamp.light_energy=0
	room.env.ambient_light_energy=.16
	room.env.ambient_light_color=Color("#d68b71")
	room.env.background_energy_multiplier=.034
	safety.light_energy=2.3

func leave_station() -> void:
	session_lit=false
	shade.hide()
	safety.light_energy=0
	room.camera.transform=previous_pose
	room.camera.fov=previous_fov
	room.apply_hour()
	room.set_lamp()
	room.set_mode("play")
	store()

func load_jpeg(path:String,limit:=0) -> Texture2D:
	var abs_path:=ProjectSettings.globalize_path(path)
	if not FileAccess.file_exists(path):return null
	var im:=Image.load_from_file(abs_path)
	if not im or im.is_empty():return null
	if limit>0 and im.get_width()>limit:
		im.resize(limit,maxi(1,roundi(limit*float(im.get_height())/im.get_width())),Image.INTERPOLATE_LANCZOS)
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)

func accept_print(d:Dictionary,image:Image) -> bool:
	if not image or image.is_empty():return false
	var id:int=d.slot
	var file:="print-%s-%d.jpg"%[Story.KEYS[id] if id<3 else "room",Time.get_ticks_usec()]
	while FileAccess.file_exists(photo_folder.path_join(file)):
		file="print-%d-%d.jpg"%[id,Time.get_ticks_usec()]
	if image.save_jpg(photo_folder.path_join(file),.96)!=OK:
		room.hud.tell("相纸保存失败，请检查磁盘空间")
		return false
	var recipe:=d.duplicate(true)
	recipe.file=file
	if id<3:
		data.prints[str(id)]=recipe
		hang(id,recipe)
	else:
		recipe.source=data.custom_file
		data.custom_print=recipe
	data.draft={}
	effect("peg")
	update_terminal()
	store()
	room.hud.tell("三张印相都已晾好。到电脑的「渡口档案」为它们编排顺序。" if id<3 and data.prints.size()==3 else ("新印相已夹上晾线" if id<3 else "房间印相已收藏，可在渡口档案中查看"))
	return true

func paper_geometry() -> ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in 8:
		for col in 12:
			for dxy in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(0,1)]:
				var u:float=(col+dxy.x)/12.
				var v:float=(row+dxy.y)/8.
				var curl:float=.014*pow(v,2)*sin((u+.14)*PI)+.010*v*(u-.5)
				st.set_uv(Vector2(u,v))
				st.add_vertex(Vector3((u-.5)*.343,(.5-v)*.241,curl))
	st.generate_normals()
	st.index()
	return st.commit()

func hang(id:int,recipe:Dictionary) -> void:
	var texture:=load_jpeg(photo_folder.path_join(recipe.file),700)
	if not texture:return
	thumbs[id]=texture
	var mounted:=Image.create(768,538,false,Image.FORMAT_RGB8)
	mounted.fill(Color("#ece4ce"))
	var print_image:=texture.get_image()
	print_image.clear_mipmaps()
	print_image.convert(Image.FORMAT_RGB8)
	print_image.resize(710,468,Image.INTERPOLATE_LANCZOS)
	mounted.blit_rect(print_image,Rect2i(0,0,710,468),Vector2i(29,24))
	mounted.generate_mipmaps()
	var card:Node3D=rack.get(id)
	if not card:
		card=StaticBody3D.new()
		bench.add_child(card)
		card.set_meta("action","ferry_print")
		card.set_meta("slot",id)
		card.position=Vector3(DRY_X[id],1.960+(.012 if id!=1 else 0.),-.147)
		card.rotation.z=[-.028,.018,-.012][id]
		var shape:=BoxShape3D.new()
		shape.size=Vector3(.345,.245,.025)
		room.props.collision(card,shape,Vector3.ZERO)
		var m:=StandardMaterial3D.new()
		m.roughness=.82
		m.metallic_specular=.26
		m.cull_mode=BaseMaterial3D.CULL_DISABLED
		m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		var mesh:MeshInstance3D=room.props.visual(card,paper_geometry(),m,Vector3.ZERO)
		mesh.name="Emulsion"
		rack[id]=card
	var face:MeshInstance3D=card.get_node("Emulsion")
	face.material_override.albedo_texture=ImageTexture.create_from_image(mounted)

func update_terminal() -> void:
	pc_textures=[]
	for id in 3:pc_textures.append(thumbs.get(id))
	room.terminal.set_archive(data,pc_textures)
