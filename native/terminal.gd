extends Control
## A small persistent workstation, drawn entirely into the monitor's SubViewport.
## key() receives key presses. pointer() takes normalized top-left screen coordinates.

signal solved
signal archive_order_changed(new_order:Array)
signal archive_publish_requested
signal night_audit_requested
signal pulse_range_requested

const STORE := "user://terminal.cfg"
const CANVAS := Vector2(1024, 576)
const RESOLUTION := Vector2(960, 540)
const GRID := Vector2i(7, 5)
const BOARD := Vector2(57, 145)
const CELL := 75.0
const CREAM := Color("#e5eee2")
const MINT := Color("#a9eed7")
const MUTED := Color("#9cb7bc")
const FOCUS := Color("#90c4ba")
const INK := Color("#132e38")
const CIRCUITS := [
	{
		"title": "折返", "source": Vector2i(0, 3), "direction": Vector2i.RIGHT,
		"receiver": Vector2i(6, 1), "mirrors": [Vector2i(2, 3), Vector2i(2, 1)],
		"initial": [1, 1], "blocks": [Vector2i(5, 3), Vector2i(4, 2), Vector2i(2, 0)],
	},
	{
		"title": "回廊", "source": Vector2i(1, 0), "direction": Vector2i.DOWN,
		"receiver": Vector2i(2, 4),
		"mirrors": [Vector2i(1, 1), Vector2i(4, 1), Vector2i(4, 3), Vector2i(2, 3)],
		"initial": [0, 0, 1, 1], "blocks": [Vector2i(5, 1), Vector2i(4, 4), Vector2i(1, 3), Vector2i(3, 2)],
	},
	{
		"title": "交汇", "source": Vector2i(6, 3), "direction": Vector2i.LEFT,
		"receiver": Vector2i(0, 2),
		"mirrors": [Vector2i(4, 3), Vector2i(4, 1), Vector2i(1, 1), Vector2i(1, 3), Vector2i(3, 3), Vector2i(3, 2)],
		"initial": [0, 0, 1, 0, 1, 0], "blocks": [Vector2i(4, 0), Vector2i(0, 1), Vector2i(2, 4)],
	},
]

enum Page { DESKTOP, PUZZLE, ALBUM, ARCHIVE, TAPES, HARBOUR, OPTICS, HOME, NIGHT_AUDIT, ARCADE }
var ledger
var arcade=preload("res://home/pulse_arcade.gd").new()
var harbour=preload("res://harbour/application.gd").new()
var optics=preload("res://optics/workbench.gd").new()
var tape
var tape_screen=preload("res://soundroom/tape_screen.gd").new()
var archive_data:Dictionary={}
var archive_images:Array=[]
var archive_order:Array=[0,1,2]
var archive_cursor:=0
var archive_holding:=false

var active := false
var page := Page.DESKTOP
var level := 0
var moves := 0
var best := PackedInt32Array([0, 0, 0])
var orientations := PackedInt32Array([1, 1])
var cursor := Vector2i(2, 3)
var connected := false
var store_path := STORE
var beam := PackedVector2Array()
var phase := 0.0
var elapsed := 0.0
var clock_text := ""
var regular: Font
var bold: Font
var serif: Font
var mono: Font


func _ready() -> void:
	custom_minimum_size = RESOLUTION
	if size.x < RESOLUTION.x or size.y < RESOLUTION.y:
		size = RESOLUTION
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sans := PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "PingFang SC", "Noto Sans CJK SC", "WenQuanYi Micro Hei", "sans-serif"])
	regular = _font(sans, 400)
	bold = _font(sans, 650)
	serif = _font(PackedStringArray(["SimSun", "Songti SC", "Noto Serif CJK SC", "Microsoft YaHei", "serif"]), 500)
	mono = _font(PackedStringArray(["Consolas", "Menlo", "DejaVu Sans Mono", "monospace"]), 400)
	if clock_text.is_empty():
		clock_text = Time.get_time_string_from_system().left(5)
	if OS.get_cmdline_user_args().has("--qa"):
		var qa_root := OS.get_environment("AFTERLIGHT_QA_DIR")
		if qa_root.is_empty():
			qa_root = OS.get_cache_dir().path_join("afterlight-qa")
		var progress_dir := qa_root.path_join("progress")
		DirAccess.make_dir_recursive_absolute(progress_dir)
		store_path = progress_dir.path_join("terminal.cfg")
	_load()
	_trace()
	set_process(false)
	_refresh()


func _font(names: PackedStringArray, weight: int) -> Font:
	var f := SystemFont.new()
	f.font_names = names
	f.font_weight = weight
	return f


func set_clock(time_text: String) -> void:
	if clock_text != time_text:
		clock_text = time_text
		_refresh()

func set_archive(data:Dictionary,images:Array) -> void:
	archive_data=data
	archive_images=images
	archive_order=data.order.duplicate()
	_refresh()

func archive_move(amount:int) -> void:
	var next:=clampi(archive_cursor+amount,0,2)
	if archive_holding and next!=archive_cursor:
		var item=archive_order[archive_cursor]
		archive_order[archive_cursor]=archive_order[next]
		archive_order[next]=item
		archive_order_changed.emit(archive_order.duplicate())
	archive_cursor=next
	_refresh()


func _refresh() -> void:
	queue_redraw()
	if is_inside_tree():
		var monitor_view := get_viewport() as SubViewport
		if monitor_view:
			monitor_view.render_target_update_mode = SubViewport.UPDATE_ONCE


func enter() -> void:
	active = true
	_set_page(Page.DESKTOP)


func exit_terminal() -> void:
	active = false
	_set_page(Page.DESKTOP)


func _set_page(next: Page) -> void:
	if page==Page.HARBOUR and next!=Page.HARBOUR:harbour.leave()
	if page==Page.OPTICS and next!=Page.OPTICS:optics.leave()
	if page==Page.ARCADE and next!=Page.ARCADE:arcade.leave()
	page = next
	if page==Page.HARBOUR:harbour.open()
	if page==Page.OPTICS:optics.open()
	if page==Page.ARCADE:
		arcade.enter()
		elapsed=0.
	set_process(active and page in [Page.PUZZLE,Page.HARBOUR,Page.OPTICS,Page.ARCADE])
	_refresh()


func _process(dt: float) -> void:
	if page==Page.ARCADE:
		if arcade.state==arcade.State.RUNNING:
			arcade.step(dt,arcade.movement(),arcade.aim_direction(),Input.is_physical_key_pressed(KEY_SPACE))
			elapsed+=dt
			if elapsed>=1./45. or arcade.state in [arcade.State.WON,arcade.State.LOST]:
				elapsed=fmod(elapsed,1./45.)
				_refresh()
		if arcade.state in [arcade.State.WON,arcade.State.LOST] and not arcade.summary_saved:
			arcade.summary_saved=true
			_store()
		return
	if page==Page.OPTICS:
		optics.process(dt)
		return
	if page==Page.HARBOUR:
		harbour.process(dt)
		return
	phase = fmod(phase + dt, 600.0)
	elapsed += dt
	if elapsed >= 1.0 / 14.0:
		elapsed = 0.0
		_refresh()


func _store() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "level", level)
	cfg.set_value("progress", "orientations", orientations)
	cfg.set_value("progress", "moves", moves)
	cfg.set_value("progress", "best", best)
	cfg.set_value("arcade","pulse_best",arcade.best)
	if cfg.save(store_path + ".new") != OK:
		return
	var dir := DirAccess.open(store_path.get_base_dir())
	if dir == null:
		return
	if dir.file_exists("terminal.cfg"):
		if dir.file_exists("terminal.cfg.bak"):
			dir.remove("terminal.cfg.bak")
		if dir.rename("terminal.cfg", "terminal.cfg.bak") != OK:
			return
	dir.rename("terminal.cfg.new", "terminal.cfg")


func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(store_path) != OK:
		if cfg.load(store_path + ".bak") != OK:
			return
	var record:Variant=cfg.get_value("arcade","pulse_best",0)
	if record is int:arcade.best=clampi(record,0,99999)
	var saved_level: Variant = cfg.get_value("progress", "level", -1)
	var saved_moves: Variant = cfg.get_value("progress", "moves", -1)
	var saved_best: Variant = cfg.get_value("progress", "best", null)
	var saved_mirrors: Variant = cfg.get_value("progress", "orientations", null)
	if typeof(saved_level) != TYPE_INT or saved_level < 0 or saved_level >= CIRCUITS.size():
		return
	if typeof(saved_moves) != TYPE_INT or saved_moves < 0:
		return
	if typeof(saved_mirrors) != TYPE_PACKED_INT32_ARRAY or saved_mirrors.size() != CIRCUITS[saved_level].mirrors.size():
		return
	if typeof(saved_best) != TYPE_PACKED_INT32_ARRAY or saved_best.size() != CIRCUITS.size():
		return
	for value: int in saved_mirrors:
		if value != 0 and value != 1:
			return
	for score: int in saved_best:
		if score < 0:
			return
	level = saved_level
	moves = saved_moves
	best = saved_best
	orientations = saved_mirrors
	cursor = CIRCUITS[level].mirrors[0]


func _start(next_level: int) -> void:
	level = next_level
	moves = 0
	orientations = PackedInt32Array(CIRCUITS[level].initial)
	cursor = CIRCUITS[level].mirrors[0]
	_trace()
	_store()
	_set_page(Page.PUZZLE)


func _launch() -> void:
	if level == CIRCUITS.size() - 1 and connected:
		_set_page(Page.ALBUM)
		return
	cursor = CIRCUITS[level].mirrors[0]
	_set_page(Page.PUZZLE)


func _advance() -> void:
	if level + 1 == CIRCUITS.size():
		_set_page(Page.ALBUM)
	else:
		_start(level + 1)


func _flip(cell: Vector2i) -> void:
	if connected:
		return
	cursor = cell
	var slot: int = CIRCUITS[level].mirrors.find(cell)
	if slot >= 0:
		orientations[slot] = 1 - orientations[slot]
		moves += 1
		_trace()
		if connected and (best[level] == 0 or moves < best[level]):
			best[level] = moves
		_store()
		if connected and level == CIRCUITS.size() - 1:
			solved.emit()
	_refresh()


func _trace() -> void:
	var circuit: Dictionary = CIRCUITS[level]
	var cell: Vector2i = circuit.source
	var direction: Vector2i = circuit.direction
	var visited := {}
	beam = PackedVector2Array([_cell_center(cell) - Vector2(direction) * CELL * 0.37, _cell_center(cell)])
	connected = false
	while true:
		if cell == circuit.receiver:
			connected = true
			return
		var state := Vector4i(cell.x, cell.y, direction.x, direction.y)
		if visited.has(state):
			return
		visited[state] = true
		var mirror: int = circuit.mirrors.find(cell)
		if mirror >= 0:
			direction = Vector2i(direction.y, direction.x)
			if orientations[mirror] == 0:
				direction = -direction
		var next := cell + direction
		if not Rect2i(Vector2i.ZERO, GRID).has_point(next) or circuit.blocks.has(next):
			beam.append(_cell_center(cell) + Vector2(direction) * CELL * 0.43)
			return
		cell = next
		beam.append(_cell_center(cell))


func _cell_center(cell: Vector2i) -> Vector2:
	return BOARD + (Vector2(cell) + Vector2(0.5, 0.5)) * CELL


func key(code: int) -> void:
	if not active:
		return
	var confirm := code in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]
	if code == KEY_BACKSPACE:
		archive_holding=false
		_set_page(Page.DESKTOP)
	elif page==Page.DESKTOP and code==KEY_F:
		_set_page(Page.ARCHIVE)
	elif page==Page.DESKTOP and code==KEY_V:
		_set_page(Page.TAPES)
	elif page==Page.DESKTOP and code==KEY_N:
		_set_page(Page.HARBOUR)
	elif page==Page.NIGHT_AUDIT and code in [KEY_ENTER,KEY_KP_ENTER]:
		night_audit_requested.emit()
	elif page==Page.DESKTOP and code==KEY_Y:
		_set_page(Page.NIGHT_AUDIT)
	elif page==Page.DESKTOP and code==KEY_B:
		pulse_range_requested.emit()
	elif page==Page.DESKTOP and code==KEY_M:
		_set_page(Page.ARCADE)
	elif page==Page.ARCADE:
		arcade.key(code)
		_refresh()
	elif page==Page.DESKTOP and code==KEY_H:
		_set_page(Page.HOME)
	elif page==Page.HOME:
		ledger.key(code)
	elif page==Page.DESKTOP and code==KEY_O:
		_set_page(Page.OPTICS)
	elif page==Page.OPTICS:
		optics.key(code)
	elif page==Page.HARBOUR:
		harbour.key(code)
	elif page==Page.TAPES:
		tape_screen.key(self,code)
	elif page==Page.ARCHIVE:
		match code:
			KEY_LEFT,KEY_A:archive_move(-1)
			KEY_RIGHT,KEY_D:archive_move(1)
			KEY_SPACE:
				archive_holding=not archive_holding
				_refresh()
			KEY_ENTER,KEY_KP_ENTER:
				if archive_images.count(null)==0 and archive_images.size()==3:archive_publish_requested.emit()
	elif page == Page.DESKTOP and confirm:
		_launch()
	elif page == Page.ALBUM and confirm:
		_start(0)
	elif page == Page.PUZZLE:
		if confirm:
			if connected:
				_advance()
			else:
				_flip(cursor)
		elif code == KEY_R:
			_start(level)
		else:
			match code:
				KEY_UP, KEY_W: cursor.y -= 1
				KEY_DOWN, KEY_S: cursor.y += 1
				KEY_LEFT, KEY_A: cursor.x -= 1
				KEY_RIGHT, KEY_D: cursor.x += 1
			cursor = cursor.clamp(Vector2i.ZERO, GRID - Vector2i.ONE)
			_refresh()


func pointer(uv: Vector2) -> void:
	if not active or not uv.is_finite():
		return
	var p := uv * CANVAS
	if page == Page.DESKTOP:
		if Rect2(51, 317, 250, 87).has_point(p):
			_launch()
		elif Rect2(310,317,244,87).has_point(p):_set_page(Page.ARCHIVE)
		elif Rect2(551,317,220,87).has_point(p):_set_page(Page.TAPES)
		elif Rect2(777,317,217,87).has_point(p):_set_page(Page.HARBOUR)
		elif Rect2(55,407,327,64).has_point(p):_set_page(Page.OPTICS)
		elif Rect2(395,407,300,64).has_point(p):_set_page(Page.HOME)
		elif Rect2(695,409,279,61).has_point(p):_set_page(Page.NIGHT_AUDIT)
		elif Rect2(407,474,256,43).has_point(p):pulse_range_requested.emit()
		elif Rect2(692,474,279,43).has_point(p):_set_page(Page.ARCADE)
	elif page==Page.ARCADE:
		arcade.click(p)
		_refresh()
	elif page==Page.NIGHT_AUDIT:
		if Rect2(77,413,282,63).has_point(p):night_audit_requested.emit()
		elif Rect2(396,413,238,63).has_point(p):_set_page(Page.DESKTOP)
	elif page==Page.HOME:ledger.click(p)
	elif page==Page.OPTICS:
		optics.click(p)
	elif page==Page.HARBOUR:
		harbour.click(p)
	elif page==Page.TAPES:
		tape_screen.pointer(self,p)
	elif page==Page.ARCHIVE:
		if Rect2(54,183,914,239).has_point(p):
			var idx:=clampi(floori((p.x-54.)/311.),0,2)
			if archive_holding:
				var direction:=signi(idx-archive_cursor)
				for i in absi(idx-archive_cursor):archive_move(direction)
				archive_holding=false
			else:
				archive_cursor=idx
				archive_holding=true
		elif Rect2(710,472,258,54).has_point(p):
			if archive_images.size()==3 and archive_images.count(null)==0:archive_publish_requested.emit()
		elif Rect2(54,474,128,52).has_point(p):_set_page(Page.DESKTOP)
		_refresh()
	elif page == Page.ALBUM:
		if Rect2(90, 403, 204, 74).has_point(p):
			_start(0)
		elif Rect2(307, 402, 184, 72).has_point(p):
			_set_page(Page.DESKTOP)
	elif Rect2(647, 475, 260, 60).has_point(p):
		_set_page(Page.DESKTOP)
	elif connected and Rect2(647, 365, 307, 94).has_point(p):
		_advance()
	elif not connected and Rect2(647, 439, 255, 32).has_point(p):
		_start(level)
	elif Rect2(BOARD, Vector2(GRID) * CELL).has_point(p):
		_flip(Vector2i(((p - BOARD) / CELL).floor()))


func _label(value: String, x: float, y: float, pixels: int, color: Color = CREAM, face: Font = null) -> void:
	draw_string(regular if face == null else face, Vector2(x, y), value, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, color)


func _rounded(rect: Rect2, radius: float, color: Color) -> void:
	# A single flat style avoids alpha overdraw on the album's translucent card.
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(roundi(radius))
	draw_style_box(style, rect)


func _draw() -> void:
	if regular == null:
		return
	draw_set_transform(Vector2.ZERO, 0.0, size / CANVAS)
	if page==Page.NIGHT_AUDIT:
		_draw_night_audit()
	elif page==Page.ARCADE:
		arcade.draw(self)
	elif page==Page.HOME and ledger:
		ledger.draw()
	elif page == Page.PUZZLE:
		_draw_puzzle()
	elif page == Page.ALBUM:
		_draw_album()
	elif page==Page.ARCHIVE:
		_draw_archive()
	elif page==Page.TAPES:
		tape_screen.draw(self)
	elif page==Page.HARBOUR:
		harbour.draw()
	elif page==Page.OPTICS:
		optics.draw()
	else:
		_draw_desktop()
	_draw_bar()


func _draw_bar() -> void:
	draw_rect(Rect2(0, 0, CANVAS.x, 41), Color("#0d1f2e"))
	draw_circle(Vector2(27, 21), 5, MINT, true, -1, true)
	_label("栖间  /  DESK", 45, 27, 17, CREAM, bold)
	var title:String={Page.DESKTOP:"工作台",Page.ARCHIVE:"渡口档案",Page.TAPES:"声音工作台",Page.HARBOUR:"夜班渡口",Page.OPTICS:"光学工坊",Page.HOME:"住户簿",Page.NIGHT_AUDIT:"夜间校验",Page.ARCADE:"脉冲方阵"}.get(page,"余光")
	_label(title,194,27,16,MUTED)
	_label(clock_text, 940, 27, 18, CREAM, mono)


func _altitude(x: float, layer: int) -> float:
	return 232.0 + layer * 58.0 + sin(x * 0.0054 + layer * 0.91) * 54.0 + cos(x * 0.0108 - layer * 0.62) * 24.0 + sin(x * 0.021 + layer * 2.4) * 6.0


func _draw_wallpaper() -> void:
	var hour := clock_text.left(2).to_int()
	var night := hour >= 20 or hour < 6
	var dusk := hour >= 17 and hour < 20
	var morning := hour >= 6 and hour < 10
	var zenith := Color("#101f35")
	var horizon := Color("#315d5e")
	var sun_top := Color("#eee5bd")
	var sun_base := Color("#83bbb1")
	var sun_center := Vector2(728, 217)
	var radius := 129.0
	var colors := PackedColorArray([Color("#568881"), Color("#35716e"), Color("#285a5b"), Color("#1b454b"), Color("#162e3d")])
	if morning:
		horizon = Color("#928f78")
		sun_center = Vector2(661, 261)
		sun_top = Color("#f5e0ae")
		sun_base = Color("#d3af8d")
	elif dusk:
		zenith = Color("#29364e")
		horizon = Color("#a66e6b")
		sun_center = Vector2(769, 277)
		sun_top = Color("#ffdaa1")
		sun_base = Color("#e69569")
		colors = PackedColorArray([Color("#947f78"), Color("#706e74"), Color("#535969"), Color("#364958"), Color("#233746")])
	elif night:
		zenith = Color("#0b172a")
		horizon = Color("#2d4058")
		sun_center = Vector2(758, 176)
		radius = 65.0
		sun_top = Color("#e0e8d2")
		sun_base = Color("#9bb6bd")
		colors = PackedColorArray([Color("#405a6d"), Color("#31495d"), Color("#273b51"), Color("#1a3045"), Color("#122737")])
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(1024, 0), CANVAS, Vector2(0, 576)]),
		PackedColorArray([zenith, zenith.lightened(0.032), horizon, horizon.darkened(0.28)]))
	var disk := PackedVector2Array()
	var shades := PackedColorArray()
	for i in range(128):
		var vertex := sun_center + Vector2.from_angle(TAU * i / 128.0) * radius
		disk.append(vertex)
		shades.append(sun_top.lerp(sun_base, (vertex.y - sun_center.y + radius) / (2.0 * radius)))
	draw_polygon(disk, shades)
	if night:
		var craters := [Vector3(-22, -14, 9), Vector3(-5, 0, 5), Vector3(15, 24, 7), Vector3(-24, 19, 4)]
		for crater: Vector3 in craters:
			draw_circle(sun_center + Vector2(crater.x, crater.y), crater.z, Color("#4564801c"), true, -1, true)
	for i in range(120 if night else 54):
		var star := Vector2((i * 359 + 9) % 1009 + 8, (i * 137 + 17) % 310)
		if star.distance_to(sun_center) > radius + 7.0:
			draw_circle(star, 0.95 if i % 4 == 0 else 0.54, Color("#a4b9be"), true, -1, true)
	for layer in range(colors.size()):
		var ridge := PackedVector2Array([Vector2(-4, 640)])
		for x in range(-4, 1030, 4):
			ridge.append(Vector2(x, _altitude(x, layer)))
		ridge.append(Vector2(1028, 640))
		draw_colored_polygon(ridge, colors[layer])
		for i in range(10):
			var contours := PackedVector2Array()
			for x in range(-4, 1030, 6):
				contours.append(Vector2(x, _altitude(x + i * 2.5, layer) + 3 + i * 5 + i * sin(x * 0.003 + layer) * 0.85))
			draw_polyline(contours, Color(0.79, 0.92, 0.81, 0.28 - i * 0.013), 1, true)


func _draw_desktop() -> void:
	_draw_wallpaper()
	draw_polygon(PackedVector2Array([Vector2(0, 41), Vector2(590, 41), Vector2(590, 576), Vector2(0, 576)]),
		PackedColorArray([Color("#0517238f"), Color("#05172300"), Color("#05172300"), Color("#0517238f")]))
	_label("余 光", 59, 223, 79, CREAM, serif)
	_label("L U M E N", 65, 258, 24, MINT, mono)
	_label("旋转镜面，让一束光穿过房间。", 64, 305, 21)
	_rounded(Rect2(64, 335, 210, 49), 5, Color("#c9e5d2"))
	var launch_text := "打开光路"
	if level == CIRCUITS.size() - 1 and connected:
		launch_text = "查看手记"
	elif moves > 0 or level > 0:
		launch_text = "继续光路"
	elif best[2] > 0:
		launch_text = "重游光路"
	_label(launch_text, 84, 367, 20, INK, bold)
	_label("ENTER", 201, 365, 15, Color("#38615e"), mono)
	_rounded(Rect2(312,335,211,49),5,Color("#243e43"))
	_label("渡口档案",334,367,20,CREAM,bold)
	_label("F",486,365,16,MINT,mono)
	_rounded(Rect2(557,335,214,49),5,Color("#294139"))
	_label("声音工作台",577,367,20,CREAM,bold)
	_label("V",735,365,16,MINT,mono)
	_rounded(Rect2(789,335,182,49),5,Color("#574d39"))
	_label("夜班渡口",806,367,20,CREAM,bold)
	_label("N",944,365,16,Color("#e2c795"),mono)
	_rounded(Rect2(64,416,310,43),5,Color("#dedbc5"))
	_label("光学工坊",84,444,19,INK,bold)
	_label("材质与布光    O",218,443,15,Color("#42544e"),mono)
	_rounded(Rect2(407,416,256,43),5,Color("#d1d9c0"))
	_label("住户簿",426,444,19,INK,bold)
	_label("灯光记忆    H",531,443,15,Color("#42544e"),mono)
	_rounded(Rect2(692,416,279,43),3,Color("#41302d"))
	_label("夜间校验",711,444,19,CREAM,bold)
	_label("独立故事    Y",842,443,15,Color("#e9cb9d"),mono)
	_rounded(Rect2(407,474,256,43),4,Color("#263e50"))
	_label("极光校准场",425,502,19,CREAM,bold)
	_label("3D    B",574,501,15,Color("#a8c9dd"),mono)
	_rounded(Rect2(692,474,279,43),3,Color("#21443e"))
	_label("脉冲方阵",711,502,19,CREAM,bold)
	_label("复古街机    M",842,501,15,MINT,mono)
	var complete := 0
	for score in best:
		if score > 0:
			complete += 1
	_label("反射镜手记", 64, 535, 17)
	_label("%d / 3" % complete, 177, 535, 17, MINT, mono)


func _draw_night_audit() -> void:
	draw_rect(Rect2(0,41,1024,535),Color("#211f1e"))
	draw_line(Vector2(79,147),Vector2(939,145),Color("#826c58"),1.,true)
	_label("存档外的独立故事",80,123,18,Color("#ceb79a"),mono)
	_label("夜 间 校 验",77,219,53,CREAM,serif)
	_label("床头钟慢了一拍。断电以后，厨房里的水声还在。",80,275,22,CREAM)
	_label("找出停摆的床头钟、恢复应急电，再把三个回声拼成一小节。",80,318,20,Color("#d7c4a9"))
	_label("无追逐，声音线索配有文字。不修改住宅存档，Esc 随时退出。",80,357,17,Color("#ddbc92"))
	_rounded(Rect2(77,413,282,63),5,Color("#d0ad7f"))
	_label("进入夜间校验   Enter",96,452,22,INK,bold)
	_rounded(Rect2(396,413,238,63),5,Color("#433733"))
	_label("返回工作台",417,452,21,CREAM)

func _draw_archive() -> void:
	var story=preload("res://archive/ferry_story.gd")
	draw_rect(Rect2(0,41,1024,535),Color("#ddd8c5"))
	var dark:=Color("#303e36")
	var rust:=Color("#864e3e")
	_label("末班渡轮",52,116,47,dark,serif)
	_label("PRINT REGISTER   /   F7",58,155,16,rust,mono)
	for i in 3:
		var id:int=archive_order[i]
		var x:=54.+i*311
		var selected:=archive_cursor==i
		draw_rect(Rect2(x,189,288,215),Color("#f5f0df"))
		var tex:Texture2D=archive_images[id] if id<archive_images.size() else null
		if tex:
			draw_texture_rect(tex,Rect2(x+10,199,268,162),false)
		else:
			draw_rect(Rect2(x+10,199,268,162),Color("#bfbba5"))
			_label("等待暗房印样",x+67,288,19,dark)
		_label("%02d  /  %s"%[i+1,story.TITLES[id]],x+13,388,19,dark,bold)
		if selected:draw_rect(Rect2(x-2,187,292,219),rust if archive_holding else dark,false,3)
	_label("空格拿起卡片，左右换位置。也可以依次点选两张卡片。",55,449,18,dark)
	_rounded(Rect2(54,476,128,46),4,Color("#cac8b3"))
	_label("回到桌面",76,507,17,dark)
	var ready:=archive_images.size()==3 and archive_images.count(null)==0
	_rounded(Rect2(710,476,258,46),4,dark if ready else Color("#b6b5a2"))
	_label("印制展签   Enter" if ready else "需要三张暗房印样",732,507,19,CREAM if ready else dark,bold)
	if int(archive_data.get("edition",0))>0:_label("已印制第 %d 版"%archive_data.edition,211,507,17,rust)

func _draw_puzzle() -> void:
	var circuit: Dictionary = CIRCUITS[level]
	draw_rect(Rect2(Vector2.ZERO, CANVAS), Color("#112532"))
	_label("余光", 54, 105, 45, CREAM, serif)
	_label("L U M E N", 162, 100, 18, MINT, mono)
	_label("光路 %02d   /   %s" % [level + 1, circuit.title], 355, 101, 22)
	_rounded(Rect2(BOARD, Vector2(GRID) * CELL), 7, Color("#17313e"))
	for y in range(GRID.y):
		for x in range(GRID.x):
			var center := _cell_center(Vector2i(x, y))
			draw_circle(center, 1.65, Color("#65858a"))
			if x > 0 and y > 0:
				var corner := center - Vector2.ONE * CELL * 0.5
				draw_line(corner - Vector2(2, 0), corner + Vector2(2, 0), Color("#3c5962"))
				draw_line(corner - Vector2(0, 2), corner + Vector2(0, 2), Color("#3c5962"))
	for block: Vector2i in circuit.blocks:
		var center := _cell_center(block)
		_rounded(Rect2(center - Vector2(22, 22), Vector2(44, 44)), 4, Color("#304652"))
		for d in range(-12, 16, 8):
			draw_line(center + Vector2(d - 3, 11), center + Vector2(d + 3, -11), Color("#50616a"), 1, true)
	if beam.size() > 1:
		draw_polyline(beam, Color("#51b9a11a"), 13, true)
		draw_polyline(beam, Color("#63ebc347"), 7, true)
		draw_polyline(beam, Color("#91f1ca"), 2.6, true)
		var travel := phase * 1.8
		var segment := floori(travel) % (beam.size() - 1)
		var spark := beam[segment].lerp(beam[segment + 1], fmod(travel, 1.0))
		draw_circle(spark, 4, Color("#effbd3"), true, -1, true)
	for i in range(circuit.mirrors.size()):
		var center := _cell_center(circuit.mirrors[i])
		var diagonal := Vector2(17, 17 if orientations[i] == 1 else -17)
		draw_circle(center, 14, Color("#314e59"), true, -1, true)
		draw_line(center - diagonal, center + diagonal, Color("#d4e5cf"), 5.5, true)
	var source := _cell_center(circuit.source)
	draw_circle(source, 10, Color("#112f36"), true, -1, true)
	draw_circle(source, 6, Color("#9ef2cd"), true, -1, true)
	var receiver := _cell_center(circuit.receiver)
	var target_color := MINT if connected else Color("#e5ad70")
	draw_arc(receiver, 14, 0, TAU, 48, target_color, 3, true)
	draw_circle(receiver, 4, target_color, true, -1, true)
	draw_rect(Rect2(_cell_center(cursor) - Vector2(29, 29), Vector2(58, 58)), FOCUS, false, 1.7, true)
	draw_line(Vector2(621, 146), Vector2(621, 520), Color("#40616b"))
	_label("光路接通" if connected else "引光入环", 663, 197, 32, MINT if connected else CREAM, bold)
	_label("旋转白色镜面，将光束", 664, 249, 20, MUTED)
	_label("引入圆环形接收器。", 664, 279, 20, MUTED)
	_label("已旋转", 664, 338, 18, MUTED)
	_label("%02d" % moves, 749, 340, 29, CREAM, mono)
	if connected:
		_rounded(Rect2(665, 379, 270, 53), 5, Color("#c9e5d2"))
		_label("查看手记" if level == 2 else "进入下一道光路", 680, 413, 19, INK, bold)
		_label("ENTER", 870, 409, 14, Color("#38615e"), mono)
	else:
		_label("方向键  /  WASD   选格", 664, 398, 18)
		_label("空格  /  点按镜面   旋转", 664, 430, 18)
		_label("R   重新布置", 664, 463, 18, MINT)
	_label("返回桌面  ⌫", 665, 514, 18, MINT)


func _draw_album() -> void:
	_draw_wallpaper()
	_rounded(Rect2(58, 88, 517, 428), 9, Color("#0c202cf2"))
	_label("反射镜手记", 96, 160, 43, CREAM, serif)
	_label("三道光路已经接通。", 99, 201, 21, MINT)
	for i in range(CIRCUITS.size()):
		var y := 264 + i * 50
		_label("0%d   %s" % [i + 1, CIRCUITS[i].title], 100, y, 22)
		_label("最少  %d  次旋转" % best[i], 320, y, 19, MUTED)
	_rounded(Rect2(98, 415, 180, 49), 5, Color("#c9e5d2"))
	_label("重游光路", 144, 447, 20, INK, bold)
	_label("返回桌面  ⌫", 332, 448, 18, MINT)
