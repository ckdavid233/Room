extends Node3D
const W:=.690
const H:=1.470
const DEPTH:=.014
const LAYER:=1<<12
# Matches the front face of the silver insert in tools/model_bath.py.
const VANITY_CENTER:=Vector3(1.91,1.622,-3.0115)
const VANITY_SIZE:=Vector2(.818,.852)
const VANITY_BASIS:=Basis(Vector3.LEFT,Vector3.UP,Vector3.FORWARD)
var room
var resident=preload("res://mirror/resident.gd").new()
var scene_copy=preload("res://mirror/reflection_world.gd").new()
var gate:SubViewport
var reflected:Camera3D
var resident_bounce:OmniLight3D
var silver:=ShaderMaterial.new()
var surface:=MeshInstance3D.new()
var vanity:=MeshInstance3D.new()
var vanity_active:=false
var finish_overlay:ColorRect
var previous_vanity:=false
var wipe:=Image.create_empty(192,410,false,Image.FORMAT_L8)
var mask:ImageTexture
var mist:=0.
var writing:=false
var last_uv:=Vector2(-10,-10)
var finger:Variant=null
var old_pose:Transform3D
var old_fov:=64.
var timer:=0.
var update_count:=0
var visible_to_eye:=false
var palette:=-1
var quality:=-1
var previous_eye:=Vector3(80,80,80)
var previous_direction:=Vector3.ZERO
var clarity:=0.
var stance:=Vector3.ZERO
var approach:Tween
var mask_dirty:=false
var previous_size:=Vector2i.ZERO
var last_resize:=0.

func setup(game) -> void:
	room=game
	position=Vector3(3.172,1.40,1.70)
	rotation.y=-PI/2.
	add_child(preload("res://mirror/arched-frame.glb").instantiate())
	var door:Node3D=preload("res://mirror/room-seven-door.glb").instantiate()
	room.add_child(door)
	door.position=Vector3(-1.72,0.,2.703)
	door.rotation.y=PI
	var body:=StaticBody3D.new()
	add_child(body)
	body.set_meta("action","mirror")
	var hit:=BoxShape3D.new()
	hit.size=Vector3(W+.050,H+.055,.045)
	room.props.collision(body,hit,Vector3(0,0,.002))
	wipe.fill(Color.WHITE)
	mask=ImageTexture.create_from_image(wipe)
	silver.shader=preload("res://mirror/silver.gdshader")
	silver.set_shader_parameter("wear",preload("res://mirror/silver-patina.png"))
	silver.set_shader_parameter("wiping",mask)
	var mesh:=SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var edge:Array[Vector2]=[Vector2(-W*.5,-H*.5),Vector2(W*.5,-H*.5),Vector2(W*.5,H*.5-W*.5)]
	for j in range(1,74):
		var a:=float(j)*PI/73.
		edge.append(Vector2(cos(a)*W*.5,H*.5-W*.5+sin(a)*W*.5))
	for j in edge.size():
		for v:Vector2 in [Vector2.ZERO,edge[(j+1)%edge.size()],edge[j]]:
			mesh.set_uv(Vector2(v.x/W+.5,.5-v.y/H))
			mesh.set_normal(Vector3.BACK)
			mesh.add_vertex(Vector3(v.x,v.y,DEPTH))
	mesh.index()
	surface.mesh=mesh.commit()
	var pane:=StandardMaterial3D.new()
	pane.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	pane.uv1_scale=Vector3(-1.,1.,1.)
	pane.uv1_offset=Vector3(1.,0.,0.)
	pane.cull_mode=BaseMaterial3D.CULL_DISABLED
	surface.material_override=pane
	surface.layers=LAYER
	surface.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	surface.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	surface.hide()
	add_child(surface)
	var rectangle:=QuadMesh.new()
	rectangle.size=VANITY_SIZE
	vanity.mesh=rectangle
	vanity.layers=LAYER
	vanity.material_override=pane
	vanity.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vanity.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	room.add_child(vanity)
	vanity.global_transform=Transform3D(VANITY_BASIS,VANITY_CENTER)
	vanity.hide()
	add_child(resident)
	resident.setup(room)
	resident.hide()
	add_child(scene_copy)
	room.room_probe.cull_mask&=~(LAYER|resident.LAYER|resident.FIRST_PERSON_LAYER)

func ensure_view() -> void:
	if gate:return
	gate=SubViewport.new()
	var height:=528
	gate.size=Vector2i(roundi(height*W/H),height)
	gate.world_3d=World3D.new()
	gate.msaa_3d=Viewport.MSAA_DISABLED
	gate.use_hdr_2d=true
	gate.render_target_update_mode=SubViewport.UPDATE_DISABLED
	room.add_child(gate)
	resident.reparent(gate,false)
	scene_copy.setup(room,gate.world_3d,LAYER|(1<<7))
	reflected=Camera3D.new()
	gate.add_child(reflected)
	reflected.current=true
	reflected.keep_aspect=Camera3D.KEEP_HEIGHT
	reflected.cull_mask=room.camera.cull_mask&~LAYER&~(1<<7)&~resident.FIRST_PERSON_LAYER|resident.LAYER
	# A small return of the room's window light from the wall around the glass.
	# The private raster world omits indirect RT lighting, so compensate only
	# on the resident (the main camera and reflected room remain unchanged).
	resident_bounce=OmniLight3D.new()
	resident_bounce.light_cull_mask=resident.LAYER
	resident_bounce.light_specular=.18
	resident_bounce.light_color=Color(.97,.96,.92)
	resident_bounce.omni_range=1.85
	resident_bounce.omni_attenuation=1.35
	resident_bounce.visible=false
	gate.add_child(resident_bounce)
	resident_bounce.global_position=to_global(Vector3(-.42,.54,.12))
	finish_overlay=ColorRect.new()
	gate.add_child(finish_overlay)
	finish_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	finish_overlay.material=silver
	surface.material_override.albedo_texture=gate.get_texture()

func next_environment() -> void:
	var id:int=room.s.hour*3+room.s.weather
	if palette==id and quality==room.quality_in_use:
		reflected.environment.ambient_light_energy=room.env.ambient_light_energy
		reflected.environment.ambient_light_color=room.env.ambient_light_color
		return
	palette=id
	quality=room.quality_in_use
	var copy:Environment=room.env.duplicate()
	if "rtgi_enabled" in copy:copy.set("rtgi_enabled",false)
	copy.ssil_enabled=false
	copy.ssr_enabled=false
	copy.volumetric_fog_enabled=false
	copy.glow_enabled=false
	copy.ssao_enabled=quality>0
	# The main camera tone maps once. The off-axis feed stays linear until
	# it reaches the silvered pane, just like light returning from a mirror.
	copy.tonemap_mode=Environment.TONE_MAPPER_LINEAR
	copy.tonemap_exposure=1.
	reflected.environment=copy

func redraw_interval(agile:bool,eye_moving:bool,distance_sq:float) -> float:
	# Close reflected motion is sensitive to skipped frames.
	# Keep the existing idle/distant cadence and the low preset.
	if room.s.mirror_detail>0 and room.quality_in_use>0 and distance_sq<=2.56 and (eye_moving or writing or room.hands.engaged):
		return 0.
	return .020 if agile else (.055 if room.mode=="mirror" else .113)

func fit_buffer(cam:Camera3D,moving:bool) -> void:
	if last_resize<.42:return
	var size_:=pane_size()
	var top:=optical_center()+Vector3.UP*size_.y*.481
	var bottom:=optical_center()+Vector3.DOWN*size_.y*.481
	if cam.is_position_behind(top) or cam.is_position_behind(bottom):return
	var visual_height:=cam.unproject_position(top).distance_to(cam.unproject_position(bottom))
	var near_work:bool=room.mode=="mirror"
	var ceiling:= (1632 if near_work else 672) if room.quality_in_use==3 else (960 if near_work else 624)
	if room.quality_in_use==0:ceiling=624 if near_work else 480
	var factor:=1.13 if near_work else (.78 if moving else .96)
	if vanity_active and room.quality_in_use>0 and cam.global_position.distance_squared_to(VANITY_CENTER)<1.44:
		# Give a close face a little more detail without
		# changing ordinary walking or the lowest render budget.
		ceiling=maxi(ceiling,768)
	match int(room.s.mirror_detail):
		0:
			ceiling=552
			factor*=.8
		2:
			ceiling=(1728 if near_work else 1056) if room.quality_in_use>0 else 704
			factor*=1.15
	var height:=clampi(roundi(visual_height*factor/48.)*48,288,ceiling)
	if previous_vanity==vanity_active and absi(height-gate.size.y)<84:return
	gate.size=Vector2i(roundi(height*size_.x/size_.y),height)
	last_resize=0.

func center() -> Vector3:return to_global(Vector3(0,0,DEPTH))

func pane_size() -> Vector2:return VANITY_SIZE if vanity_active else Vector2(W,H)

func optical_center() -> Vector3:return VANITY_CENTER if vanity_active else center()

func optical_basis() -> Basis:return VANITY_BASIS if vanity_active else global_basis

func vanity_needed(cam:Camera3D) -> bool:
	# The cabinet is mounted on the washroom side of a solid partition.
	# A room bounds gate prevents a feed through that partition.
	var p:=cam.global_position
	if p.x<.47 or p.x>3.24 or p.z< -5.54 or p.z>VANITY_CENTER.z-.10:return false
	for xy in [Vector2.ZERO,Vector2(-.46,-.45),Vector2(.46,-.45),Vector2(-.46,.45),Vector2(.46,.45)]:
		if cam.is_position_in_frustum(VANITY_CENTER+Vector3(xy.x*VANITY_SIZE.x,xy.y*VANITY_SIZE.y,0.)):return true
	return false

func uv_for_ray(cam:Camera3D,p:Vector2) -> Vector2:
	var origin:=cam.project_ray_origin(p)
	var ray:=cam.project_ray_normal(p)
	var dot:=ray.dot(global_basis.z)
	if absf(dot)<.00001:return Vector2(-1,-1)
	var distance:float=(center()-origin).dot(global_basis.z)/dot
	if distance<=0:return Vector2(-1,-1)
	var local:=to_local(origin+ray*distance)
	return Vector2(local.x/W+.5,.5-local.y/H)

func on_glass(uv:Vector2) -> bool:
	if not Rect2(0,0,1,1).has_point(uv):return false
	var y:float=(.5-uv.y)*H
	var spring:=H*.5-W*.5
	return y<=spring or Vector2((uv.x-.5)*W,y-spring).length_squared()<=W*W*.25

func needed(cam:Camera3D) -> bool:
	var sep:=to_local(cam.global_position)
	if sep.z<=DEPTH+.033 or sep.length_squared()>66.:return false
	for corner in [Vector3.ZERO,Vector3(-W*.47,-H*.46,0),Vector3(W*.47,-H*.46,0),Vector3(-W*.47,H*.30,0),Vector3(W*.47,H*.30,0),Vector3(0,H*.48,0)]:
		if cam.is_position_in_frustum(to_global(corner)):return true
	return on_glass(uv_for_ray(cam,cam.get_viewport().get_visible_rect().size*.5))

func project(cam:Camera3D,moving:=false) -> void:
	ensure_view()
	if previous_vanity!=vanity_active:
		last_resize=1.
		surface.hide()
		vanity.hide()
	fit_buffer(cam,moving)
	finish_overlay.visible=not vanity_active
	scene_copy.sync()
	next_environment()
	var dim:bool=room.s.hour>=3
	resident_bounce.light_energy=(.31 if not dim else (.16 if room.s.lamp else .03))
	resident_bounce.visible=room.mode=="mirror" and room.quality_in_use>0
	if vanity_active:
		# The practical is already reflected as a direct light. This small
		# face-only wall bounce restores what the private raster pass omits.
		var light_level:float=room.home.lighting.level.get("Vanity",0.)
		resident_bounce.light_color=Color("#fff1df")
		resident_bounce.light_energy=(.12 if dim else .22)+.32*light_level/3.
		resident_bounce.visible=true
		resident_bounce.global_position=VANITY_CENTER+Vector3(.22,.31,-.13)
	else:
		resident_bounce.light_color=Color(.97,.96,.92)
		resident_bounce.global_position=to_global(Vector3(-.42,.54,.12))
		if resident.portrait_enabled() and room.mode=="mirror":
			# The reflected raster scenario has zero indirect bounce. Use
			# the actual bedroom circuit as well as the separate desk lamp;
			# previously the portrait went dark with the ceiling light on.
			var bedroom:float=room.home.lighting.level.get("Bedroom",0.)/3.
			var actual:=maxf(bedroom,.55 if room.s.lamp else 0.)
			resident_bounce.light_energy=(.19 if not dim else .024)+(actual*.61 if dim else actual*.17)
			resident_bounce.light_color=Color("#fff1dd") if dim and actual>.04 else Color("#f3f4f6")
			resident_bounce.global_position=to_global(Vector3(-.30,.37,.24))
			resident_bounce.visible=true
	var at:=optical_center()
	var basis_:=optical_basis()
	var n:=basis_.z.normalized()
	var d:float=(cam.global_position-at).dot(n)
	if d<.034:return
	var image_eye:=cam.global_position-2.*d*n
	var optical:=Basis(-basis_.x,basis_.y,-n).orthonormalized()
	# The physical glass is the near plane of the off-axis camera. Walls
	# between the reflected eye and that plane are clipped by projection.
	var near_:=d+.002
	var magnify:=near_/d
	var offset:=Vector2((at-image_eye).dot(optical.x),(at-image_eye).dot(optical.y))*magnify
	if cam.global_position.distance_squared_to(previous_eye)>.00000016 or gate.size!=previous_size or previous_vanity!=vanity_active:
		reflected.global_transform=Transform3D(optical,image_eye)
		reflected.set_frustum(pane_size().y*magnify,offset,near_,d+29.)
	gate.render_target_update_mode=SubViewport.UPDATE_ONCE
	surface.visible=not vanity_active
	vanity.visible=vanity_active
	previous_vanity=vanity_active
	previous_eye=cam.global_position
	previous_direction=cam.global_basis.z
	previous_size=gate.size
	update_count+=1

func breathe() -> void:
	wipe.fill(Color.WHITE)
	mask.update(wipe)
	mist=.94
	clarity=0.
	writing=false
	last_uv=Vector2(-10,-10)
	silver.set_shader_parameter("mist",mist)
	room.sfx("breath",center(),-12.)
	room.hud.tell("玻璃起雾了。按住左键，可以写一行字。")

func open() -> void:
	if room.mode!="play":return
	vanity_active=false
	old_pose=room.camera.transform
	old_fov=room.camera.fov
	room.set_mode("mirror")
	room.hud.notice=""
	var local:=to_local(old_pose.origin)
	# Walking up to a dressing mirror should leave room to see both shoulders.
	# Keep a little approach-side bias rather than jumping to a fixed centre.
	var glance:=Vector2(clampf(local.x*.63,-.13,.13),clampf(local.y,-.16,.26))
	var eye:=to_global(Vector3(glance.x,glance.y,.61))
	var near_pose:=Transform3D(Basis.IDENTITY,eye).looking_at(to_global(Vector3(glance.x*.45,glance.y*.86,DEPTH)))
	stance=Vector3(eye.x,room.player.position.y,eye.z)+global_basis.z*.07
	approach=create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	approach.tween_property(room.camera,"global_transform",near_pose,.29)
	approach.tween_property(room.camera,"fov",64.,.29)
	resident.body_yaw=PI*.5
	resident.pose(.19)
	project(room.camera)

func close() -> void:
	if approach:approach.kill()
	writing=false
	finger=null
	room.camera.transform=old_pose
	room.camera.fov=old_fov
	room.set_mode("play")

func touch_uv(uv:Vector2) -> void:
	if not on_glass(uv):
		last_uv=Vector2(-10,-10)
		finger=null
		return
	finger=to_global(Vector3((uv.x-.5)*W,(.5-uv.y)*H,DEPTH+.005))
	var dim:=Vector2(wipe.get_size())
	var pt:=uv*dim
	var from:Vector2=last_uv*dim if last_uv.x>-.1 else pt
	var steps:=maxi(1,ceili(pt.distance_to(from)/2.8))
	for k in steps:
		var center_px:=from.lerp(pt,float(k+1)/steps)
		for iy in range(maxi(0,floori(center_px.y-5)),mini(wipe.get_height(),ceili(center_px.y+6))):
			for ix in range(maxi(0,floori(center_px.x-5)),mini(wipe.get_width(),ceili(center_px.x+6))):
				var d:=Vector2(ix,iy).distance_to(center_px)
				if d>5.:continue
				var c:=minf(wipe.get_pixel(ix,iy).r,smoothstep(2.8,5.,d))
				wipe.set_pixel(ix,iy,Color(c,c,c))
	mask_dirty=true
	clarity+=minf(steps*.0006,.03)
	last_uv=uv

func input(event:InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		writing=event.pressed
		last_uv=Vector2(-10,-10)
		if writing:touch_uv(uv_for_ray(room.camera,event.position))
		else:finger=null
	if event is InputEventMouseMotion and writing:touch_uv(uv_for_ray(room.camera,event.position))
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_R:breathe()
			KEY_ESCAPE,KEY_E:close()
			KEY_P:room.take_photo()
			KEY_G:
				wipe.fill(Color.BLACK)
				mask.update(wipe)
				mist=0.
				silver.set_shader_parameter("mist",0.)
				room.sfx("linen",center(),-13.)

func publish_reactive_glass(active:bool) -> void:
	if room.quality_in_use!=3:return
	var region:=Rect2()
	if active:
		var cam:Camera3D=room.camera
		var basis_:=optical_basis()
		var middle:=optical_center()
		var half:=pane_size()*.5
		var viewport_size:=cam.get_viewport().get_visible_rect().size
		if viewport_size.x>=1. and viewport_size.y>=1. and cam.global_position.distance_squared_to(middle)<6.76:
			var first:=true
			var valid:=true
			for corner:Vector2 in [Vector2(-1.,-1.),Vector2(-1.,1.),Vector2(1.,-1.),Vector2(1.,1.)]:
				var at:=middle+basis_.x*(half.x*corner.x)+basis_.y*(half.y*corner.y)
				if cam.is_position_behind(at):
					valid=false
					break
				var pixel:=cam.unproject_position(at)/viewport_size
				region=Rect2(pixel,Vector2.ZERO) if first else region.expand(pixel)
				first=false
			region=region.grow(.004).intersection(Rect2(0.,0.,1.,1.)) if valid else Rect2()
	room.finish_resolve.set_reactive_mirror(region)

func _process(delta:float) -> void:
	if not room or not room.ready_for_play:return
	if DisplayServer.get_name()=="headless":return
	timer+=delta
	last_resize+=delta
	if mask_dirty:
		mask.update(wipe)
		mask_dirty=false
	if mist>0.:
		var decay:=.013 if room.s.weather==1 else .019
		mist=maxf(0.,mist-delta*decay)
		silver.set_shader_parameter("mist",mist)
	var active_view:bool=not room.get_viewport().disable_3d and room.mode not in ["sleep","post_folio","post_read","harbour_ticket","lab","journal","ferry_notes","inspect","computer","tea"]
	vanity_active=active_view and room.mode!="mirror" and vanity_needed(room.camera)
	visible_to_eye=active_view and (vanity_active or needed(room.camera))
	publish_reactive_glass(visible_to_eye)
	var see_feet:bool=active_view and room.mode=="play" and room.pitch<-.59 and bool(room.s.hand)
	if see_feet:resident.pose(delta)
	resident.render_lower(see_feet)
	if not visible_to_eye:
		if gate:gate.render_target_update_mode=SubViewport.UPDATE_DISABLED
		# Retain the last frame through a small cadence interval, not while
		# presenting a different mirror through a photo/panel transition.
		if not active_view:vanity.hide()
		timer=0.
		return
	var moved:=previous_eye.distance_squared_to(room.camera.global_position)>.000004
	var turned:=previous_direction.dot(room.camera.global_basis.z)<.99972
	var lighting_changes:bool=room.home.lighting.dirty>0.0
	var agile:bool=moved or turned or writing or lighting_changes or resident.blink_phase>=0. or room.hands.engaged
	var cadence:=redraw_interval(agile,moved or turned,room.camera.global_position.distance_squared_to(optical_center()))
	if room.s.mirror_detail==0:cadence*=1.60
	if not gate or previous_vanity!=vanity_active:cadence=0.
	if timer<cadence:return
	ensure_view()
	if room.entered:
		resident.show()
		if not see_feet:resident.pose(clampf(timer,delta,.19))
		if resident.groom:
			resident.groom.visible=room.mode=="mirror" or room.camera.global_position.distance_squared_to(optical_center())<5.29
	timer=0.
	project(room.camera,agile)
