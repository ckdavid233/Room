extends Control
const PAPER=preload("res://post/writing-paper.jpg")
const STAMP=preload("res://post/stamp-3.jpg")
const Brew=preload("res://tea/brewing.gd")
const INK:=Color("#344137")
const RED:=Color("#89533d")
const OLIVE:=Color("#63704c")
var host
var photo:Texture2D

func line(s:String,x:float,y:float,pixels:int,color:Color,font:Font,span:float=-1.,align:=HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(font,Vector2(x,y),s,align,span,pixels,color)

func wrapped(s:String,x:float,y:float,columns:int,font:Font,pixels:int,color:Color) -> void:
	for k in ceili(float(s.length())/columns):
		line(s.substr(k*columns,columns),x,y+k*(pixels+7),pixels,color,font)

func _draw() -> void:
	if not host or host.d.sent.size()!=3:return
	var hud=host.room.hud
	draw_set_transform(Vector2.ZERO,0,size/Vector2(1500,840))
	draw_texture_rect(PAPER,Rect2(0,0,1500,840),false)
	var records:Array=host.d.sent
	var sound:Dictionary=records[1].attachment
	var tea:Dictionary=records[2].attachment
	draw_line(Vector2(52,51),Vector2(1448,51),INK,2.)
	line("ESTUARY HOUSE   /   THE SUNDAY POST",53,80,17,OLIVE,hud.mono)
	line("PRIVATE CORRESPONDENCE   •   07",1064,80,16,OLIVE,hud.mono,380,HORIZONTAL_ALIGNMENT_RIGHT)
	line("星期日回港",51,160,62,INK,hud.serif)
	line("Sunday at Room Seven",57,206,31,RED,hud.serif)
	draw_texture_rect(STAMP,Rect2(1355,90,76,94),false)
	draw_arc(Vector2(1337,145),51,0,TAU,70,Color("#67715b"),2,true)
	line("FAR LIGHT",1288,148,14,OLIVE,hud.mono,96,HORIZONTAL_ALIGNMENT_CENTER)
	for i in 3:
		var x:=618.+i*285.
		draw_line(Vector2(x,244),Vector2(x+253,244),RED,1.)
		line(["西栅邮亭","东堤信站","远灯岛"][i],x,274,20,RED,hud.serif)
		line("DAY %02d"%int(records[i].day),x,301,14,OLIVE,hud.mono)
	draw_rect(Rect2(52,247,522,381),Color("#b6ac93"))
	draw_rect(Rect2(49,242,520,379),Color("#f6f1e3"))
	if photo:
		var r:=Rect2(61,255,496,346)
		var dims:=Vector2(photo.get_size())
		var ratio:=maxf(r.size.x/dims.x,r.size.y/dims.y)
		var crop:=r.size/ratio
		draw_texture_rect_region(photo,r,Rect2((dims-crop)*.5,crop))
	line(records[0].attachment.name,54,667,28,INK,hud.serif)
	wrapped(records[0].note,55,707,22,hud.serif,19,OLIVE)
	var wr:=Rect2(615,331,554,108)
	draw_rect(wr,Color("#344b43"))
	var wave:PackedFloat32Array=sound.wave
	var peak:=.0001
	for value in wave:peak=maxf(peak,value)
	for i in wave.size():
		var x:=wr.position.x+18.+i*(wr.size.x-36.)/maxf(1,wave.size()-1)
		var a:=maxf(1.,sqrt(wave[i]/peak)*36.)
		draw_line(Vector2(x,wr.get_center().y-a),Vector2(x,wr.get_center().y+a),Color("#d4cfac"),2)
	line(sound.name,615,481,25,INK,hud.serif)
	line("%.1f s   /   STEREO"%float(sound.seconds),615,515,16,RED,hud.mono)
	wrapped(records[1].note,615,566,20,hud.serif,19,OLIVE)
	var c:=Vector2(1303,396)
	draw_circle(c,75,Color("#b3a389"),true,-1,true)
	draw_circle(c,72,Color("#e9e0bf"),true,-1,true)
	draw_circle(c,59,Brew.color(tea.leaf,tea.strength),true,-1,true)
	draw_arc(c,51,-2.7,-1.03,32,Color("#ecdbb4"),2,true)
	line(tea.name,1200,500,27,INK,hud.serif,211,HORIZONTAL_ALIGNMENT_CENTER)
	line("%.0f ℃    %.0f s"%[tea.temperature,tea.seconds],1200,534,18,RED,hud.mono,211,HORIZONTAL_ALIGNMENT_CENTER)
	wrapped(records[2].note,1201,578,12,hud.serif,18,OLIVE)
	draw_line(Vector2(615,659),Vector2(1445,659),OLIVE,1.)
	line("以后谁先回来，就请谁烧水。",616,713,31,INK,hud.serif)
	line("闻岚，星期日",1134,757,22,RED,hud.serif,310,HORIZONTAL_ALIGNMENT_RIGHT)
	draw_line(Vector2(52,794),Vector2(1448,794),INK,1.5)
