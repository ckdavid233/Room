extends Node3D
## Material calibration and fixed-scale textile relief only for the living bay.
## The floor keeps the authored scan, UVs, existing AO, collisions and footprint.
const MATTE=preload("res://home/lounge-parquet-matte.png")
const BEFORE:="--lounge-finish-before"
var floor_finish:StandardMaterial3D
var timber_finish:StandardMaterial3D
var stone_finish:StandardMaterial3D
var leather_finish:StandardMaterial3D
var hems:MeshInstance3D
var textile_count:=0

static func baseline() -> bool:
	return OS.get_cmdline_user_args().has(BEFORE) or OS.get_environment("AFTERLIGHT_LOUNGE_BEFORE")=="1"

func adjust(piece:MeshInstance3D,key:String) -> StandardMaterial3D:
	if not piece or not piece.mesh:return null
	for i in piece.mesh.get_surface_count():
		var src:=piece.get_active_material(i) as StandardMaterial3D
		if not src or src.resource_name!=key:continue
		var m:=src.duplicate() as StandardMaterial3D
		piece.set_surface_override_material(i,m)
		return m
	return null

func setup(home, textiles:Node3D, settee:Node3D=null) -> void:
	name="LivingWindowFinish"
	if baseline():return
	floor_finish=adjust(home.item("HouseShell"),"Oak")
	if floor_finish:
		floor_finish.roughness_texture=MATTE
		floor_finish.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
		floor_finish.roughness=.97
		floor_finish.normal_scale=.18
		floor_finish.metallic_specular=.16
	timber_finish=adjust(home.item("LoungeObjects"),"Walnut")
	if timber_finish:
		# The slender timber rim reads as an oiled edge, not glossy plastic.
		timber_finish.roughness=.96
		timber_finish.metallic_specular=.21
		timber_finish.normal_scale=.25
	stone_finish=adjust(home.item("LoungeObjects"),"Marble")
	if stone_finish:
		stone_finish.roughness=.98
		stone_finish.clearcoat=.026
		stone_finish.metallic_specular=.25
	if settee:
		for leather:MeshInstance3D in settee.find_children("*","MeshInstance3D",true,false):
			for i in leather.mesh.get_surface_count():
				var source:=leather.get_active_material(i) as StandardMaterial3D
				if not source:continue
				# The scan's strongly contrasted normal and packed metallic
				# mottling are not real reflections or markings on leather.
				# Keep genuine scan colour and worn contours, tune material
				# roughness and reduce shading-only defects under the window.
				var satin:=source.duplicate() as StandardMaterial3D
				satin.roughness_texture=null
				satin.roughness=.78
				satin.metallic_texture=null
				satin.metallic=0.
				satin.metallic_specular=.13
				satin.normal_scale=.22
				satin.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
				leather.set_surface_override_material(i,satin)
				leather_finish=satin
	for m:MeshInstance3D in textiles.find_children("*","MeshInstance3D",true,false):
		for i in m.mesh.get_surface_count():
			var imported:=m.get_active_material(i) as StandardMaterial3D
			if not imported:continue
			var yarn:=imported.duplicate() as StandardMaterial3D
			yarn.roughness=maxf(.89,yarn.roughness)
			yarn.metallic_specular=.13
			yarn.normal_scale=minf(.38,yarn.normal_scale)
			yarn.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			# Restrained short-fibre return from the window, no emission.
			yarn.backlight_enabled=true
			yarn.backlight=Color(.13,.097,.064)
			m.set_surface_override_material(i,yarn)
			textile_count+=1
	make_hems()

func emit(st:SurfaceTool,p:Vector3,uv:Vector2,ink:Color) -> void:
	st.set_normal(Vector3.UP)
	st.set_uv(uv)
	st.set_color(ink)
	st.add_vertex(p)

func woven_strip(st:SurfaceTool,a:Vector3,b:Vector3,across:Vector3,half:float,ink:Color) -> void:
	for v:Vector2 in [Vector2(0,0),Vector2(0,1),Vector2(1,0),Vector2(1,0),Vector2(0,1),Vector2(1,1)]:
		emit(st,a.lerp(b,v.x)+across*((v.y-.5)*2.*half),Vector2(v.x*a.distance_to(b)*7.,v.y),ink)

func make_hems() -> void:
	# The original rug image ended in a plane. Add millimetre-scale bound
	# seams and short alternating warp threads, in one cheap local draw.
	const LEFT:=5.18
	const RIGHT:=8.17
	const FRONT:=-.25
	const BACK:=2.72
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var binding:=Color("#534135")
	for x in [LEFT,RIGHT]:
		woven_strip(st,Vector3(x,.0103,FRONT),Vector3(x,.0103,BACK),Vector3.RIGHT,.0052,binding)
	for z in [FRONT,BACK]:
		woven_strip(st,Vector3(LEFT,.0103,z),Vector3(RIGHT,.0103,z),Vector3.BACK,.0052,binding)
		for i in 210:
			var x:=lerpf(LEFT+.012,RIGHT-.012,(i+.5)/210.)
			var r:=fposmod(sin(float(i+71)*15.197)*43176.742,1.)
			var outer:=(-1. if z==FRONT else 1.)
			var end:=Vector3(x+.004*(r-.5),.0013,z+outer*(.021+.019*r))
			var start:=Vector3(x,.0102,z+outer*.001)
			var elbow:=start.lerp(end,.57)+Vector3(0,.0036,0)
			var tint:=Color("#876a52").lerp(Color("#c2a17a"),r*.81)
			woven_strip(st,start,elbow,Vector3.RIGHT,.0025+.0011*r,tint)
			woven_strip(st,elbow,end,Vector3.RIGHT,.0025+.0011*r,tint.darkened(.10))
	var build:=StandardMaterial3D.new()
	build.vertex_color_use_as_albedo=true
	build.vertex_color_is_srgb=true
	build.cull_mode=BaseMaterial3D.CULL_DISABLED
	build.albedo_texture=preload("res://home/unbleached-color.jpg")
	build.normal_enabled=true
	build.normal_texture=preload("res://surfaces/linen-normal.jpg")
	build.normal_scale=.21
	build.roughness=.97
	build.specular_mode=BaseMaterial3D.SPECULAR_DISABLED
	build.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	hems=MeshInstance3D.new()
	hems.name="BoundWoolEdges"
	hems.mesh=st.commit()
	hems.material_override=build
	hems.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hems.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	add_child(hems)
