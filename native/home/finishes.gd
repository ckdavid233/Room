extends RefCounted
const SCANS := {
	"Chalk":["home/paint",.82,.115,1.], "Oak":["surfaces/parquet",.52,.29,1.],
	"Walnut":["surfaces/walnut",1.38,.34,.86], "SmokedOak":["surfaces/walnut",1.43,.29,.94], "QuarterOak":["surfaces/walnut",.91,.23,.93],
	"Saddle":["home/saddle",1.12,.135,1.], "Terrazzo":["home/aggregate",.54,.19,1.],
	"WetStone":["home/aggregate",.58,.27,1.], "Marble":["home/honed",.59,.14,.92],
	"OutdoorOak":["surfaces/walnut",1.42,.47,.93], "CottonThrow":["home/unbleached",2.71,.54,1.0], "RustStripe":["home/unbleached",2.71,.54,1.0],
	"Oatmeal":["home/unbleached",2.90,.68,.98], "Indigo":["home/unbleached",3.12,.56,.96],
	"Fern":["home/unbleached",2.9,.55,.93], "Terry":["home/unbleached",4.8,.88,.98], "FloorShade":["home/unbleached",2.90,.48,.98]
}
const ENAMEL_NORMAL=preload("res://home/enamel-normal.png")
const BRUSH_NORMAL=preload("res://home/brushed-normal.png")
const CONTACT=preload("res://home/contact-shadows.png")
var materials:Dictionary={}
var kitchen_finishes:Dictionary={}
var kitchen_overrides:=0
const ROOM_MATERIALS=preload("res://interior_finish.gd")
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
					if key=="Marble":
						m.metallic_specular=.38
						m.clearcoat_enabled=true
						m.clearcoat=.055
						m.clearcoat_roughness=.43
					if key in ["Oak","Walnut","SmokedOak","QuarterOak"]:
						m.metallic_specular=.28
					if key in ["Oatmeal","Indigo"]:
						# Through-light tint on woven drapes, not additive emission.
						m.backlight_enabled=true
						m.backlight=Color(.23,.18,.12)
				elif key.begins_with("Glaze"):
					m.metallic_specular=.37
					m.roughness=.35+float(key.right(1).to_int())*.032
					m.normal_enabled=true
					m.normal_texture=ENAMEL_NORMAL
					m.normal_scale=.36
					m.uv1_scale=Vector3(3.1,3.1,1)
				elif key=="Petrol":
					m.normal_enabled=true
					m.normal_texture=ENAMEL_NORMAL
					m.normal_scale=.19
					m.uv1_scale=Vector3(5.6,5.6,1)
					m.metallic_specular=.27
					m.roughness=.57
				elif key=="Brushed":
					m.normal_enabled=true
					m.normal_texture=BRUSH_NORMAL
					m.normal_scale=.27
					m.uv1_scale=Vector3(1.75,2.8,1)
					m.metallic=.89
					m.roughness=.36
					m.anisotropy_enabled=true
					m.anisotropy=.53
				elif key=="Ceiling":
					m.normal_enabled=true
					m.normal_texture=preload("res://surfaces/plaster-normal.jpg")
					m.normal_scale=.073
					m.uv1_scale=Vector3(.82,.82,1)
					m.metallic_specular=.08
					m.roughness=.98
				elif key=="Kilim":
					m.albedo_texture=preload("res://surfaces/ushak-wool.jpg")
					m.normal_enabled=true
					m.normal_texture=preload("res://surfaces/linen-normal.jpg")
					m.normal_scale=.32
					m.metallic=0.
					m.metallic_specular=.035
					m.specular_mode=BaseMaterial3D.SPECULAR_DISABLED
					m.roughness=.99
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
				if key in ["Oak","Terrazzo","Kilim","WetStone","OutdoorOak"]:
					m.ao_enabled=true
					m.ao_on_uv2=true
					m.ao_texture=CONTACT
					m.ao_light_affect=.68
			piece.set_surface_override_material(i,materials[key])
	if not ROOM_MATERIALS.material_baseline():refine_kitchen(model)

func refine_kitchen(model:Node3D) -> void:
	# Countertops, backsplash and flooring are the only receivers. Do not
	# edit the shared material library used by other rooms and moving parts.
	var permitted:Dictionary={
		"HouseShell":["Terrazzo"],
		"KitchenIsland":["Marble","Walnut","QuarterOak"],
		"KitchenJoinery":["Marble","Walnut","Brushed"],
		"WallCabinets":["Walnut","QuarterOak","Brushed"],
		"KitchenTile":["Bone","Glaze0","Glaze1","Glaze2","Glaze3","Glaze4"],
	}
	for node_name: String in permitted:
		var piece:=model.find_child(node_name,true,false) as MeshInstance3D
		if not piece or not piece.mesh:continue
		for i in piece.mesh.get_surface_count():
			var old:=piece.get_active_material(i) as StandardMaterial3D
			if not old or old.resource_name not in permitted[node_name]:continue
			var key:=old.resource_name
			if not kitchen_finishes.has(key):
				var m:=old.duplicate() as StandardMaterial3D
				m.resource_name="Kitchen | "+key
				match key:
					"Terrazzo":
						# Fine aggregate remains visible without sparkling pits.
						m.roughness=.99
						m.metallic_specular=.17
						m.normal_scale=.16
						m.ao_light_affect=.79
					"Marble":
						# The existing honed mineral scan is a rough dielectric.
						m.roughness_texture=null
						m.roughness=.66
						m.clearcoat=.016
						m.clearcoat_roughness=.60
						m.metallic=0.
						m.metallic_specular=.24
						m.normal_scale=.13
					"Walnut","QuarterOak":
						m.roughness=.99
						m.normal_scale=.21
						m.metallic_specular=.19
					"Brushed":
						m.roughness=.47
						m.anisotropy=.40
						m.normal_scale=.20
					"Bone":
						m.roughness=.83
						m.metallic_specular=.13
					_:
						# Individual glaze colors still vary; the specular lobes
						# are broader and dimmer, exposing the recessed joints.
						m.roughness+=.13
						m.normal_scale=.25
						m.metallic_specular=.26
				kitchen_finishes[key]=m
			piece.set_surface_override_material(i,kitchen_finishes[key])
			kitchen_overrides+=1
