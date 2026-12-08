extends RefCounted
## Cached, local paper artwork. No screen sampling, animated noise, or UI shader.
const INK:=Color("#1b130d")
const MUTED:=Color("#3d2b20")
const RULE:=Color("#68483270")
const PENCIL:=Color("#8e553a")
var texture:ImageTexture
var pieces:Dictionary={}

func prepare() -> void:
	if texture:return
	var rng:=RandomNumberGenerator.new()
	rng.seed=242315
	var svg:=PackedStringArray()
	svg.append('<svg xmlns="http://www.w3.org/2000/svg" width="384" height="192" viewBox="0 0 384 192"><defs><linearGradient id="kraft" x1="0" y1="0" x2="1" y2="1" gradientUnits="objectBoundingBox"><stop stop-color="#d8b37c"/><stop offset=".38" stop-color="#e6c492"/><stop offset=".73" stop-color="#deba87"/><stop offset="1" stop-color="#cca36d"/></linearGradient></defs><rect width="384" height="192" fill="url(#kraft)"/>')
	for i in 2850:
		var x:=rng.randf_range(0.,384.)
		var y:=rng.randf_range(0.,192.)
		var dx:=rng.randf_range(.27,3.1)
		var dy:=rng.randf_range(-1.2,1.2)
		var tint:="#674327" if i%3==0 else ("#946337" if i%3==1 else "#f9dda6")
		svg.append('<path d="M %.2f %.2f l %.2f %.2f" opacity="%.2f" fill="none" stroke="%s" stroke-width="%.2f" stroke-linecap="round"/>'%[x,y,dx,dy,rng.randf_range(.10,.28),tint,rng.randf_range(.4,.95)])
	svg.append("</svg>")
	var image:=Image.new()
	if image.load_svg_from_string("".join(svg))!=OK:
		image=Image.create_empty(2,2,false,Image.FORMAT_RGBA8)
		image.fill(Color("#dfbe8b"))
	texture=ImageTexture.create_from_image(image)

static func contour(size:Vector2,kind:=0) -> PackedVector2Array:
	var w:=size.x
	var h:=size.y
	var rough:=minf(h*.06,4.6)
	var cut:=minf(h*.21,17.)
	var rand:=RandomNumberGenerator.new()
	rand.seed=62719+2513*kind
	var p:=PackedVector2Array()
	var n:=clampi(roundi(w/14.),12,42)
	for i in range(n+1):
		var t:=float(i)/float(n)
		p.append(Vector2(lerpf(.38*cut,w-cut,t),lerpf(rough*.45,rough*1.22,t)+rand.randf_range(-rough*.57,rough*.40)))
	var sides:=clampi(roundi(h/13.),3,17)
	for i in range(sides+1):
		var t:=float(i)/float(sides)
		p.append(Vector2(w-rough*.75+rand.randf_range(-rough*.56,rough*.43),lerpf(cut,h-cut*.48,t)))
	for i in range(n+1):
		var t:=float(i)/float(n)
		p.append(Vector2(lerpf(w-cut*.75,cut*.97,t),h-lerpf(rough*.54,rough*1.34,t)+rand.randf_range(-rough*.52,rough*.46)))
	for i in range(sides+1):
		var t:=float(i)/float(sides)
		p.append(Vector2(rough*.93+rand.randf_range(-rough*.51,rough*.57),lerpf(h-cut*1.18,cut*.78,t)))
	return p

func piece(canvas:CanvasItem,slot:String,r:Rect2,kind:=0) -> void:
	prepare()
	var cached:Dictionary=pieces.get(slot,{})
	if cached.is_empty() or cached.rect!=r:
		var outline:=contour(r.size,kind)
		var poly:=PackedVector2Array()
		var uv:=PackedVector2Array()
		var shadow:=PackedVector2Array()
		var ambient:=PackedVector2Array()
		for q in outline:
			poly.append(r.position+q)
			uv.append(q/r.size)
			shadow.append(r.position+q+Vector2(1.2,3.1))
			ambient.append(r.position+q+Vector2(3.0,6.2))
		cached={"rect":r,"poly":poly,"uv":uv,"shadow":shadow,"ambient":ambient}
		pieces[slot]=cached
	canvas.draw_colored_polygon(cached.ambient,Color("#190e1028"))
	canvas.draw_colored_polygon(cached.shadow,Color("#21120968"))
	canvas.draw_polygon(cached.poly,PackedColorArray([Color.WHITE]),cached.uv,texture)

func rule(canvas:CanvasItem,start:Vector2,width:float) -> void:
	canvas.draw_polyline(PackedVector2Array([start,start+Vector2(width*.34,.6),start+Vector2(width*.72,-.2),start+Vector2(width,.45)]),RULE,1.,true)
