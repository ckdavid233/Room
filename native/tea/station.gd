extends Node3D

const Brew=preload("res://tea/brewing.gd")
const TIP:=Vector3(.146,.154,.006)
const POT_TIP:=Vector3(.098,.072,0)
const AT:=Vector3(-2.65,0.,2.555)
const CUP_TITLE:="渡口茶盏"
var room
var d:Dictionary
var model:Node3D
var kettle:Node3D
var pot:Node3D
var basket:Node3D
var gauge:Node3D
var task_lamp:=SpotLight3D.new()
var tins:Array[Node3D]=[]
var kettle_home:Vector3
var pot_home:Vector3
var cup_home:Vector3
var basket_home:Vector3
var cup:RigidBody3D
var cup_liquid:MeshInstance3D
var pot_liquid:MeshInstance3D
var kettle_steam:MeshInstance3D
var pot_steam:MeshInstance3D
var drip:MeshInstance3D
var stream_mat:=ShaderMaterial.new()
var wet_tea:=ShaderMaterial.new()
var cup_tea:=ShaderMaterial.new()
var wet_mark:MeshInstance3D
var wet_mat:=StandardMaterial3D.new()
var heater:=AudioStreamPlayer3D.new()
var pouring:=AudioStreamPlayer3D.new()
var panel
var previous_camera:=Transform3D.IDENTITY
var original_fov:=64.
var working:=false
var holding:=false
var tilt:=0.
var aim:=Vector2.ZERO
var serving:=false
var service_time:=0.
var service_amount:=0.
var service_delivered:=0.
var spilled:=0.
var spill_point:=Vector3.ZERO
var lid_motion:=0.
var seated_cup:=false
var drinking:=false
var drink_clock:=0.
var sip_start:=Transform3D.IDENTITY
var return_to_hand:=false
var tick:=0.
var update_timer:=0.
var water_running:=false

func setup(game) -> void:
	room=game
	d=Brew.restore(room.s.tea)
	room.s.tea=d
	position=AT
	rotation.y=PI
	model=preload("res://tea/harbour-tea.glb").instantiate()
	add_child(model)
	kettle=model.find_child("TeaKettle",true,false)
	pot=model.find_child("BrewPot",true,false)
	basket=model.find_child("TeaInfuser",true,false)
	gauge=model.find_child("GaugeNeedle",true,false)
	var vessel:Node3D=model.find_child("TeaCup",true,false)
	for i in 3:tins.append(model.find_child("TeaTin%d"%i,true,false))
	kettle_home=kettle.position
	pot_home=pot.position
	basket_home=basket.position
	gauge.reparent(kettle,true)
	cup_home=vessel.position
	var shape:=CylinderShape3D.new()
	shape.radius=.0405
	shape.height=.067
	cup=room.props.body(CUP_TITLE,.126,to_global(cup_home),shape,room.s.props)
	vessel.reparent(cup,false)
	vessel.transform=Transform3D.IDENTITY
	room.make_block(to_global(Vector3(0,.761,0)),Vector3(.802,.030,.394),"tea")
	room.make_block(to_global(Vector3(0,.247,0)),Vector3(.758,.025,.348),"tea")
	for x in [-.346,.346]:
		for z in [-.143,.144]:
			room.make_block(to_global(Vector3(x,.38,z)),Vector3(.040,.74,.040),"tea")
	room.make_block(to_global(kettle_home+Vector3(-.015,.076,0)),Vector3(.245,.156,.164),"tea")
	room.make_block(to_global(pot_home+Vector3(0,.043,0)),Vector3(.159,.085,.112),"tea")
	room.make_block(to_global(Vector3(.059,.83,-.14)),Vector3(.351,.108,.078),"tea")
	room.make_block(to_global(cup_home-Vector3.UP*.038),Vector3(.085,.010,.085),"tea")
	add_child(task_lamp)
	task_lamp.position=Vector3(-.166,1.425,-.041)
	task_lamp.look_at(to_global(Vector3(.052,.816,.033)))
	task_lamp.light_color=Color("#ffdfb5")
	task_lamp.light_size=.056
	task_lamp.spot_range=2.18
	task_lamp.spot_angle=53
	task_lamp.spot_angle_attenuation=.64
	task_lamp.spot_attenuation=.80
	task_lamp.shadow_enabled=true
	task_lamp.shadow_bias=.027
	task_lamp.light_energy=0.
	wet_tea.shader=preload("res://tea/liquid.gdshader")
	cup_tea.shader=preload("res://tea/liquid.gdshader")
	cup_liquid=disc(cup,.038,cup_tea)
	pot_liquid=disc(pot,.0376,wet_tea)
	dry_tray()
	drip=make_stream()
	kettle_steam=steam(.14,.178)
	pot_steam=steam(.126,.133)
	audio(heater,"simmer",kettle_home+Vector3.UP*.07)
	audio(pouring,"tea_pour",pot_home+Vector3.UP*.07)
	panel=preload("res://tea/tea_panel.gd").new()
	room.layer.add_child(panel)
	panel.station=self
	refresh_visuals()
	set_process(true)

func audio(source:AudioStreamPlayer3D,id:String,at:Vector3) -> void:
	add_child(source)
	source.position=at
	source.bus="Room"
	source.stream=load("res://audio/"+id+".ogg")
	source.stream.loop=true
	source.unit_size=1.3
	source.max_distance=9.
	source.attenuation_filter_cutoff_hz=12000

func disc(parent:Node3D,r:float,mat:Material) -> MeshInstance3D:
	var mesh:=CylinderMesh.new()
	mesh.top_radius=r
	mesh.bottom_radius=r*.994
	mesh.height=.0012
	mesh.radial_segments=54
	var part:MeshInstance3D=room.props.visual(parent,mesh,mat,Vector3.ZERO)
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return part

func dry_tray() -> void:
	wet_mat.albedo_color=Color(.083,.070,.041,.40)
	wet_mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	wet_mat.metallic=.23
	wet_mat.roughness=.16
	wet_mark=disc(self,.044,wet_mat)
	wet_mark.hide()

func steam(width:float,height:float) -> MeshInstance3D:
	var mesh:=QuadMesh.new()
	mesh.size=Vector2(width,height)
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://tea/steam.gdshader")
	var node:MeshInstance3D=room.props.visual(self,mesh,mat,Vector3.ZERO)
	node.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.hide()
	return node

func make_stream() -> MeshInstance3D:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y in 15:
		for x in 8:
			for corner in [Vector2(0,0),Vector2(0,1),Vector2(1,0),Vector2(1,0),Vector2(0,1),Vector2(1,1)]:
				var uv:Vector2=(Vector2(x,y)+corner)/Vector2(8,15)
				st.set_uv(uv)
				st.set_normal(Vector3.FORWARD)
				st.add_vertex(Vector3(sin(uv.x*TAU)*.004,uv.y*.14,cos(uv.x*TAU)*.004))
	stream_mat.shader=preload("res://tea/stream.gdshader")
	var result:MeshInstance3D=room.props.visual(self,st.commit(),stream_mat,Vector3.ZERO)
	result.custom_aabb=AABB(Vector3(-.43,.72,-.23),Vector3(.92,.57,.48))
	result.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	result.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	result.hide()
	return result

func open() -> void:
	if working or room.mode!="play":return
	previous_camera=room.camera.global_transform
	original_fov=room.camera.fov
	working=true
	task_lamp.light_energy=.94
	holding=false
	aim=Vector2.ZERO
	room.set_mode("tea")
	room.camera.global_position=to_global(Vector3(.105,1.38,.66))
	room.camera.look_at(to_global(Vector3(.155,.845,-.023)))
	room.camera.fov=43
	panel.show()
	panel.queue_redraw()

func close() -> void:
	if not working:return
	holding=false
	working=false
	task_lamp.light_energy=0.
	panel.hide()
	room.camera.global_transform=previous_camera
	room.camera.fov=original_fov
	room.set_mode("play")
	room.save_game()

func on_dock() -> bool:
	return not seated_cup and not drinking and cup.global_position.distance_to(to_global(cup_home))<.059 and cup.global_basis.y.dot(Vector3.UP)>.87

func return_cup() -> bool:
	if room.props.held!=cup or room.camera.global_position.distance_to(to_global(cup_home))>1.9:return false
	var hit:Dictionary=room.props.hand_ray(room.camera,2.3)
	if hit.is_empty() or hit.position.distance_to(to_global(cup_home))>.51:return false
	room.props.put_down(cup,Transform3D(Basis(Vector3.UP,rotation.y),to_global(cup_home)+Vector3.UP*.003))
	room.sfx("ceramic",cup.global_position,-12)
	room.hud.tell("茶盏已放回杯托。")
	room.save_game()
	return true

func pick_cup() -> void:
	if serving or drinking:return
	if not on_dock():
		panel.say("茶盏在房间里，可以拿起它，对准茶盘按 F 归位。")
		return
	close()
	room.props.take(cup)
	room.hud.tell("R  啜饮    /    对准茶盘按 F 归位    /    靠近皮椅按 T 坐下")

func select_leaf(index:int) -> void:
	if serving or tilt>.05 or d.brew>1.:
		panel.say("先把壶里的茶斟完，或清洗滤壶换一泡。")
		return
	d.leaf=clampi(index,0,2)
	lid_motion=.72
	d.strained=false
	room.sfx("tea_leaves",to_global(pot_home),-4)
	room.save_game()

func refill() -> void:
	if tilt>.05 or serving:return
	d.temp=(d.water*d.temp+(320.-d.water)*22.)/320.
	d.water=320.
	room.sfx("water",to_global(kettle_home),-8)
	panel.say("水壶已加到 320 ml。")
	room.save_game()

func switch_heat() -> void:
	if holding or serving:return
	if d.water<2.:
		panel.say("水壶空了，先加水。")
		return
	d.heating=not d.heating
	room.sfx("switch",to_global(kettle_home),-9)
	room.save_game()

func pour(on:bool) -> void:
	if not on:
		holding=false
		return
	if serving or d.strained or d.water<2. or d.brew>=163.5:
		panel.say("水壶空了，请加水。" if d.water<2. else "请先斟茶或清洗滤壶。")
		return
	if d.temp<49.:
		panel.say("先打开炉盘，让水温升起来。")
		return
	d.heating=false
	holding=true

func serve() -> void:
	if serving or tilt>.05 or d.brew<6.:return
	if not on_dock():
		panel.say("请先把茶盏放回圆形杯托。")
		return
	if d.cup>97.:
		panel.say("茶盏已经盛满。")
		return
	d.strained=true
	serving=true
	service_time=0.
	service_delivered=0.
	service_amount=minf(d.brew,100.-d.cup)
	d.cup_batch=d.id
	d.cup_leaf=d.leaf
	d.cup_strength=d.extraction
	room.sfx("tongs",to_global(pot_home),-13)
	room.save_game()

func rinse() -> void:
	if serving or tilt>.04:return
	d.brew=0.
	d.time=0.
	d.extraction=0.
	d.strained=false
	holding=false
	room.sfx("water",to_global(pot_home),-9)
	panel.say("滤壶已清洗，可以换下一种茶。")
	room.save_game()

func clear_cup() -> void:
	if serving or not on_dock():return
	d.cup=0.
	room.sfx("water",cup.global_position,-12)
	room.save_game()

func kettle_motion(dt:float) -> void:
	tilt=move_toward(tilt,1. if holding else 0.,dt*(1.5 if holding else 2.1))
	var swing:=smoothstep(0,.90,tilt)
	kettle.rotation.z=-.84*swing
	var nozzle:Vector3=pot_home+Vector3(-.022+aim.x,.225,.002+aim.y)
	var lifted:=nozzle-kettle.basis*TIP
	kettle.position=kettle_home.lerp(lifted,smoothstep(0,.49,tilt))+Vector3.UP*.063*sin(smoothstep(0,.49,tilt)*PI)
	if tilt<.50 or d.water<.1 or d.brew>=163.9:
		if d.water<.1 or d.brew>=163.9:holding=false
		return
	var start:=kettle.position+kettle.basis*TIP
	var velocity:=Vector3(.117+.05*swing,-.04,0)
	var height:float=pot_home.y+.052+clampf(d.brew/164.,0,1)*.029
	var tip:=show_stream(start,velocity,height,false,tilt)
	var good:=Vector2(tip.x-pot_home.x,tip.z-pot_home.z).length()<.040
	var rate:=maxf(0.,(tilt-.47)/.53)*58.
	var drawn:=minf(d.water,dt*rate)
	d.water-=drawn
	if good:Brew.add_water(d,drawn)
	else:
		spilled=minf(50.,spilled+drawn)
		spill_point=Vector3(tip.x,.777,tip.z)

func serve_motion(dt:float) -> void:
	service_time+=dt
	var duration:=maxf(.65,service_amount/68.)
	var phase:=smoothstep(0,.58,service_time)*(1.-smoothstep(.58+duration,1.13+duration,service_time))
	var lip:Vector3=to_local(cup.global_position)+Vector3(-.017,.143,0)
	pot.rotation.z=-.85*phase
	pot.position=pot_home.lerp(lip-pot.basis*POT_TIP,phase)+Vector3.UP*.054*sin(phase*PI)
	if service_time>=.58 and service_time<.58+duration and on_dock():
		var portion:=minf(service_amount-service_delivered,(service_amount/duration)*dt)
		if portion>0.:
			fill_cup(portion)
			var tip:=pot.position+pot.basis*POT_TIP
			var surf:float=to_local(cup.global_position).y-.019+.048*clampf(d.cup/100.,0,1)
			show_stream(tip,Vector3(.112,-.031,0),surf,true,phase)
	if service_time>=1.13+duration:
		if on_dock():fill_cup(minf(d.brew,service_amount-service_delivered))
		serving=false
		pot.position=pot_home
		pot.rotation=Vector3.ZERO
		room.sfx("ceramic",to_global(pot_home),-13)
		if d.brew<.5:d.brew=0.
		room.save_game()

func fill_cup(ml:float) -> void:
	ml=clampf(ml,0.,minf(d.brew,100.-d.cup))
	if ml<=0.:return
	d.cup_temp=(d.cup*d.cup_temp+ml*d.brew_temp)/(d.cup+ml)
	d.cup+=ml
	d.brew-=ml
	service_delivered+=ml

func show_stream(start:Vector3,velocity:Vector3,plane:float,amber:bool,strength:float) -> Vector3:
	var dt:float=(velocity.y+sqrt(maxf(0.,velocity.y**2+19.62*(start.y-plane))))/9.81
	stream_mat.set_shader_parameter("nozzle",start)
	stream_mat.set_shader_parameter("velocity",velocity)
	stream_mat.set_shader_parameter("flight",dt)
	stream_mat.set_shader_parameter("amber",amber)
	stream_mat.set_shader_parameter("width",lerpf(.0014,.0034,strength))
	drip.show()
	water_running=true
	return start+velocity*dt+Vector3.DOWN*4.905*dt*dt

func drink() -> void:
	if drinking or (room.props.held!=cup and not seated_cup):return
	if d.cup<2.:
		room.hud.tell("茶盏空了，可以回茶台再斟。")
		return
	return_to_hand=not seated_cup
	sip_start=room.camera.global_transform.affine_inverse()*cup.global_transform
	room.props.release()
	cup.add_collision_exception_with(room.player)
	cup.freeze=true
	drinking=true
	drink_clock=0.
	room.sfx("tea_sip",room.camera.global_position,-9)
	if d.logged!=d.cup_batch:
		d.logged=d.cup_batch
		d.tastings.append({"leaf":d.cup_leaf,"strength":d.cup_strength,"day":room.s.day,"temperature":d.initial_temp,"seconds":d.time})
		while d.tastings.size()>36:d.tastings.pop_front()
	d.cup=maxf(0.,d.cup-31.)
	room.hud.tell("%s · %s"%[Brew.LEAVES[d.cup_leaf],Brew.note(d.cup_leaf,d.cup_strength)])
	room.save_game()

func seat_with_cup() -> void:
	if room.props.held!=cup or room.camera.global_position.distance_to(room.reading.position)>1.85:
		room.hud.tell("带着茶盏，走到皮椅旁再按 T。")
		return
	room.props.release()
	cup.freeze=true
	seated_cup=true
	cup.add_collision_exception_with(room.player)
	room.reading.sit()

func finish_seat() -> void:
	if not seated_cup:return
	drinking=false
	seated_cup=false
	return_grip()

func return_grip() -> void:
	# Jolt can still hold the cup's last frozen transform on the render tick.
	# Resume at the hand, even when the player moved during their sip.
	var cam:Camera3D=room.camera
	var reach:Vector3=cam.to_global(Vector3(.075,-.11,-.44))
	var hit:Dictionary=room.ray(cam.global_position,reach)
	if not hit.is_empty() and hit.collider!=cup:reach=hit.position+hit.normal*.059
	var hand:=Transform3D(Basis(Vector3.UP,cup.rotation.y),reach)
	cup.freeze=false
	room.props.put_down(cup,hand)
	room.props.take(cup)

func hand_motion(dt:float) -> void:
	var cam:Camera3D=room.camera
	if drinking:
		drink_clock+=dt
		var f:=smoothstep(0,.32,drink_clock)*(1.-smoothstep(.58,.93,drink_clock))
		var rest:=cam.global_transform*sip_start
		if seated_cup:rest=cam.global_transform*Transform3D(Basis.IDENTITY,Vector3(.18,-.20,-.36))
		var target:Transform3D=cam.global_transform*Transform3D(Basis(Vector3.RIGHT,-.65),Vector3(.031,-.071,-.098))
		cup.global_transform=rest.interpolate_with(target,f)
		if drink_clock>=.93:
			drinking=false
			if return_to_hand:
				if room.mode=="play":return_grip()
				else:
					cup.remove_collision_exception_with(room.player)
					cup.freeze=false
	elif seated_cup:
		cup.global_transform=cam.global_transform*Transform3D(Basis.IDENTITY,Vector3(.18,-.20,-.36))

func sounds() -> void:
	if DisplayServer.get_name()=="headless":return
	var simmer:bool=d.heating and d.temp>32.
	if simmer and not heater.playing:heater.play()
	elif not simmer and heater.playing:heater.stop()
	heater.volume_db=lerpf(-23.,-8.,clampf((d.temp-30.)/68.,0,1))
	if water_running and not pouring.playing:pouring.play()
	elif not water_running and pouring.playing:pouring.stop()
	pouring.volume_db=-6. if serving else lerpf(-22.,-7.,tilt)
	pouring.pitch_scale=1.05+.15*clampf(d.brew/164.,0,1)

func refresh_visuals() -> void:
	gauge.rotation.y=deg_to_rad(217.-clampf(d.temp,0,100)*2.525)
	var brewed:=float(d.brew)/164.
	pot_liquid.visible=d.brew>1.
	pot_liquid.position.y=.029+.049*sqrt(brewed)
	pot_liquid.scale=Vector3(.83+.17*brewed,1,.83+.17*brewed)
	wet_tea.set_shader_parameter("pigment",Brew.color(d.leaf,d.extraction))
	wet_tea.set_shader_parameter("ripples",tilt)
	wet_tea.set_shader_parameter("fill",brewed)
	# A free tea surface stays close to horizontal in a tilting ceramic cup.
	cup_liquid.visible=d.cup>1.1
	var fill:=clampf(d.cup/100.,0,1)
	cup_liquid.position.y=-.019+.047*pow(fill,.66)
	var rad:=.57+.43*pow(fill,.43)
	cup_liquid.scale=Vector3(rad,1,rad)
	var up:=cup.global_basis.inverse()*Vector3.UP
	var q:=Quaternion(Vector3.UP,up.normalized())
	cup_liquid.quaternion=Quaternion.IDENTITY.slerp(q,minf(.76,.16/maxf(.16,q.get_angle())))
	cup_tea.set_shader_parameter("pigment",Brew.color(d.cup_leaf,d.cup_strength))
	cup_tea.set_shader_parameter("ripples",1. if serving else clampf(cup.linear_velocity.length()*.34,0,.8))
	cup_tea.set_shader_parameter("fill",fill)
	var bowl_lift:=1. if d.strained else 0.
	basket.position=basket_home+Vector3(.087*bowl_lift,.010*bowl_lift,-.080*bowl_lift)
	if serving and service_time<.35:basket.position.y+=.042*sin(PI*service_time/.35)
	kettle_steam.position=kettle.position+kettle.basis*(TIP+Vector3(0,.073,0))
	kettle_steam.visible=d.water>0 and d.temp>65. and tilt<.42
	kettle_steam.material_override.set_shader_parameter("intensity",clampf((d.temp-65)/31.,0,1))
	pot_steam.position=pot.position+Vector3(0,.141,0)
	pot_steam.visible=d.brew>7 and d.brew_temp>54
	pot_steam.material_override.set_shader_parameter("intensity",clampf((d.brew_temp-54)/45.,0,.8))
	for i in tins.size():
		tins[i].position.y=.877+(.030*sin(lid_motion/.72*PI) if i==d.leaf and lid_motion>0 else 0.)
	wet_mark.visible=spilled>.6
	wet_mark.position=spill_point
	wet_mark.scale=Vector3(.35+spilled*.018,1.,.48+spilled*.010)

func _process(dt:float) -> void:
	if not room or not room.ready_for_play:return
	dt=minf(dt,.12)
	if room.mode in ["menu","settings","sleep"]:
		if heater.playing:heater.stop()
		if pouring.playing:pouring.stop()
		return
	if drinking or seated_cup:hand_motion(dt)
	var hot:bool=d.heating or d.temp>22.15 or d.brew>1. or d.cup>1.
	if not (working or hot or serving or tilt>.001 or lid_motion>0 or spilled>.6):return
	var was_heat:bool=d.heating
	Brew.soak(d,dt)
	if was_heat and not d.heating:room.sfx("dial",to_global(kettle_home),-11)
	water_running=false
	drip.hide()
	if holding or tilt>.0:kettle_motion(dt)
	if serving:serve_motion(dt)
	if spilled>0:spilled=maxf(0.,spilled-dt*.24)
	lid_motion=maxf(0,lid_motion-dt)
	if d.cup>0 and not cup.freeze:
		var upright:=cup.global_basis.y.dot(Vector3.UP)
		if upright<.72:d.cup=maxf(0.,d.cup-(.72-upright)*68.*dt)
	update_timer+=dt
	if update_timer>.041 or serving or tilt>.01:
		update_timer=0
		refresh_visuals()
		sounds()
	tick+=dt
	if tick>.10 and working:
		tick=0
		panel.queue_redraw()
