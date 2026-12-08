extends SceneTree
const Kraft=preload("res://guide/kraft.gd")
var failures:=PackedStringArray()
var checked:=0

func _initialize() -> void:
	call_deferred("run")

func check(ok:bool,reason:String) -> void:
	checked+=1
	if not ok:failures.append(reason)

func luminosity(value:Color) -> float:
	var linear:=value.srgb_to_linear()
	return .2126*linear.r+.7152*linear.g+.0722*linear.b

func run() -> void:
	var paper=Kraft.new()
	paper.prepare()
	check(paper.texture!=null and paper.texture.get_size()==Vector2(384,192),"SVG loads at its intended resolution")
	var original=paper.texture
	paper.prepare()
	check(original==paper.texture,"texture is cached without recreation")
	for dims in [Vector2(104,40),Vector2(145,34),Vector2(198,34),Vector2(232,100),Vector2(308,214),Vector2(360,160),Vector2(700,84)]:
		for kind in 4:
			var shape:=Kraft.contour(dims,kind)
			var triangles:=Geometry2D.triangulate_polygon(shape)
			check(shape.size()>20 and triangles.size()==(shape.size()-2)*3,"valid torn polygon %s %d"%[str(dims),kind])
			var fits:=true
			for point in shape:
				fits=fits and point.x>=-1. and point.x<=dims.x+1. and point.y>=-1. and point.y<=dims.y+1.
			check(fits,"shape stays inside layout proximity %s %d"%[str(dims),kind])
	var darkest:=luminosity(Color("#c29a65"))
	check((darkest+.05)/(luminosity(Kraft.INK)+.05)>7.,"near-black ink has strong contrast on the dark paper edge")
	check((darkest+.05)/(luminosity(Kraft.MUTED)+.05)>4.5,"muted instructions remain readable")
	for failure in failures:push_error(failure)
	print("Kraft UI: ",checked-failures.size(),"/",checked," passed")
	quit(0 if failures.is_empty() else 1)
