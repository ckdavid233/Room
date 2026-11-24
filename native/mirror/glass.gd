extends Node3D
const W:=.690
const H:=1.470
const DEPTH:=.014
const LAYER:=1<<12
var room
var resident=preload("res://mirror/resident.gd").new()
var scene_copy=preload("res://mirror/reflection_world.gd").new()
var gate:SubViewport
var reflected:Camera3D
var silver:=ShaderMaterial.new()
var surface:=MeshInstance3D.new()
var wipe:=Image.create_empty(192,410,false,Image.FORMAT_L8)
var mask:ImageTexture
var mist:=0.
var writing:=false
var last_uv:=Vector2(-10,-10)
var finger:Variant=null
var old_pose:Transform3D
var old_fov:=64.
var timer:=0.
var actor_time:=0.
var update_count:=0
var visible_to_eye:=false
var palette:=-1
var quality:=-1
var previous_eye:=Vector3(80,80,80)
var clarity:=0.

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
	add_child(resident)
	resident.setup(room)
	resident.hide()
	add_child(scene_copy)
	room.room_probe.cull_mask&=~(LAYER|resident.LAYER)

func ensure_view() -> void:
	if gate:return
	gate=SubViewport.new()
	var height:=704 if room.quality_in_use>0 else 512
	gate.size=Vector2i(roundi(height*W/H),height)
	gate.world_3d=World3D.new()
	gate.render_target_update_mode=SubViewport.UPDATE_DISABLED
	room.add_child(gate)
	resident.reparent(gate,false)
	scene_copy.setup(room,gate.world_3d,LAYER|(1<<7))
	reflected=Camera3D.new()
	gate.add_child(reflected)
	reflected.current=true
	reflected.keep_aspect=Camera3D.KEEP_HEIGHT
	reflected.cull_mask=room.camera.cull_mask&~LAYER&~(1<<7)|resident.LAYER
	var finish:=ColorRect.new()
	gate.add_child(finish)
	finish.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	finish.material=silver
	surface.material_override.albedo_texture=gate.get_texture()

func next_environment() -> void:
	var id:int=room.s.hour*3+room.s.weather
	if palette==id and quality==room.quality_in_use:return
	palette=id
	quality=room.quality_in_use
	var copy:Environment=room.env.duplicate()
	if "rtgi_enabled" in copy:copy.set("rtgi_enabled",false)
	copy.ssil_enabled=false
	copy.ssr_enabled=false
	copy.volumetric_fog_enabled=false
	copy.glow_enabled=false
	copy.ssao_enabled=quality>0
	reflected.environment=copy

func center() -> Vector3:return to_global(Vector3(0,0,DEPTH))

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

func project(cam:Camera3D) -> void:
	ensure_view()
	scene_copy.sync()
	next_environment()
	var at:=center()
	var n:=global_basis.z.normalized()
	var d:float=(cam.global_position-at).dot(n)
	if d<.034:return
	var image_eye:=cam.global_position-2.*d*n
	var optical:=Basis(-global_basis.x,global_basis.y,-n).orthonormalized()
	# The physical glass is the near plane of the off-axis camera. Walls
	# between the reflected eye and that plane are clipped by projection.
	var near_:=d+.002
	var magnify:=near_/d
	var offset:=Vector2((at-image_eye).dot(optical.x),(at-image_eye).dot(optical.y))*magnify
	if cam.global_position.distance_squared_to(previous_eye)>.00000016:
		reflected.global_transform=Transform3D(optical,image_eye)
		reflected.set_frustum(H*magnify,offset,near_,d+29.)
	gate.render_target_update_mode=SubViewport.UPDATE_ONCE
	surface.show()
	previous_eye=cam.global_position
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
	old_pose=room.camera.transform
	old_fov=room.camera.fov
	room.set_mode("mirror")
	room.hud.notice=""
	room.camera.global_position=to_global(Vector3(-.03,.194,.585))
	room.camera.look_at(to_global(Vector3(0,.16,.014)))
	room.camera.fov=65.
	resident.body_yaw=PI*.5
	resident.pose(.19)
	project(room.camera)

func close() -> void:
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
	finger=to_global(Vector3((uv.x-.5)*W,(.5-uv.y)*H,DEPTH+.045))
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
	mask.update(wipe)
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

func _process(delta:float) -> void:
	if not room or not room.ready_for_play:return
	timer+=delta
	actor_time+=delta
	if mist>0.:
		var decay:=.013 if room.s.weather==1 else .019
		mist=maxf(0.,mist-delta*decay)
		silver.set_shader_parameter("mist",mist)
	if timer<.034:return
	var active_view:bool=not room.get_viewport().disable_3d and room.mode not in ["sleep","post_folio","post_read","harbour_ticket","lab","journal","ferry_notes","inspect","computer","tea"]
	visible_to_eye=active_view and needed(room.camera)
	if visible_to_eye:ensure_view()
	if visible_to_eye and room.entered and actor_time>=.034:
		resident.show()
		resident.pose(minf(.19,actor_time),finger)
		actor_time=0.
	if not visible_to_eye:
		if gate:gate.render_target_update_mode=SubViewport.UPDATE_DISABLED
		timer=0.
		return
	var moved:=previous_eye.distance_squared_to(room.camera.global_position)>.000015
	var cadence:=.041 if writing else (.058 if moved or room.mode=="mirror" else .105)
	if room.quality_in_use==0:cadence*=1.27
	if timer<cadence:return
	timer=0.
	project(room.camera)
