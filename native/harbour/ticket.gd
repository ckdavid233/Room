extends Node3D
var room
var report:Dictionary
var slip:=MeshInstance3D.new()
var overlay:=Control.new()
var gate:SubViewport
var print_view
var body:=StaticBody3D.new()
var shape:=CollisionShape3D.new()
var face:=StandardMaterial3D.new()
var panel:=TextureRect.new()
var close_button:=Button.new()
var waiting:=false
var generation:=0
var tex:Texture2D
func setup(game,stored:Dictionary) -> void:
	room=game
	position=Vector3(2.59,1.635,-2.738)
	var brass:StandardMaterial3D=room.props.material("987745",.31,.76)
	room.props.visual(self,room.props.box_model(Vector3(.109,.033,.017)),brass,Vector3(0,.057,.010))
	rotation.z=-.032
	var mesh:=QuadMesh.new()
	mesh.size=Vector2(.228,.106)
	slip.mesh=mesh
	slip.position.z=.003
	slip.material_override=face
	add_child(slip)
	add_child(body)
	body.set_meta("action","harbour_ticket")
	var box:=BoxShape3D.new()
	box.size=Vector3(.247,.126,.039)
	shape.shape=box
	body.add_child(shape)
	body.collision_layer=0
	slip.hide()
	room.layer.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter=Control.MOUSE_FILTER_STOP
	var backing:=ColorRect.new()
	backing.color=Color("#172720e6")
	overlay.add_child(backing)
	backing.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backing.mouse_filter=Control.MOUSE_FILTER_IGNORE
	overlay.add_child(panel)
	panel.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	panel.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.offset_left=82
	panel.offset_right=-82
	panel.offset_top=95
	panel.offset_bottom=-100
	panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	overlay.add_child(close_button)
	close_button.text="收好船票    Esc"
	close_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	close_button.offset_left=-91
	close_button.offset_right=91
	close_button.offset_top=-85
	close_button.offset_bottom=-39
	close_button.pressed.connect(close)
	overlay.hide()
	if stored.has_all(["route","stars","stops","time","serial"]):issue(stored)

func issue(data:Dictionary) -> void:
	report=data.duplicate()
	generation+=1
	if waiting:return
	waiting=true
	call_deferred("develop")

func develop() -> void:
	var id:=generation
	if not gate:
		gate=SubViewport.new()
		gate.disable_3d=true
		gate.size=Vector2i(1170,540)
		gate.render_target_update_mode=SubViewport.UPDATE_DISABLED
		add_child(gate)
		print_view=preload("res://harbour/ticket_print.gd").new()
		print_view.room=room
		gate.add_child(print_view)
		print_view.size=Vector2(gate.size)
	print_view.report=report
	print_view.queue_redraw()
	gate.render_target_update_mode=SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	if not is_inside_tree():return
	var im:=gate.get_texture().get_image()
	if im and not im.is_empty():
		im.generate_mipmaps()
		tex=ImageTexture.create_from_image(im)
		face.albedo_texture=tex
		face.roughness=.94
		slip.show()
		body.collision_layer=1
		panel.texture=tex
	waiting=false
	if id!=generation:issue(report)

func open() -> void:
	if not tex:return
	room.set_mode("harbour_ticket")
	overlay.show()
	close_button.grab_focus()

func close() -> void:
	overlay.hide()
	room.set_mode("play")
