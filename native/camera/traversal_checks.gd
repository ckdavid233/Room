extends RefCounted
const TRAIL_START:=Vector3(16.78,.02,-.76)

func key(room,code:int) -> void:
	var event:=InputEventKey.new()
	event.physical_keycode=code
	event.pressed=true
	room._unhandled_input(event)

func hold(code:int,down:bool) -> void:
	var event:=InputEventKey.new()
	event.physical_keycode=code
	event.pressed=down
	Input.parse_input_event(event)

func ticks(room,count:int) -> void:
	for i in count:await room.get_tree().physics_frame

func peak(room,count:int,repeat_at:=-1) -> float:
	var highest:float=room.player.position.y
	for i in count:
		if i==repeat_at:key(room,KEY_SPACE)
		await room.get_tree().physics_frame
		highest=maxf(highest,room.player.position.y)
	return highest

func fixture(room,at:Vector3,size_:Vector3) -> StaticBody3D:
	return room.make_block(at,size_)

func run(t,room) -> void:
	room.start_play()
	await t.face(Vector3(-.35,.02,.15),Vector3(1.42,1.57,.15))
	await ticks(room,8)
	var old:int=room.traversal.jump_count
	var floor:float=room.player.position.y
	key(room,KEY_SPACE)
	var high:=await peak(room,53,14)
	var jump_height:=high-floor
	t.check(jump_height>.55 and jump_height<.84 and room.player.is_on_floor(),"Space produces a ballistic jump and lands on the room floor")
	t.check(room.traversal.jump_count==old+1,"pressing Space near the apex cannot double-jump")
	var roof:=fixture(room,room.player.position+Vector3.UP*1.82,Vector3(.88,.21,.92))
	await ticks(room,3)
	old=room.traversal.jump_count
	key(room,KEY_SPACE)
	high=await peak(room,28)
	t.check(high-room.player.position.y<.08 and room.traversal.jump_count==old,"low overhead geometry rejects a jump using the full capsule")
	roof.queue_free()
	room.set_mode("home_sofa")
	key(room,KEY_SPACE)
	await ticks(room,5)
	t.check(room.traversal.jump_due==0. and room.traversal.jump_count==old,"seated movement never buffers a jump")
	room.set_mode("play")
	var visit=room.forest_visit
	await t.face(TRAIL_START,visit.ENTRY)
	key(room,KEY_E)
	var limit:=Time.get_ticks_msec()+25000
	while visit.loading and Time.get_ticks_msec()<limit:await room.get_tree().process_frame
	t.check(visit.active,"normal E at forest light reaches authored traversal terrain")
	if not visit.active:return
	var rock:=visit.scene.get_node_or_null("ForestShoulderStone") as StaticBody3D
	t.check(rock!=null and rock.has_meta("mantle_anchor"),"authored moss rock has a real solid climbable top")
	if not rock:return
	var top:Vector3=rock.to_global(rock.get_meta("mantle_anchor"))
	var x:=top.x-1.29
	var z:=top.z
	var approach:=Vector3(x,visit.scene.terrain_y(x-visit.scene.ORIGIN.x,z)+.06,z)
	await t.face(approach,Vector3(top.x,top.y-.015,z))
	await ticks(room,12)
	var begin:Vector3=room.player.position
	hold(KEY_W,true)
	await ticks(room,52)
	hold(KEY_W,false)
	await ticks(room,10)
	t.check(room.player.position.x>begin.x+.20 and room.player.position.x<top.x-.32 and room.player.position.y<top.y-.20,"WASD reaches but cannot walk through the moss rock")
	t.check(room.traversal.hint_body==rock and not room.traversal.hint().is_empty(),"solid authored rock offers a close range mantle prompt")
	var cap:=fixture(room,top+Vector3.UP*1.28,Vector3(.79,.27,.84))
	await ticks(room,3)
	var old_mantles:int=room.traversal.mantle_count
	key(room,KEY_E)
	await ticks(room,42)
	t.check(room.traversal.mantle_count==old_mantles and room.player.position.y<top.y-.20,"E refuses a climb without landing headroom")
	cap.queue_free()
	await ticks(room,8)
	key(room,KEY_E)
	await ticks(room,60)
	t.check(room.traversal.mantle_count==old_mantles+1 and room.player.is_on_floor(),"forest E performs one collision-constrained mantle and lands")
	t.check(absf(room.player.position.y-top.y)<.10 and Vector2(room.player.position.x-top.x,room.player.position.z-top.z).length()<.14,"the real rock top supports the player's feet at the verified landing")
	print("QA TRAVERSAL jump_height=",jump_height," floor=",floor," forest_feet=",room.player.position," rock_top=",top," mantles=",room.traversal.mantle_count)
	if DisplayServer.get_name()!="headless":await t.shot("forest-mantle-landing")
