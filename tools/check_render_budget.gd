extends SceneTree
const Budget = preload("res://render_budget.gd")
const State = preload("res://world_state.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var b = Budget.new()
	b.port=root
	b.viewport_scale=.90
	for i in 150:
		b.select_scale(1./60.,0.,true,1.)
	var ok:bool=is_equal_approx(b.viewport_scale,.90)
	for i in 54:
		b.select_scale(1./60.,22.,true,1.)
	for i in 5:
		b.select_scale(1./60.,58.,true,1.)
	ok=ok and is_equal_approx(b.viewport_scale,.90)
	for i in 115:
		b.select_scale(1./60.,48.,true,1.)
	ok=ok and b.viewport_scale<.89
	for i in 240:
		b.select_scale(1./60.,48.,true,1.)
	ok=ok and is_equal_approx(b.viewport_scale,.65)
	for i in 60:
		b.select_scale(1./60.,10.,true,1.)
	ok=ok and is_equal_approx(b.viewport_scale,.65)
	for i in 285:
		b.select_scale(1./60.,10.,true,1.)
	ok=ok and b.viewport_scale>.66
	ok=ok and is_equal_approx(Budget.qa_fixed_scale(PackedStringArray(["--qa","--fixed-scale=0.65"])),.65)
	ok=ok and is_zero_approx(Budget.qa_fixed_scale(PackedStringArray(["--fixed-scale=0.65"])))
	ok=ok and is_zero_approx(Budget.qa_fixed_scale(PackedStringArray(["--qa","--fixed-scale=bogus"])))
	b.free()
	b=Budget.new()
	b.port=root
	b.tier=0
	for i in 270:
		b.select_scale(1./60.,9.,false,1.)
	ok=ok and is_equal_approx(b.viewport_scale,1.)
	for i in 600:
		b.select_scale(1./60.,38.,false,1.)
	ok=ok and is_equal_approx(b.viewport_scale,.68)
	var state=State.new()
	ok=ok and int(state.data.quality)==0
	b.free()
	print("RENDER BUDGET CPU CHECK ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)
