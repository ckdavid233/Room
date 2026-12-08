extends Node3D
## Nearby courtyard has geometry for camera parallax; the existing sky remains the far plate.
## Static, spatially split into small forward-only batches, no new lights.

const LIME := Color("#aba38c")
const EDGE := Color("#bab199")
const PAVER := Color("#79746a")
const SOIL := Color("#454537")
const BARK := Color("#554e3f")
var rng := RandomNumberGenerator.new()
var shape: SurfaceTool
var foliage: SurfaceTool
var triangle_count := 0
var surface: ShaderMaterial
var leaf: ShaderMaterial
var last_daylight := -1.

func setup() -> void:
	name = "CourtyardLayers"
	rng.seed = 1247
	surface = ShaderMaterial.new()
	surface.shader = preload("res://atmosphere/exterior.gdshader")
	surface.render_priority = -8
	leaf = surface.duplicate()
	leaf.render_priority = -7
	leaf.set_shader_parameter("foliage",true)
	leaf.set_shader_parameter("atlas",load("res://atmosphere/courtyard-leaves.webp"))

	begin()
	south()
	finish("LoggiaCourtyard")
	begin()
	west()
	finish("BirchCourtyard")
	begin()
	north()
	finish("KitchenCourtyard")

func begin() -> void:
	shape = SurfaceTool.new()
	shape.begin(Mesh.PRIMITIVE_TRIANGLES)
	foliage = SurfaceTool.new()
	foliage.begin(Mesh.PRIMITIVE_TRIANGLES)

func finish(label: String) -> void:
	shape.index()
	var model := MeshInstance3D.new()
	model.name = label
	model.mesh = shape.commit()
	model.material_override = surface
	# Below and beyond the playable floor; don't add a second shadow or RTGI pass.
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(model)
	var leaves := MeshInstance3D.new()
	leaves.name = "Foliage"
	leaves.mesh = foliage.commit()
	leaves.material_override = leaf
	leaves.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	leaves.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	model.add_child(leaves)

func sync_light(solar: float) -> void:
	if absf(last_daylight-solar)<.024:return
	last_daylight=solar
	surface.set_shader_parameter("daylight",solar)
	leaf.set_shader_parameter("daylight",solar)

func vary(c: Color, amount: float = .08) -> Color:
	return c * rng.randf_range(1. - amount, 1. + amount)

func triangle(a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
	var n := (c - a).cross(b - a).normalized()
	for p in [a,b,c]:
		shape.set_normal(n)
		shape.set_color(tint)
		shape.add_vertex(p)
	triangle_count += 1

func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color) -> void:
	triangle(a,b,c,tint)
	triangle(a,c,d,tint)

func slab(p: Vector3, size: Vector3, tint: Color) -> void:
	var a := p - size*.5
	var b := p + size*.5
	var l := Vector3(a.x,b.y,a.z)
	var r := Vector3(b.x,b.y,a.z)
	var s := Vector3(b.x,b.y,b.z)
	var t := Vector3(a.x,b.y,b.z)
	var y := Vector3.DOWN*size.y
	quad(l,r,s,t,tint)
	quad(l,l+y,r+y,r,tint*.86)
	quad(r,r+y,s+y,s,tint*.83)
	quad(s,s+y,t+y,t,tint*.88)
	quad(t,t+y,l+y,l,tint*.82)

func branch(a: Vector3, b: Vector3, r0: float, r1: float) -> void:
	var direction := (b-a).normalized()
	var u := direction.cross(Vector3.FORWARD).normalized()
	var v := direction.cross(u)
	for i in 5:
		var f := (u*cos(TAU*i/5.)+v*sin(TAU*i/5.))
		var g := (u*cos(TAU*(i+1)/5.)+v*sin(TAU*(i+1)/5.))
		quad(a+g*r0,a+f*r0,b+f*r1,b+g*r1,vary(BARK,.15))

func crown(p: Vector3, spread: Vector3, tone: float) -> void:
	var tint := Color("#9d9a80").lerp(Color("#dadebb"),tone)
	var phase := rng.randf_range(0.,PI)
	for i in 2:
		var a := phase+TAU*i/4.
		var x := Vector3(cos(a)*spread.x,0.,sin(a)*spread.z)
		var y := Vector3(-sin(a)*.29,spread.y,cos(a)*.29)
		var center := p+Vector3(rng.randf_range(-.19,.19)*spread.x,rng.randf_range(-.24,.24)*spread.y,rng.randf_range(-.13,.13)*spread.z)
		var corners := [center-x+y,center+x+y,center+x-y,center-x-y]
		var coords := [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,1)]
		for j in [0,1,2,0,2,3]:
			foliage.set_color(vary(tint,.04))
			foliage.set_uv(coords[j])
			foliage.set_normal(Vector3.UP)
			foliage.add_vertex(corners[j])
		triangle_count += 2


func tree(at: Vector3, height: float, spread: float) -> void:
	var fork := at + Vector3(.12,height*.52,-.09)
	branch(at,fork,.034*height,.019*height)
	branch(fork,at+Vector3(.05,height*.88,.03),.019*height,.006*height)
	for i in 9:
		var a := i*2.399
		var strength := 1.-.055*i
		var center := at+Vector3(cos(a)*spread*strength,height*(.64+i*.025)+rng.randf_range(-.21,.21),sin(a)*spread*strength)
		if i<6:branch(fork,center,.013*height,.004)
		crown(center,Vector3(.66,.62,.67)*spread*rng.randf_range(.75,1.12),rng.randf())

func hedge(at: Vector3, width: float) -> void:
	for i in ceili(width/.48):
		crown(at+Vector3(i*.48,rng.randf_range(-.08,.11),rng.randf_range(-.14,.14)),Vector3(.43,.40,.37),rng.randf())

func south() -> void:
	# Sunken courtyard, not an opaque screen: keep the distant photograph above the silhouette.
	slab(Vector3(6.1,-3.03,7.9),Vector3(24.,.23,6.1),SOIL)
	# Exposed apron directly beneath foreground railing; tie the path into the photo ground.
	slab(Vector3(6.1,-2.92,6.87),Vector3(17.8,.10,1.36),PAVER*.79)
	slab(Vector3(6.0,-2.86,8.65),Vector3(15.6,.14,1.54),PAVER*.67)
	for j in 3:
		for i in 24:
			var x := -1.45+i*.64+(.24 if j%2 else 0.)
			slab(Vector3(x,-2.772,8.18+j*.49),Vector3(.627,.045,.476),vary(PAVER,.10))
	for limits in [[-1.4,4.3],[5.55,8.6],[9.55,13.9]]:
		var x: float = (limits[0]+limits[1])*.5
		var w: float = limits[1]-limits[0]
		slab(Vector3(x,-2.65,10.53),Vector3(w,.70,.35),LIME)
		slab(Vector3(x,-2.285,10.53),Vector3(w+.10,.085,.44),EDGE)
		for k in ceili(w/.72):
			var sx: float = minf(limits[1]-.20,limits[0]+.22+k*.72)
			slab(Vector3(sx,-2.80,10.351),Vector3(.014,.31,.014),LIME*.63)
		hedge(Vector3(limits[0]+.15,-2.32,10.78),w-.14)
	tree(Vector3(2.76,-2.89,9.35),4.13,1.11)
	tree(Vector3(10.43,-2.89,9.62),4.77,1.31)
	tree(Vector3(12.73,-2.89,11.96),4.17,1.01)
	# Trellis post and weathered garden bench sit lower than the large window's horizon.
	for x in [4.19,5.56]:
		slab(Vector3(x,-2.61,9.63),Vector3(.063,.35,.33),BARK)
	for j in 3:
		slab(Vector3(4.88,-2.40,9.49+j*.103),Vector3(1.63,.037,.083),BARK*1.30)
	for j in 2:
		slab(Vector3(4.88,-2.17+j*.10,9.75),Vector3(1.63,.071,.037),BARK*1.27)
	for x in [4.23,5.53]:
		slab(Vector3(x,-2.39,9.77),Vector3(.042,.44,.055),BARK)

func west() -> void:
	slab(Vector3(-6.1,-2.7,.0),Vector3(5.0,.18,18.6),PAVER*.75)
	slab(Vector3(-8.1,-2.43,.0),Vector3(.36,.63,10.55),LIME)
	slab(Vector3(-8.1,-2.10,.0),Vector3(.47,.08,10.72),EDGE)
	for i in 16:
		slab(Vector3(-6.3,-2.58,-4.9+i*.62),Vector3(1.13,.035,.606),vary(PAVER))
	tree(Vector3(-7.48,-2.64,-3.28),3.76,.78)
	tree(Vector3(-8.6,-2.64,3.78),3.98,.96)

func north() -> void:
	# Kitchen sees the separate service yard. Only low details, to leave daylight through.
	slab(Vector3(6.3,-2.47,-8.85),Vector3(13.3,.16,6.4),SOIL)
	slab(Vector3(6.3,-2.09,-9.52),Vector3(11.5,.62,.26),LIME)
	slab(Vector3(6.3,-1.75,-9.52),Vector3(11.6,.07,.34),EDGE)
	hedge(Vector3(1.25,-1.79,-9.8),10.33)
	tree(Vector3(4.18,-2.39,-9.20),4.15,.84)
	tree(Vector3(8.26,-2.39,-10.42),4.43,1.06)
