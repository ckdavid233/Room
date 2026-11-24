extends Control
var room
var surface:=Rect2()
var focused:=false

func setup(game) -> void:
	room=game
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()

func layout() -> void:
	var margin:=Vector2(maxf(16.,size.x*.018),16.)
	var available:=size-Vector2(2.*margin.x,margin.y+75.)
	var factor:=minf(available.x/16.,available.y/9.)
	var extent:=Vector2(16.,9.)*factor
	surface=Rect2(Vector2((size.x-extent.x)*.5,margin.y+(available.y-extent.y)*.5),extent)

func enable(value:bool) -> void:
	focused=value
	visible=value
	room.get_viewport().disable_3d=value
	if value:
		layout()
		queue_redraw()
	else:room.screen_view.render_target_update_mode=SubViewport.UPDATE_ONCE
	room.hud.queue_redraw()

func map_point(point:Vector2) -> Vector2:
	layout()
	return (point-surface.position)/surface.size

func _draw() -> void:
	if not focused:return
	layout()
	draw_rect(Rect2(Vector2.ZERO,size),Color("#101513"))
	draw_texture_rect(room.screen_view.get_texture(),surface,false)
	draw_rect(surface.grow(1),Color("#55605a"),false,1.)
