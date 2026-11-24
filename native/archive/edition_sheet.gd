extends Control

const Story=preload("res://archive/ferry_story.gd")
var host
var number:=1
var score:Dictionary={}

func _draw() -> void:
	if not host:return
	var h=host.room.hud
	draw_set_transform(Vector2.ZERO,0,size/Vector2(1460,940))
	var ivory:=Color("#e9e3d3")
	var ink:=Color("#34382f")
	var burgundy:=Color("#844c3c")
	draw_rect(Rect2(0,0,1460,940),ivory)
	draw_line(Vector2(70,58),Vector2(1390,58),ink,2)
	draw_string(h.mono,Vector2(73,95),"FERRY SERVICE     /     PRINT REGISTER",HORIZONTAL_ALIGNMENT_LEFT,-1,19,burgundy)
	draw_string(h.mono,Vector2(1075,94),"PRIVATE EDITION   %02d"%number,HORIZONTAL_ALIGNMENT_RIGHT,313,18,burgundy)
	draw_string(h.serif,Vector2(64,193),"末班渡轮",HORIZONTAL_ALIGNMENT_LEFT,-1,77,ink)
	draw_string(h.serif,Vector2(74,240),"The Last Ferry",HORIZONTAL_ALIGNMENT_LEFT,-1,34,burgundy)
	for i in 3:
		var id:int=host.data.order[i]
		var x:=72.+i*448.
		var tex:Texture2D=host.thumbs.get(id)
		draw_rect(Rect2(x,308,421,304),Color("#d6d0bf"))
		draw_rect(Rect2(x+3,303,415,302),Color("#f6f2e6"))
		if tex:draw_texture_rect(tex,Rect2(x+17,320,387,258),false)
		draw_string(h.mono,Vector2(x,655),"0%d  /  %s"%[i+1,Story.TIMES[id]],HORIZONTAL_ALIGNMENT_LEFT,-1,18,burgundy)
		draw_string(h.serif,Vector2(x-1,711),Story.TITLES[id],HORIZONTAL_ALIGNMENT_LEFT,-1,38,ink)
		var recipe:Dictionary=host.data.prints.get(str(id),{})
		if not recipe.is_empty():
			draw_string(h.mono,Vector2(x,753),"F7–%02d   •   %02d s   /   grade %.1f"%[12+id*6,roundi(recipe.seconds),recipe.grade],HORIZONTAL_ALIGNMENT_LEFT,-1,16,ink)
	draw_line(Vector2(71,825),Vector2(1389,825),ink)
	if not score.is_empty():
		draw_string(h.sans,Vector2(73,802),"声音附录    /    %s     ·     %.1f s"%[score.title,score["out"]-score["in"]],HORIZONTAL_ALIGNMENT_LEFT,900,18,burgundy)
	draw_string(h.sans,Vector2(72,874),"栖间暗房  /  由房间里的放大机印制",HORIZONTAL_ALIGNMENT_LEFT,-1,19,ink)
	draw_string(h.mono,Vector2(990,874),"DAY %02d    •    AFTERLIGHT"%host.room.s.day,HORIZONTAL_ALIGNMENT_RIGHT,397,17,burgundy)
