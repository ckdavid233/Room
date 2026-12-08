extends RefCounted
const SCANS := {
	"Chalk":["home/paint",.65,.073,1.], "Oak":["surfaces/parquet",.52,.35,.94],
	"Walnut":["surfaces/walnut",1.38,.41,.68], "SmokedOak":["surfaces/walnut",1.43,.29,.88], "QuarterOak":["surfaces/walnut",.91,.21,.87],
	"Saddle":["home/saddle",1.12,.135,1.], "Terrazzo":["home/aggregate",.54,.19,1.],
	"WetStone":["home/aggregate",.58,.27,1.], "Marble":["home/honed",.59,.14,.92],
	"OutdoorOak":["surfaces/walnut",1.42,.47,.93], "CottonThrow":["home/unbleached",2.71,.54,1.0], "RustStripe":["home/unbleached",2.71,.54,1.0],
	"Oatmeal":["home/unbleached",2.90,.68,.98], "Indigo":["home/unbleached",3.12,.56,.96],
	"Fern":["home/unbleached",2.9,.55,.93], "Terry":["home/unbleached",4.8,.88,.98], "FloorShade":["home/unbleached",2.90,.48,.98]
}
var materials:Dictionary={}
func setup(model:Node3D) -> void:
	for piece:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		for i in piece.mesh.get_surface_count():
			var source:=piece.get_active_material(i) as StandardMaterial3D
			if not source:continue
			var key:=source.resource_name
			if not materials.has(key):
				var m:=source.duplicate() as StandardMaterial3D
				materials[key]=m
				m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
				if SCANS.has(key):
					var preset:Array=SCANS[key]
					var path:String="res://"+str(preset[0])
					m.albedo_texture=load(path+"-color.jpg")
					m.normal_enabled=true
					var original:Dictionary={"home/paint":"surfaces/plaster","home/saddle":"home/hide","home/aggregate":"home/terrazzo","home/unbleached":"surfaces/linen"}
					m.normal_texture=load("res://"+str(original.get(preset[0],preset[0]))+"-normal.jpg")
					m.normal_scale=preset[2]
					m.roughness_texture=load(path+"-rough.jpg")
					m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
					m.roughness=preset[3]
					m.uv1_scale=Vector3(preset[1],preset[1],1)
					if key in ["Saddle","Marble","Chalk","Terrazzo","WetStone"]:
						m.albedo_color=Color.WHITE
					if key in ["Chalk","Oatmeal","Saddle","Fern","Indigo","Terry"]:
						m.metallic_specular=.20 if key=="Saddle" else .12
					if key in ["CottonThrow","RustStripe","Oatmeal","Terry","FloorShade"]:
						m.cull_mode=BaseMaterial3D.CULL_DISABLED
					if key=="FloorShade":
						# Use the original weave for a modest transmission proxy. No added light.
						m.metallic_specular=.10
						m.emission_enabled=true
						m.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY
						m.emission_texture=m.albedo_texture
						m.emission=Color("#ffd6a5")
						m.emission_energy_multiplier=0.
					if key=="Marble" or key=="Walnut":
						m.clearcoat_enabled=true
						m.clearcoat=.085 if key=="Marble" else .105
						m.clearcoat_roughness=.34
				elif key.begins_with("Glaze"):
					m.metallic_specular=.38
					m.roughness=.31+float(key.right(1).to_int())*.022
				elif key=="Kilim":
					m.albedo_texture=preload("res://surfaces/ushak-wool.jpg")
					m.normal_enabled=true
					m.normal_texture=preload("res://surfaces/linen-normal.jpg")
					m.normal_scale=.21
				elif key=="GalleryPhoto":
					m.albedo_texture=preload("res://surfaces/framed-tetons.jpg")
				elif key in ["LoggiaGlass","OvenGlass"]:
					m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
					m.albedo_color=Color(.69,.80,.80,.055) if key=="LoggiaGlass" else Color(.23,.29,.28,.37)
					m.cull_mode=BaseMaterial3D.CULL_DISABLED
				elif key=="RecipeCard":
					m.albedo_texture=preload("res://home/morning-eggs.jpg")
				elif key=="Lithograph":
					m.albedo_texture=preload("res://home/estuary-print.jpg")
				elif key.begins_with("Lit"):
					m.emission_enabled=true
					m.emission=Color("#fff0c8")
					m.emission_energy_multiplier=0.
			if key in ["Oak","Terrazzo","Kilim","WetStone","OutdoorOak"] and ResourceLoader.exists("res://home/contact-shadows.png"):
				var floor_mat:StandardMaterial3D=materials[key]
				floor_mat.ao_enabled=true
				floor_mat.ao_on_uv2=true
				floor_mat.ao_texture=load("res://home/contact-shadows.png")
				floor_mat.ao_light_affect=.68
			piece.set_surface_override_material(i,materials[key])
