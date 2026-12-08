extends Node3D
## A purposefully small diurnal scene layer. It neither reads nor writes the
## window bird journal, garden quest, collisions, or saves.
const BENCH:=Vector3(16.48,.923,-3.25)
const FENCE:=Vector3(14.10,1.261,2.85)
const LEAVE:=Vector3(18.67,2.64,4.65)
const STONES:=[Vector3(13.76,.386,.552),Vector3(14.79,.386,.551)]
const FAR_LIMIT:=108.
const TREE_SPARROW=preload("res://atmosphere/sparrow.glb")
const WING_FINISH=preload("res://home/copper_wing.gdshader")
var game
var bird:Node3D
var head:Node3D
var head_rest:Transform3D
var folded:Array[Node3D]=[]
var wings:Array[Node3D]=[]
var wing_bases:Array[Basis]=[]
var bird_place:=0
var bird_state:="hidden"
var bird_t:=0.
var bird_wait:=12.4
var bird_yaw:=.42
var bird_start:=Vector3.ZERO
var bird_end:=Vector3.ZERO
var bird_dest:=0
var bird_time:=1.
var alert:=0.
var copper:Node3D
var copper_wings:Array[Node3D]=[]
var copper_place:=0
var copper_t:=0.
var copper_wait:=3.7
var copper_is_flying:=false
var copper_from:=Vector3.ZERO
var copper_to:=Vector3.ZERO
var copper_time:=3.8
var copper_turn:=.78
var clock:=0.

func setup(root) -> void:
	game=root
	name="CourtyardWildlife"
	bird=TREE_SPARROW.instantiate()
	add_child(bird)
	head=bird.find_child("AlertHead",true,false)
	head_rest=head.transform
	for side in ["Near","Far"]:
		folded.append(bird.find_child("Folded"+side,true,false))
		var wing:=bird.find_child("Flying"+side,true,false) as Node3D
		wings.append(wing)
		wing_bases.append(wing.basis)
	# Scene decoration never casts a live shadow into the expensive yard atlas.
	for mesh:MeshInstance3D in bird.find_children("*","MeshInstance3D",true,false):
		mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	bird.hide()
	build_copper()
	copper.hide()

func spread(show_:bool) -> void:
	for i in 2:
		folded[i].visible=not show_
		wings[i].visible=show_

func perch(which:int) -> Vector3:return BENCH if which==0 else FENCE

func settle_bird(which:int) -> void:
	bird_place=which
	bird_state="perch"
	bird_t=0.
	alert=0.
	bird_wait=13.7 if which==0 else 19.2
	bird_yaw=-3.04 if which==0 else 1.16
	bird.position=perch(which)
	bird.rotation=Vector3(0,bird_yaw,0)
	bird.show()
	spread(false)

func launch(which:int) -> void:
	bird_start=bird.position
	bird_dest=which
	bird_end=LEAVE if which<0 else perch(which)
	bird_time=clampf(.49+bird_start.distance_to(bird_end)*.205,.63,1.95)
	bird_t=0.
	bird_state="flight"
	spread(true)
	head.transform=head_rest

func bird_tick(dt:float,eye:Vector3,allowed:bool) -> void:
	if not allowed and (bird_state=="perch" or (bird_state=="flight" and bird_dest>=0)):
		launch(-1)
	if bird_state=="hidden":
		if allowed:settle_bird(0 if eye.distance_squared_to(BENCH)>3.25 else 1)
		return
	bird_t+=dt
	if bird_state=="flight":
		var u:=clampf(bird_t/bird_time,0.,1.)
		# Quick vertical lift, a broad shallow arc, and a low-speed touchdown.
		var glide:=smoothstep(0.,1.,u)
		var gain:=1.03 if bird_dest>=0 else .83
		var lift:=pow(sin(PI*u),1.12)*gain
		var sweep:=sin(PI*u)*.29
		bird.position=bird_start.lerp(bird_end,glide)+Vector3(sweep,lift,0.)
		var bearing:=bird_end-bird_start
		var goal:=atan2(-bearing.z,bearing.x)
		bird_yaw=lerp_angle(bird_yaw,goal,1.-exp(-dt*11.))
		var braking:=smoothstep(.68,.99,u)
		var flap:=sin(bird_t*TAU*(9.2 if braking<.1 else 7.7))*(.71-.14*braking)
		for i in 2:wings[i].basis=Basis(Vector3.RIGHT,(-1. if i==0 else 1.)*flap)*wing_bases[i]
		bird.rotation=Vector3(.13*sin(u*PI),bird_yaw,.28*cos(u*PI)+.47*braking)
		if u>=1.:
			if bird_dest<0 or not allowed:
				bird.hide()
				bird_state="hidden"
			else:settle_bird(bird_dest)
		return
	var offset:=eye-bird.position
	var range_sq:=Vector2(offset.x,offset.z).length_squared()
	var wary:=range_sq<5.15
	alert=move_toward(alert,1. if wary else 0.,dt*(3.9 if wary else 1.4))
	var look:=angle_difference(bird_yaw,atan2(-offset.z,offset.x))
	var dip:float=pow(maxf(0.,sin(clock*1.64-1.)),8.)*(1.-alert)
	head.transform=head_rest
	head.rotate_y(clampf(look,-.87,.87)*alert+.22*sin(clock*2.51)*(1.-alert))
	head.rotate_z(-.48*dip+.05*sin(clock*3.8))
	bird.rotation.z=-.12*alert-.07*dip
	bird.position=perch(bird_place)+Vector3.UP*(.0015*sin(clock*4.2)-.009*alert)
	if range_sq<3.23 and alert>.35:
		launch(1-bird_place)
	elif bird_t>bird_wait:
		if eye.distance_squared_to(perch(1-bird_place))>4.8:launch(1-bird_place)
		else:bird_t=bird_wait-4.1

func wing_patch(st:SurfaceTool,side:float,hind:bool) -> void:
	# The rounded triangular forewing and smaller scalloped hindwing
	# share a membrane material but have different mapped markings.
	var line:=PackedVector2Array([Vector2(0,0),Vector2(.21,.13),Vector2(.55,.18),Vector2(.81,.15),Vector2(1.,.28),Vector2(.96,.46),Vector2(.79,.69),Vector2(.53,.76),Vector2(.27,.62)])
	if hind:line=PackedVector2Array([Vector2(0,0),Vector2(.31,.08),Vector2(.61,.19),Vector2(.75,.38),Vector2(.77,.64),Vector2(.61,.87),Vector2(.44,.94),Vector2(.25,.86),Vector2(.09,.66)])
	var core:=Vector2(.38,.43)
	for i in line.size():
		var va:=line[i]
		var vb:=line[(i+1)%line.size()]
		for v:Vector2 in [core,va if side>0. else vb,vb if side>0. else va]:
			var v3:=Vector3(v.x*.0162*side,sin(v.x*PI)*.00062,(v.y*.020)-(.0087 if not hind else .001))
			if hind:v3.y-=.00035
			st.set_uv(v)
			st.set_color(Color(1.,1.,1.,1. if hind else 0.))
			st.set_normal(Vector3.UP)
			st.add_vertex(v3)

func small_oval(st:SurfaceTool,start:Vector3,end:Vector3,radius:float,ink:Color) -> void:
	var axis:=(end-start).normalized()
	var u:=axis.cross(Vector3.UP).normalized()
	if u.length_squared()<.02:u=Vector3.RIGHT
	var v:=axis.cross(u).normalized()
	for r in 5:
		var t0:=float(r)/5.
		var t1:=float(r+1)/5.
		for k in 7:
			for p:Vector2 in [Vector2(t0,k),Vector2(t1,k+1),Vector2(t0,k+1),Vector2(t0,k),Vector2(t1,k),Vector2(t1,k+1)]:
				var a:=p.y*TAU/7.
				var n:=u*cos(a)+v*sin(a)
				st.set_normal(n)
				st.set_color(ink)
				st.add_vertex(start.lerp(end,p.x)+n*(radius*pow(maxf(0.,sin(p.x*PI)),.52)))

func build_copper() -> void:
	copper=Node3D.new()
	copper.name="SmallCopper"
	add_child(copper)
	var cm:=ShaderMaterial.new()
	cm.shader=WING_FINISH
	for sign_ in [-1.,1.]:
		var st:=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		wing_patch(st,sign_,true)
		wing_patch(st,sign_,false)
		var w:=MeshInstance3D.new()
		w.mesh=st.commit()
		w.material_override=cm
		w.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		w.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		copper.add_child(w)
		copper_wings.append(w)
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	small_oval(st,Vector3(0,.0013,.011),Vector3(0,.002,-.0043),.00135,Color("#412c21"))
	small_oval(st,Vector3(0,.002,-.0028),Vector3(0,.002,-.0063),.00123,Color("#34231b"))
	for sign_ in [-1.,1.]:
		small_oval(st,Vector3(0,.0025,-.0055),Vector3(.0049*sign_,.0054,-.0123),.00024,Color("#251a15"))
		small_oval(st,Vector3(.00455*sign_,.00525,-.0118),Vector3(.0053*sign_,.00563,-.0130),.00030,Color("#493021"))
	var body:=MeshInstance3D.new()
	body.mesh=st.commit()
	var mat:=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.roughness=.89
	body.material_override=mat
	body.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	copper.add_child(body)

func copper_tick(dt:float,eye:Vector3,allowed:bool) -> void:
	if not allowed:
		copper.hide()
		copper_is_flying=false
		copper_t=0.
		return
	if not copper.visible:
		copper.position=STONES[copper_place]
		copper_wait=2.8
		copper_t=0.
		copper.show()
	copper_t+=dt
	if not copper_is_flying and (eye.distance_squared_to(copper.position)<1.35 or copper_t>=copper_wait):
		copper_from=copper.position
		copper_place=1-copper_place
		copper_to=STONES[copper_place]
		copper_is_flying=true
		copper_t=0.
		copper_time=3.65+float(copper_place)*1.12
	if copper_is_flying:
		var u:=clampf(copper_t/copper_time,0.,1.)
		var e:=smoothstep(0.,1.,u)
		var envelope:=pow(maxf(0.,sin(u*PI)),.72)
		var old:=copper.position
		copper.position=copper_from.lerp(copper_to,e)+Vector3(.21*sin(u*TAU*2.4),.68+.24*sin(u*TAU*2.3),-.49*sin(u*PI))*envelope
		var v:=copper.position-old
		if Vector2(v.x,v.z).length_squared()>1e-7:
			copper_turn=lerp_angle(copper_turn,atan2(-v.x,-v.z),1.-exp(-dt*8.4))
		copper.rotation=Vector3(.19*cos(u*TAU),copper_turn,.31*sin(u*TAU*2.4)*envelope)
		var flap:float=.28+.94*sin(clock*TAU*10.7+.56*sin(clock*7.3))
		for i in 2:copper_wings[i].rotation.z=flap*(-1. if i==0 else 1.)
		if u>=1.:
			copper_t=0.
			copper_wait=5.1+float(copper_place)*1.1
			copper_is_flying=false
	else:
		copper.rotation=Vector3(0.,copper_turn,0.)
		var stretch:float=pow(maxf(0.,sin(copper_t*1.94)),4.)
		for i in 2:copper_wings[i].rotation.z=(.19+.66*stretch)*(-1. if i==0 else 1.)

func sample(dt:float,eye:Vector3,minute:float,rainfall:float,exterior:bool) -> void:
	# No render work and no motion timer runs behind the closed entrance.
	if not exterior or eye.distance_squared_to(BENCH)>FAR_LIMIT:
		bird.hide()
		bird_state="hidden"
		copper.hide()
		copper_is_flying=false
		return
	clock+=dt
	bird_tick(dt,eye,minute>=345. and minute<1125. and rainfall<.35)
	copper_tick(dt,eye,minute>=540. and minute<1068. and rainfall<.045)

func tick(dt:float,opened:bool) -> void:
	if not game or not game.ready_for_play or not game.entered or game.saving_photo:return
	var eye:Vector3=game.player.global_position+Vector3.UP*1.47
	var exterior:bool=eye.x>9.71 or (eye.x>8.97 and opened)
	if game.mode in ["menu","settings","journal","guide","computer","bird_notes"]:return
	sample(dt,eye,game.clockwork.minute,game.air.rainfall,exterior)
