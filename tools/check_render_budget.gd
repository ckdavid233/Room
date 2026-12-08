extends SceneTree
const Budget = preload("res://render_budget.gd")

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
	for i in 90:
		b.select_scale(1./60.,48.,true,1.)
	ok=ok and b.viewport_scale<.89
	for i in 240:
		b.select_scale(1./60.,48.,true,1.)
	ok=ok and is_equal_approx(b.viewport_scale,.65)
	for i in 60:
		b.select_scale(1./60.,10.,true,1.)
	ok=ok and is_equal_approx(b.viewport_scale,.65)
	for i in 210:
		b.select_scale(1./60.,10.,true,1.)
	ok=ok and b.viewport_scale>.66
	ok=ok and is_equal_approx(Budget.qa_fixed_scale(PackedStringArray(["--qa","--fixed-scale=0.65"])),.65)
	ok=ok and is_zero_approx(Budget.qa_fixed_scale(PackedStringArray(["--fixed-scale=0.65"])))
	ok=ok and is_zero_approx(Budget.qa_fixed_scale(PackedStringArray(["--qa","--fixed-scale=bogus"])))
	b.free()
	print("RENDER BUDGET CPU CHECK ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)
