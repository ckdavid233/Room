extends Node3D
## Near field foliage is true 3D leaf geometry, not crossing atlas cards.
## One forward-only batch. The original atlas remains in the window-only vista.

var rng:=RandomNumberGenerator.new()
var st:=SurfaceTool.new()
var triangle_count:=0
var herb_base:=Vector3.ZERO
var herb_flex:=0.
var palette:=0

func setup(mat:ShaderMaterial) -> void:
	name="CloseFoliage"
	rng.seed=7821
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Small gardens are planted in groups, not as a picket of identical balls.
	tree(Vector3(13.11,.382,-4.03),2.75,.82,0)
	tree(Vector3(16.61,.382,-3.99),2.38,.91,1)
	tree(Vector3(15.61,.382,1.19),2.92,.63,2)
	for p in [Vector3(12.68,.411,-4.22),Vector3(14.14,.411,-4.05),Vector3(15.70,.411,-4.26),Vector3(13.76,.411,1.15),Vector3(16.45,.411,1.14)]:
		fern(p,rng.randf_range(.72,.94))
	for p in [Vector3(13.25,.413,-3.91),Vector3(15.13,.413,-3.98),Vector3(16.95,.413,-4.29),Vector3(12.87,.413,1.19),Vector3(14.62,.413,1.28),Vector3(17.00,.413,1.06)]:
		sedge(p,rng.randf_range(.34,.50))
	palette=0
	for p in [Vector3(13.72,.42,-4.32),Vector3(14.63,.42,-4.28),Vector3(15.1,.42,-4.26),Vector3(17.13,.42,-3.97),Vector3(13.30,.42,1.31),Vector3(15.14,.42,1.28),Vector3(16.20,.42,1.37),Vector3(17.16,.42,1.43)]:
		shrub(p,rng.randf_range(.32,.52))
	st.index()
	var patch:=MeshInstance3D.new()
	patch.mesh=st.commit()
	patch.material_override=mat
	patch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	patch.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	patch.extra_cull_margin=.19
	add_child(patch)

func tri(a:Vector3,b:Vector3,c:Vector3,tint:Color,flutter:=Vector3.ZERO,phase:=0.) -> void:
	var n:Vector3=(c-a).cross(b-a).normalized()
	var corners:=[a,b,c]
	for i in 3:
		st.set_normal(n)
		st.set_color(tint)
		st.set_uv(Vector2(flutter[i],phase))
		var local_height:=clampf((corners[i].y-herb_base.y)*2.45,0.,1.)
		st.set_uv2(Vector2(herb_flex*local_height*local_height,fposmod(herb_base.x*.83-herb_base.z*.60,TAU)))
		st.add_vertex(corners[i])
	triangle_count+=1

func branch(a:Vector3,b:Vector3,r0:float,r1:float) -> void:
	var axis:=(b-a).normalized()
	var u:=axis.cross(Vector3.FORWARD).normalized()
	if u.length_squared()<.005:u=axis.cross(Vector3.UP).normalized()
	var v:=axis.cross(u)
	for i in 5:
		var f:=u*cos(TAU*i/5.)+v*sin(TAU*i/5.)
		var g:=u*cos(TAU*(i+1)/5.)+v*sin(TAU*(i+1)/5.)
		# Forest-procedural shader discriminates brown bark from photosynthetic surfaces by alpha.
		var tint:=Color("#695747").lerp(Color("#826e56"),rng.randf()*.7)
		tint.a=.33
		tri(a+g*r0,a+f*r0,b+f*r1,tint)
		tri(a+g*r0,b+f*r1,b+g*r1,tint)

func blade(at:Vector3,heading:Vector3,length:float,tint:Color) -> void:
	var d:Vector3=(heading+Vector3(rng.randf_range(-.4,.4),rng.randf_range(-.31,.32),rng.randf_range(-.4,.4))).normalized()
	var u:=d.cross(Vector3.UP).normalized()
	if u.length_squared()<.005:u=d.cross(Vector3.RIGHT).normalized()
	u=u.rotated(d,rng.randf_range(-1.08,1.08))
	var w:=length*rng.randf_range(.27,.43)
	var mid:=at+d*length*.49
	var end:=at+d*length-Vector3.UP*length*.13
	var seam:=mid+Vector3.UP*length*.105
	var phase:=fposmod(at.x*2.37+at.z*1.26+at.y*2.11,TAU)
	tri(at,mid+u*w,seam,tint,Vector3(0.,.48,.45),phase)
	tri(mid+u*w,end,seam,tint*.91,Vector3(.48,1.,.45),phase)
	tri(at,seam,mid-u*w,tint*.82,Vector3(0.,.45,.48),phase)
	tri(mid-u*w,seam,end,tint*.87,Vector3(.48,.45,1.),phase)

func tuft(center:Vector3,spread:Vector3,count:int,leaf_size:float) -> void:
	for j in count:
		var angle:=j*2.399+rng.randf_range(-.32,.32)
		var radius:=sqrt(rng.randf_range(.077,1.))
		var stem:=Vector3(cos(angle),rng.randf_range(-.54,.80),sin(angle))
		var p:=center+stem*radius*spread
		var tint:=Color("#537040").lerp(Color("#9b9d5d"),rng.randf()*.73)
		if palette==1:tint=tint.lerp(Color("#a48754"),.51)
		if palette==2:tint=tint.lerp(Color("#739476"),.41)
		if rng.randf()<.12:tint=tint.lerp(Color("#a58c59"),.48)
		blade(p,stem,leaf_size*rng.randf_range(.51,1.36),tint)

func tree(at:Vector3,height:float,spread:float,species:int) -> void:
	palette=species
	var bow:=Vector3(rng.randf_range(-.19,.16),0.,rng.randf_range(-.21,.26))
	var first:=at+Vector3.UP*height*.43+bow*.51
	var second:=at+Vector3.UP*height*.70+bow
	branch(at,first,.084,.052)
	branch(first,second,.052,.025)
	branch(second,at+Vector3.UP*height*.98+bow*.88,.025,.008)
	for i in 11:
		var a:=i*2.399
		var scale:=1.03-i*.047
		var az:=Vector3(cos(a),0.,sin(a))
		var reach:=spread*scale
		var lift:=.58+i*.037
		if species==1:
			reach*=1.23-.027*i
			lift=.66+i*.021
		elif species==2:
			reach*=.78+.04*sin(i*3.13)
			lift=.48+i*.043
		var tip:=at+az*reach+bow+Vector3.UP*(height*lift)
		var base:=first.lerp(second,i/15.)
		var elbow:=base.lerp(tip,.62)+Vector3.DOWN*.10
		branch(base,elbow,.026-i*.0015,.011)
		branch(elbow,tip,.011,.003)
		tuft(tip+az*.15,Vector3(.42,.32,.41)*scale,36,.120)
		tuft(elbow+Vector3.UP*.05,Vector3(.26,.21,.26),16,.097)
	tuft(second+Vector3.UP*height*.26,Vector3(.30,.19,.31),40,.06)

func shrub(at:Vector3,height:float) -> void:
	for i in 4:
		var a:=i*2.399
		var dir:=Vector3(cos(a),.72,sin(a))
		var tip:=at+dir*height*.76
		branch(at,tip,.009,.003)
		tuft(tip,Vector3(height*.53,height*.44,height*.53),9,.100)


func fern(at:Vector3,size_:float) -> void:
	herb_base=at
	herb_flex=.78
	for i in 7:
		var angle:=i*2.399+rng.randf_range(-.31,.29)
		var out:=Vector3(cos(angle),0.,sin(angle))
		var lateral:=Vector3(-out.z,0.,out.x)
		var ascent:=size_*rng.randf_range(.36,.61)
		var sweep:=size_*rng.randf_range(.29,.53)
		var old:=at
		for step_ in range(1,7):
			var f:=step_/6.
			var here:=at+out*sweep*pow(f,1.22)+Vector3.UP*ascent*sin(f*1.96)
			var spine:=Color("#788948")
			tri(old-lateral*.005,old+lateral*.005,here+lateral*.002,spine)
			tri(old-lateral*.005,here+lateral*.002,here-lateral*.002,spine)
			if step_>1:
				for side in [-1.,1.]:
					var heading: Vector3=out*.37+lateral*float(side)*.81
					var length:=size_*(.071+.145*sin(f*PI))*rng.randf_range(.75,1.07)
					var tint:=Color("#416246").lerp(Color("#8c9f57"),f*.53+rng.randf_range(0.,.20))
					blade(here,heading,length,tint)
			old=here
	herb_flex=0.

func sedge(at:Vector3,height:float) -> void:
	herb_base=at
	herb_flex=1.
	for i in 19:
		var angle:=i*2.399
		var dir:=Vector3(cos(angle),0.,sin(angle))
		var right:=Vector3(-dir.z,0.,dir.x)
		var start:=at+dir*rng.randf_range(.009,.070)
		var blade_height:=height*rng.randf_range(.61,1.33)
		var reach:=height*rng.randf_range(.21,.75)
		var w:=rng.randf_range(.012,.024)
		var phase:=fposmod(i*2.399,TAU)
		var tint:=Color("#786744").lerp(Color("#a38e52"),rng.randf())
		if i%4==0:tint=tint.lerp(Color("#597646"),.53)
		var old_l:=start-right*w*.45
		var old_r:=start+right*w*.45
		for step_ in range(1,6):
			var f:=step_*.2
			var old_f:=f-.2
			var p:=start+dir*(reach*f*f)+Vector3.UP*(blade_height*sin(f*1.82))
			var edge:=right*w*lerpf(1.,.019,f)
			tri(old_l,old_r,p+edge,tint,Vector3(old_f,old_f,f),phase)
			tri(old_l,p+edge,p-edge,tint.lightened(f*.075),Vector3(old_f,f,f),phase)
			old_l=p-edge
			old_r=p+edge
	herb_flex=0.
