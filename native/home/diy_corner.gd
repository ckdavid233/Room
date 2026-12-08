extends Node3D
## A deliberately bounded, physical tabletop DIY corner. Never changes house solids.
const SURFACE := Rect2(6.37, .60, .76, 1.20)
const TOP := .3835
const MAX_ITEMS := 8
# Authored table props in tools/model_home.py: books, pot and foliage have no
# separate physics bodies. Conservative occupied volumes prevent visual clipping.
const FIXED_VOLUMES := [
	AABB(Vector3(6.50,.385,1.315),Vector3(.35,.07,.27)),
	AABB(Vector3(6.745,.385,.845),Vector3(.17,.14,.17)),
	AABB(Vector3(6.61,.52,.76),Vector3(.44,.44,.34)),
]
const SIZES := [Vector3(.23,.065,.16), Vector3(.14,.24,.14), Vector3(.30,.045,.20)]
const NAMES := ["书叠", "陶罐", "木托盘"]
var room
var active := false
var selected := 0
var quarter := 0
var cursor := Vector2(6.54,.73)
var entries:Array = []
var bodies:Array[StaticBody3D] = []
var history:Array = []
var ghost := MeshInstance3D.new()
var tint := StandardMaterial3D.new()
var label := Label.new()
var paper := PanelContainer.new()
var status := ""
var valid := false
var restored := false

func setup(game) -> void:
	room=game
	add_child(ghost)
	tint.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	tint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	ghost.material_override=tint
	ghost.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ghost.visible=false
	var canvas:=CanvasLayer.new()
	canvas.layer=15
	add_child(canvas)
	canvas.add_child(paper)
	paper.position=Vector2(28,150)
	paper.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var style:=StyleBoxFlat.new()
	style.bg_color=Color("c6a875")
	style.corner_radius_top_left=3
	style.corner_radius_top_right=18
	style.corner_radius_bottom_left=11
	style.corner_radius_bottom_right=4
	style.border_color=Color("806746")
	style.set_border_width_all(1)
	style.shadow_color=Color(0,0,0,.15)
	style.shadow_size=3
	label.add_theme_color_override("font_color",Color("30291f"))
	style.content_margin_left=18
	style.content_margin_right=18
	style.content_margin_top=12
	style.content_margin_bottom=12
	paper.add_theme_stylebox_override("panel",style)
	paper.add_child(label)
	label.add_theme_font_size_override("font_size",16)
	paper.hide()
	_refresh_ghost()

func _physics_process(_delta:float) -> void:
	if room==null:return
	if not restored:
		restored=true
		var saved=room.s.home.get("diy_corner",[])
		if saved is Array:
			for raw in saved.slice(0,MAX_ITEMS):
				if _record_ok(raw):
					var p:=Vector2(float(raw.x),float(raw.z))
					if placement_reason(int(raw.kind),p,int(raw.turn))=="":
						entries.append(raw.duplicate())
						bodies.append(_build(raw))
	if active:
		if room.mode!="diy":
			active=false
			ghost.hide()
			paper.hide()
			return
		_refresh_ghost()

static func _record_ok(raw) -> bool:
	if not raw is Dictionary:return false
	for key in ["kind","x","z","turn"]:
		if not raw.has(key) or not (raw[key] is int or raw[key] is float):return false
	return is_finite(float(raw.x)) and is_finite(float(raw.z)) and int(raw.kind)>=0 and int(raw.kind)<3 and int(raw.turn)>=0 and int(raw.turn)<4

static func footprint(kind:int,point:Vector2,turn:int) -> Rect2:
	var size:Vector3=SIZES[kind]
	var extent:=Vector2(size.x,size.z) if turn%2==0 else Vector2(size.z,size.x)
	return Rect2(point-extent*.5,extent)

func placement_reason(kind:int,point:Vector2,turn:int) -> String:
	if kind<0 or kind>=SIZES.size() or not is_finite(point.x) or not is_finite(point.y):return "无效物品"
	var area:=footprint(kind,point,turn)
	# The full rotated volume must stay on the coffee table. No floor or doorway placement.
	if not SURFACE.encloses(area.grow(.012)):return "超出茶几边缘 / 通道不可放置"
	for entry in entries:
		if area.grow(.012).intersects(footprint(int(entry.kind),Vector2(float(entry.x),float(entry.z)),int(entry.turn))):return "与已放置物品相交"
	var volume:=AABB(Vector3(area.position.x,TOP+.004,area.position.y),Vector3(area.size.x,SIZES[kind].y,area.size.y))
	for fixed in FIXED_VOLUMES:
		if volume.intersects(fixed):return "与茶几原有书籍或花瓶相交"
	var shape:=BoxShape3D.new()
	shape.size=SIZES[kind]+Vector3(.008,0,.008)
	var query:=PhysicsShapeQueryParameters3D.new()
	query.shape=shape
	query.transform=Transform3D(Basis(Vector3.UP,turn*PI*.5),Vector3(point.x,TOP+SIZES[kind].y*.5+.004,point.y))
	query.collision_mask=0xFFFFFFFF
	query.collide_with_areas=true
	if not get_world_3d().direct_space_state.intersect_shape(query,8).is_empty():return "与房屋、身体或现有物品相交"
	return ""

func handle_input(event:InputEvent) -> bool:
	if room==null or not room.ready_for_play:return false
	if not active:
		if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_B and room.mode=="play":
			if room.props.held or room.in_transition or room.linen.grabbed>=0 or room.drapes.grabbed>=0:return false
			if room.player.position.distance_to(Vector3(6.75,0,1.20))>2.8:
				room.hud.notice="走到沙发旁的茶几附近，按 B 布置小物"
				return true
			active=true
			room.set_mode("diy")
			Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
			paper.show()
			ghost.show()
			status=""
			_refresh_ghost()
			return true
		return false
	if event is InputEventMouseMotion:
		room.yaw-=event.relative.x*.002
		room.pitch=clampf(room.pitch-event.relative.y*.002,-1.3,1.3)
		room.camera.rotation=Vector3(room.pitch,room.yaw,0)
	if event is InputEventKey and event.pressed:
		match event.physical_keycode:
			KEY_ESCAPE,KEY_B:
				active=false
				ghost.hide()
				paper.hide()
				room.set_mode("play")
			KEY_1,KEY_2,KEY_3:
				selected=event.physical_keycode-KEY_1
				status=""
			KEY_LEFT:cursor.x-=.025
			KEY_RIGHT:cursor.x+=.025
			KEY_UP:cursor.y-=.025
			KEY_DOWN:cursor.y+=.025
			KEY_R:
				if not event.echo:quarter=(quarter+1)%4
			KEY_ENTER:
				if not event.echo:confirm()
			KEY_Z:
				if not event.echo:undo()
		_refresh_ghost()
	return true

func _refresh_ghost() -> void:
	var box:=BoxMesh.new()
	box.size=SIZES[selected]
	ghost.mesh=box
	ghost.position=Vector3(cursor.x,TOP+SIZES[selected].y*.5+.004,cursor.y)
	ghost.rotation.y=quarter*PI*.5
	var reason:=placement_reason(selected,cursor,quarter) if is_inside_tree() else ""
	valid=reason=="" and entries.size()<MAX_ITEMS
	if entries.size()>=MAX_ITEMS:reason="茶几最多放置 8 件小物"
	tint.albedo_color=Color(.28,.85,.53,.4) if valid else Color(.95,.25,.20,.5)
	label.text="茶几布置 · %s  %d°\n1 书叠 · 2 陶罐 · 3 木托盘\n方向键移位 · R 旋转 · Enter 放置\nZ 撤销本次摆放 · B / Esc 返回\n%s\n%s"%[NAMES[selected],quarter*90,"绿色：可放置" if valid else "红色："+reason,status]

func confirm() -> bool:
	var reason:=placement_reason(selected,cursor,quarter)
	if reason!="" or entries.size()>=MAX_ITEMS:
		status="未放置，请调整位置"
		return false
	history.append(entries.duplicate(true))
	var item:Dictionary={"kind":selected,"x":cursor.x,"z":cursor.y,"turn":quarter}
	entries.append(item)
	bodies.append(_build(item))
	_persist()
	return true

func undo() -> bool:
	if history.is_empty():
		status="本次启动尚无可撤销的摆放"
		return false
	for body in bodies:
		body.collision_layer=0
		remove_child(body)
		body.queue_free()
	bodies.clear()
	entries=history.pop_back()
	for item in entries:bodies.append(_build(item))
	_persist()
	return true

func _persist() -> void:
	room.s.home["diy_corner"]=entries.duplicate(true)
	status="已保存 · %d / %d 件"%[entries.size(),MAX_ITEMS] if room.state.store() else "摆放已生效，但存档失败"

func _build(item:Dictionary) -> StaticBody3D:
	var kind:=int(item.kind)
	var body:=StaticBody3D.new()
	body.name="DIY_"+str(bodies.size())
	add_child(body)
	body.position=Vector3(float(item.x),TOP+.004,float(item.z))
	body.rotation.y=int(item.turn)*PI*.5
	var collision:=CollisionShape3D.new()
	var shape:=BoxShape3D.new()
	shape.size=SIZES[kind]
	collision.shape=shape
	collision.position.y=SIZES[kind].y*.5
	body.add_child(collision)
	var material:=StandardMaterial3D.new()
	material.albedo_color=[Color("667363"),Color("b9a58c"),Color("71543a")][kind]
	material.roughness=.75
	var mesh:=MeshInstance3D.new()
	if kind==1:
		var cylinder:=CylinderMesh.new()
		cylinder.top_radius=.045
		cylinder.bottom_radius=.07
		cylinder.height=.24
		mesh.mesh=cylinder
	else:
		var box:=BoxMesh.new()
		box.size=SIZES[kind]
		mesh.mesh=box
	mesh.material_override=material
	mesh.position.y=SIZES[kind].y*.5
	body.add_child(mesh)
	return body


func _notification(what:int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and active:
		active=false
		ghost.hide()
		paper.hide()
		if room!=null and room.mode=="diy":
			room.return_mode="play"
			room.set_mode("menu")
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
