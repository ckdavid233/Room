extends SceneTree
## Run with --headless --path native --script res://home/ritual_checks.gd -- --qa
## Set AFTERLIGHT_QA_DIR to a new temporary directory, never to a real save folder.
const Ritual=preload("res://home/ritual.gd")
const UI=preload("res://interface.gd")
const Memory=preload("res://world_state.gd")
var failures:=PackedStringArray()
var assertions:=0

class Station:
	var d:Dictionary={}
class Household:
	var coffee:=Station.new()
class Home:
	var d:Dictionary={"meals":4,"stage":"empty","tap":false}
	var household:=Household.new()
class RoomProof:
	var ready_for_play:=true
	var mode:="play"
	var in_transition:=false
	var quiet_walk:=false
	var home:=Home.new()
	var tea:=Station.new()
	var s:Dictionary={"day":1,"ritual":{}}
	var hud
	var saves:=0
	func save_game() -> void:
		saves+=1
		hud.remember_ritual()

func _initialize() -> void:
	call_deferred("run")

func check(ok:bool,what:String) -> void:
	assertions+=1
	if not ok:failures.append(what)

func press(ui,k:int,echo:=false) -> void:
	var event:=InputEventKey.new()
	event.pressed=true
	event.echo=echo
	event.physical_keycode=k
	ui._input(event)

func run() -> void:
	if not OS.get_cmdline_user_args().has("--qa") or OS.get_environment("AFTERLIGHT_QA_DIR").is_empty():
		push_error("Ritual test refused without isolated --qa directory")
		quit(2)
		return
	var room:=RoomProof.new()
	var hud=UI.new()
	hud.room=room
	hud.hide()
	root.add_child(hud)
	room.hud=hud
	room.tea.d={"logged":2}
	room.home.household.coffee.d={"cups":8}
	press(hud,KEY_N)
	check(room.saves==0,"N does not start a page while panel is closed")
	room.mode="computer"
	press(hud,KEY_F7)
	check(not hud.ritual_open,"F7 does not affect the computer")
	room.mode="play"
	press(hud,KEY_F7)
	check(hud.ritual_open,"F7 opens")
	press(hud,KEY_F7,true)
	check(hud.ritual_open,"held F7 does not repeatedly toggle")
	press(hud,KEY_N)
	var page:Dictionary=room.s.ritual
	check(room.saves==1 and page.active and page.done.is_empty(),"N opts in; older meals and drinks not counted")
	press(hud,KEY_N)
	check(room.saves==1,"N does not reset a page in progress")
	room.home.d.meals=5
	room.save_game()
	check(page.done.get("meal")=="吃了煎蛋" and page.done.size()==1,"real breakfast increments once")
	room.save_game()
	check(page.done.size()==1,"saving again does not repeat an entry")
	room.home.household.coffee.d.cups=9
	room.save_game()
	check(page.done.get("drink")=="喝了手冲咖啡","coffee qualifies for drink")
	room.tea.d.logged=3
	room.save_game()
	check(page.done.get("drink")=="喝了手冲咖啡" and page.done.size()==2,"tea is an alternative, not a duplicate")
	room.home.d.stage="sink"
	room.home.d.tap=true
	room.save_game()
	check(not page.done.has("wash"),"placing plate under open water is not counted as completed wash")
	var m=Memory.new()
	m.restore()
	m.data.ritual=page
	check(m.store(),"world save writes active progress")
	var resumed=Memory.new()
	resumed.restore()
	room.s.ritual=resumed.data.ritual
	hud.ritual_page={}
	page=hud.ritual_state()
	check(page.active and page.done.size()==2 and page.previous.stage=="sink","actual disk save and restore retains in-progress page and wash state")
	room.home.d.stage="empty"
	room.home.d.tap=false
	room.s.day=2
	room.save_game()
	check(page.done.has("wash") and page.done.size()==3 and not page.active,"finished wash closes the complete page")
	check(page.last.day==2 and page.last.entries.size()==3,"finished page records completion day and entries")
	press(hud,KEY_N)
	check(page.active and page.done.is_empty() and page.last.entries.size()==3,"new page keeps previous completed entry without carrying credit")
	room.tea.d.logged=4
	room.save_game()
	check(page.done.get("drink")=="尝了窗边茶","tea qualifies instead of coffee")
	press(hud,KEY_F7)
	check(not hud.ritual_open and page.active and page.done.size()==1,"closing panel does not clear progress")
	hud.free()
	for msg in failures:push_error(msg)
	print("Resident notebook: ",assertions-failures.size(),"/",assertions," passed")
	quit(0 if failures.is_empty() else 1)
