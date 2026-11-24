extends Control
var room
var roll:Dictionary
var frames:Array=[]
var inverted:=false
const FIELD:=Vector2(1780,1040)
func label(pos:Vector2,s:String,fs:int,c:Color,font:Font) -> void:
	draw_string(font,pos,s,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,c)
func _draw() -> void:
	if not room:return
	var ink:=Color("#242821")
	var stock:=Color("#e6ddc6")
	var brass:=Color("#d1aa68")
	draw_set_transform(Vector2.ZERO,0.,size/FIELD)
	draw_rect(Rect2(Vector2.ZERO,FIELD),stock)
	draw_texture_rect(preload("res://post/writing-paper.jpg"),Rect2(Vector2.ZERO,FIELD),false,Color(1,1,1,.19))
	draw_line(Vector2(55,45),Vector2(1725,45),ink,2)
	label(Vector2(59,86),"ESTUARY  /  INDIVIDUAL CONTACT RECORD",24,ink,room.hud.mono)
	label(Vector2(58,150),"银盐底片" if inverted else "七号房接触印相",52,ink,room.hud.serif)
	label(Vector2(1110,91),"ROLL %03d     /     135–6"%roll.number,31,ink,room.hud.mono)
	label(Vector2(1110,145),"%s   •   %s °C   •   %.1f s"%[room.rolls.STOCK[roll.stock],str(roll.temperature),roll.seconds],26,ink,room.hud.sans)
	for j in 2:
		var y:=181.+j*393.
		draw_rect(Rect2(56,y,1668,368),Color("#211f1b"))
		for p in 38:
			for top in [y+8,y+344]:draw_style_box(hole(),Rect2(66+p*43.2,top,20,12))
		for col in 3:
			var i:=j*3+col
			var box:=Rect2(85+col*547,y+36,520,281)
			draw_rect(box,Color("#2d2b25"))
			if i<frames.size() and frames[i]:
				var tex:Texture2D=frames[i]
				var scale_:=minf(box.size.x/tex.get_width(),box.size.y/tex.get_height())
				var dims:=tex.get_size()*scale_
				draw_texture_rect(tex,Rect2(box.get_center()-dims*.5,dims),false)
			label(Vector2(box.position.x,y+337),"ESTUARY  "+str(room.rolls.ASA[roll.stock])+"     "+str(i+1)+" A",13,brass,room.hud.mono)
			label(Vector2(box.end.x-61,y+337),"➤  %d"%(i+1),13,brass,room.hud.mono)
	draw_line(Vector2(55,977),Vector2(1725,977),ink)
	label(Vector2(59,1010),"ROOM 07     /     %d FRAMES     /     %d INVERSIONS"%[roll.frames.size(),roll.turns],19,ink,room.hud.mono)
	label(Vector2(1176,1010),"私人留存  ·  "+roll.note,20,ink,room.hud.sans)

var cutout:StyleBoxFlat
func hole() -> StyleBoxFlat:
	if not cutout:
		cutout=StyleBoxFlat.new()
		cutout.bg_color=Color("#d3c8ae")
		cutout.set_corner_radius_all(3)
	return cutout
