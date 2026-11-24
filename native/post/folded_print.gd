extends Node3D
## A single, double-sided print folds back on itself. Each third samples the
## corresponding portion of the player's real exported keepsake.
var face:MeshInstance3D
var stock:=StandardMaterial3D.new()

func build(image:Texture2D) -> void:
	if face:
		stock.albedo_texture=image
		return
	stock.albedo_texture=image
	stock.roughness=.84
	stock.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var backing:=StandardMaterial3D.new()
	backing.albedo_color=Color("#c5b69a")
	backing.roughness=.92
	var mesh:=ArrayMesh.new()
	var spans:=[Vector2(-.089,.0),Vector2(.004,.004),Vector2(-.070,.042),Vector2(.012,.056)]
	for recto in [true,false]:
		var st:=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_material(stock if recto else backing)
		for j in 3:
			var u:=float(j)/3.
			var v:=float(j+1)/3.
			var a:Vector2=spans[j]
			var b:Vector2=spans[j+1]
			var normal:=Vector3(-(b.y-a.y),0,b.x-a.x).normalized()
			var t:=-.00058 if not recto else 0.
			var four:=[Vector3(a.x,-.061,a.y),Vector3(b.x,-.060,b.y),Vector3(b.x,.064,b.y+.002),Vector3(a.x,.063,a.y+.002)]
			var uv:=[Vector2(u,1),Vector2(v,1),Vector2(v,0),Vector2(u,0)]
			for n in ([0,2,1,0,3,2] if recto else [0,1,2,0,2,3]):
				st.set_uv(uv[n])
				st.set_normal(normal if recto else -normal)
				st.add_vertex(four[n]+normal*t)
		st.index()
		st.commit(mesh)
	face=MeshInstance3D.new()
	face.mesh=mesh
	add_child(face)
