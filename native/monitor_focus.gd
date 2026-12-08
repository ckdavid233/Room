extends Control
const IDLE_PIXELS:=Vector2i(960,540)
const DESK_PIXELS:=Vector2i(1600,900)
const FOCUS_PIXELS:=Vector2i(1920,1080)
const LOGICAL_CANVAS:=Vector2i(1024,576)
const GLASS_SIZE:=Vector2(.841,.4730625)
const GLASS_TINT:=Color(.80,.79,.75)
const CORNERS:=[Vector2(0.,0.),Vector2(1.,0.),Vector2(1.,1.),Vector2(0.,1.)]
const VISIBILITY_SAMPLES:=[Vector2(.5,.5),Vector2(.2,.22),Vector2(.8,.22),Vector2(.8,.78),Vector2(.2,.78)]
var room
var surface:=Rect2()
var focused:=false
var local_glass_visible:=false
var visibility_due:=0.
var obstruction:=PhysicsRayQueryParameters3D.new()

func setup(game) -> void:
	room=game
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	clip_contents=true
	resized.connect(queue_redraw)
	obstruction.collision_mask=1
	obstruction.collide_with_areas=false
	obstruction.hit_from_inside=true
	set_physics_process(false)
	hide()

func layout() -> void:
	var margin:=Vector2(maxf(16.,size.x*.018),16.)
	var available:=size-Vector2(2.*margin.x,margin.y+75.)
	var factor:=minf(available.x/16.,available.y/9.)
	var extent:=Vector2(16.,9.)*factor
	surface=Rect2(Vector2((size.x-extent.x)*.5,margin.y+(available.y-extent.y)*.5),extent)

func assign_pixels(pixels:Vector2i) -> void:
	# Render the dashboard at the requested pixel density without moving any
	# UI controls or changing the established 1024x576 pointer coordinates.
	if room.screen_view.size!=pixels:
		room.screen_view.size=pixels
	room.screen_view.render_target_update_mode=SubViewport.UPDATE_ONCE

## When entering a separate scene (e.g. the night audit) hide the layer
## immediately, without changing that scene's camera or world render state.
func sync_mode(current:String) -> void:
	var on_desk:=current=="computer"
	visible=on_desk
	local_glass_visible=false
	visibility_due=0.
	set_physics_process(on_desk and not focused)
	queue_redraw()

func enable(value:bool) -> void:
	focused=value
	sync_mode(room.mode)
	room.get_viewport().disable_3d=value
	assign_pixels(FOCUS_PIXELS if value else DESK_PIXELS)
	if value:
		layout()
		queue_redraw()
	room.hud.queue_redraw()

func map_point(point:Vector2) -> Vector2:
	layout()
	return (point-surface.position)/surface.size

func on_glass(uv:Vector2) -> Vector3:
	var center:Vector3=room.vec(room.meta.screenView.lookAt)
	return center+Vector3((uv.x-.5)*GLASS_SIZE.x,(.5-uv.y)*GLASS_SIZE.y,0.)

func surface_is_clear() -> bool:
	# Only the settled, locked desk camera may composite the 2D dashboard.
	# If a world prop lies in front, let standard depth rendering show it.
	var eye:Vector3=room.camera.global_position
	var desk:Vector3=room.vec(room.meta.screenView.position)
	if room.in_transition or eye.distance_squared_to(desk)>.004:return false
	if room.camera.global_basis.z.dot((eye-on_glass(Vector2(.5,.5))).normalized())<.995:return false
	obstruction.from=eye
	var space:PhysicsDirectSpaceState3D=room.camera.get_world_3d().direct_space_state
	for uv:Vector2 in VISIBILITY_SAMPLES:
		var at:=on_glass(uv)
		# Stop ahead of the monitor's own 4.5 cm collider.
		obstruction.to=at+(eye-at).normalized()*.055
		if not space.intersect_ray(obstruction).is_empty():return false
	return true

func _physics_process(delta:float) -> void:
	visibility_due-=delta
	if visibility_due>0.:return
	visibility_due=.125
	var next:bool=room.mode=="computer" and not focused and surface_is_clear()
	if next!=local_glass_visible:
		local_glass_visible=next
		queue_redraw()

func _draw() -> void:
	if not room or room.mode!="computer":return
	if not focused:
		if not local_glass_visible:return
		var points:=PackedVector2Array()
		for uv:Vector2 in CORNERS:points.append(room.camera.unproject_position(on_glass(uv)))
		draw_polygon(points,PackedColorArray([GLASS_TINT]),PackedVector2Array(CORNERS),room.screen_view.get_texture())
		return
	layout()
	draw_rect(Rect2(Vector2.ZERO,size),Color("#101513"))
	draw_texture_rect(room.screen_view.get_texture(),surface,false)
	draw_rect(surface.grow(1),Color("#55605a"),false,1.)
