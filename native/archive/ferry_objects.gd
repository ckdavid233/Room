extends RefCounted

const PATH:="res://archive/"
const Story=preload("res://archive/ferry_story.gd")

var mats:Dictionary={}
var props

func color(hex:String,rough:=.8,metal:=0.) -> StandardMaterial3D:
	var key:=hex+str(rough)+str(metal)
	if not mats.has(key):mats[key]=props.material(hex,rough,metal)
	return mats[key]

func printed(name_:String) -> StandardMaterial3D:
	if not mats.has(name_):
		var m:=StandardMaterial3D.new()
		m.albedo_texture=load(PATH+name_+".jpg")
		m.roughness=.80
		m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.cull_mode=BaseMaterial3D.CULL_DISABLED
		mats[name_]=m
	return mats[name_]

func block(parent:Node3D,at:Vector3,dim:Vector3,mat:Material) -> MeshInstance3D:
	return props.visual(parent,props.box_model(dim),mat,at)

func plane(parent:Node3D,at:Vector3,dim:Vector2,mat:Material,back:=false) -> MeshInstance3D:
	var q:=QuadMesh.new()
	q.size=dim
	var mesh:MeshInstance3D=props.visual(parent,q,mat,at)
	if back:mesh.rotation.y=PI
	return mesh

func film(parent:Node3D,id:int,at:Vector3,dim:Vector2,back:=false) -> Node3D:
	var base:=Node3D.new()
	base.name="FilmInsert"
	parent.add_child(base)
	base.position=at
	if back:base.rotation.y=PI
	plane(base,Vector3.ZERO,dim,printed("film-"+Story.KEYS[id]))
	for sign_ in [-1,1]:
		var tape:=block(base,Vector3(dim.x*.43*sign_,dim.y*.44,.0004),Vector3(.018,.007,.0005),color("baa77b",.62))
		tape.rotation.z=sign_*.27
	return base

func make_document(id:int,found:bool) -> Node3D:
	var doc:=Node3D.new()
	var front:=Color("#d1c7a8")
	match id:
		0:
			block(doc,Vector3.ZERO,Vector3(.19,.122,.0045),color("b99a70"))
			plane(doc,Vector3(0,0,.0024),Vector2(.189,.121),printed("file-cover"))
			plane(doc,Vector3(0,0,-.0025),Vector2(.183,.115),color("c4aa7c"),true)
			for i in [-1,1]:
				var seam:=block(doc,Vector3(.040*i,.014,-.003),Vector3(.093,.0012,.0006),color("8e724e"))
				seam.rotation.z=.52*i
			if not found:film(doc,0,Vector3(.008,-.013,-.004),Vector2(.122,.075),true)
		1:
			block(doc,Vector3.ZERO,Vector3(.307,.307,.006),color("bba988"))
			plane(doc,Vector3(0,0,.0032),Vector2(.306,.306),printed("lp-front"))
			plane(doc,Vector3(0,0,-.0032),Vector2(.306,.306),printed("lp-back"),true)
			if not found:film(doc,1,Vector3(-.035,-.058,-.0042),Vector2(.156,.096),true)
		2:
			block(doc,Vector3(0,0,-.001),Vector3(.163,.23,.024),color("d4c7ab"))
			for j in 4:
				block(doc,Vector3(.082,0,-.009+j*.0045),Vector3(.0004,.221,.00055),color("a6987a"))
			block(doc,Vector3(0,0,-.015),Vector3(.169,.236,.004),color("344951"))
			plane(doc,Vector3(0,0,.0116),Vector2(.159,.227),printed("book-leaf"))
			if not found:film(doc,2,Vector3(.001,-.048,.013),Vector2(.118,.074))
			var hinge:=Node3D.new()
			hinge.name="CoverHinge"
			doc.add_child(hinge)
			hinge.position=Vector3(-.084,0,.016)
			block(hinge,Vector3(.084,0,0),Vector3(.169,.236,.004),color("354b51"))
			plane(hinge,Vector3(.084,0,.0023),Vector2(.168,.235),printed("book-cover"))
			plane(hinge,Vector3(.084,0,-.0023),Vector2(.159,.228),color(front.to_html(false)),true)
	return doc
