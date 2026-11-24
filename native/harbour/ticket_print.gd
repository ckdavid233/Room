extends Control
var room
var report:Dictionary
func _draw() -> void:
	if not room or report.is_empty():return
	var paper:=Color("#ebe1c6")
	var ink:=Color("#334039")
	var stamp:=Color("#914e40")
	var mono:Font=room.hud.mono
	var serif:Font=room.hud.serif
	draw_set_transform(Vector2.ZERO,0,size/Vector2(780,360))
	draw_rect(Rect2(0,0,780,360),paper)
	draw_rect(Rect2(10,10,760,340),ink,false,2)
	draw_rect(Rect2(18,18,744,324),ink,false,1)
	draw_string(mono,Vector2(41,54),"PIER SERVICE   •   HARBOUR DISPATCH",HORIZONTAL_ALIGNMENT_LEFT,-1,18,stamp)
	draw_string(serif,Vector2(39,129),"渡 口 船 票",HORIZONTAL_ALIGNMENT_LEFT,-1,54,ink)
	draw_line(Vector2(40,150),Vector2(575,150),ink,2)
	var nav=preload("res://harbour/navigation.gd")
	draw_string(serif,Vector2(41,199),nav.NAMES[report.route],HORIZONTAL_ALIGNMENT_LEFT,-1,31,ink)
	draw_string(mono,Vector2(43,239),"%02d PORT CALLS    /    %02d:%02d"%[report.stops,floori(report.time/60.),floori(report.time)%60],HORIZONTAL_ALIGNMENT_LEFT,-1,24,ink)
	draw_string(mono,Vector2(42,309),"AFT-07       RECEIPT  %05d"%report.serial,HORIZONTAL_ALIGNMENT_LEFT,-1,18,stamp)
	for i in range(13):draw_line(Vector2(601,23+i*24),Vector2(601,35+i*24),ink,1.2)
	for i in 3:
		var c:=Vector2(683,87+i*80)
		draw_circle(c,26,stamp if i<report.stars else Color("#bcb7a2"),false,2,true)
		if i<report.stars:
			draw_arc(c,21,0.,TAU,34,stamp,1,true)
			draw_string(serif,c+Vector2(-14,10),"渡",HORIZONTAL_ALIGNMENT_LEFT,-1,27,stamp)
