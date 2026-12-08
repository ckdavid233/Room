extends RefCounted
## A voluntary notebook page, completed by existing activities, never by clicks.
const ORDER := ["meal","drink","wash"]
const TITLES := {"meal":"做一份早餐","drink":"泡茶或手冲咖啡","wash":"洗好餐盘"}

static func snapshot(home:Dictionary,coffee:Dictionary,tea:Dictionary) -> Dictionary:
	return {
		"meal":clampi(int(home.get("meals",0)),0,1000000),
		"coffee":clampi(int(coffee.get("cups",0)),0,1000000),
		"tea":clampi(int(tea.get("logged",-1)),-1,1000000),
		"stage":str(home.get("stage","empty")),
		"tap":bool(home.get("tap",false))
	}

static func valid_count(value:Variant,fallback:int) -> int:
	if value is int:return clampi(value,-1,1000000)
	return fallback

static func safe_snapshot(value:Variant) -> Dictionary:
	var raw:Dictionary=value if value is Dictionary else {}
	var stage:Variant=raw.get("stage","empty")
	return {
		"meal":valid_count(raw.get("meal"),0),
		"coffee":valid_count(raw.get("coffee"),0),
		"tea":valid_count(raw.get("tea"),-1),
		"stage":stage if stage is String and stage in ["empty","raw","prepped","frying","served","dish","sink"] else "empty",
		"tap":raw.get("tap",false)==true
	}

static func safe_entries(value:Variant) -> Dictionary:
	var ok:Dictionary={}
	if not value is Dictionary:return ok
	for key in ORDER:
		var entry:Variant=value.get(key)
		if entry is String and entry in ["吃了煎蛋","尝了窗边茶","喝了手冲咖啡","洗净餐盘并归位"]:
			ok[key]=entry
	return ok

static func restore(raw:Dictionary) -> Dictionary:
	var last:Dictionary=raw.get("last",{}) if raw.get("last",{}) is Dictionary else {}
	var entries:=safe_entries(raw.get("done",{}))
	return {
		"active":raw.get("active",false)==true and entries.size()<ORDER.size(),
		"started":maxi(1,valid_count(raw.get("started"),1)),
		"anchor":safe_snapshot(raw.get("anchor",{})),
		"previous":safe_snapshot(raw.get("previous",{})),
		"done":entries,
		"last":{"day":maxi(0,valid_count(last.get("day"),0)),"entries":safe_entries(last.get("entries",{}))}
	}

static func begin(page:Dictionary,now:Dictionary,day:int) -> bool:
	if page.active:return false
	page.active=true
	page.started=day
	page.anchor=now.duplicate()
	page.previous=now.duplicate()
	page.done={}
	return true

static func observe(page:Dictionary,now:Dictionary,day:int) -> PackedStringArray:
	var new_entries:=PackedStringArray()
	if not page.active:return new_entries
	var done:Dictionary=page.done
	var anchor:Dictionary=page.anchor
	var previous:Dictionary=page.previous
	if not done.has("meal") and int(now.meal)>int(anchor.meal):
		done.meal="吃了煎蛋"
		new_entries.append(done.meal)
	if not done.has("drink"):
		if int(now.tea)>int(anchor.tea):
			done.drink="尝了窗边茶"
			new_entries.append(done.drink)
		elif int(now.coffee)>int(anchor.coffee):
			done.drink="喝了手冲咖啡"
			new_entries.append(done.drink)
	if not done.has("wash") and previous.stage=="sink" and previous.tap and now.stage=="empty" and not now.tap:
		done.wash="洗净餐盘并归位"
		new_entries.append(done.wash)
	page.previous=now
	if done.size()==ORDER.size():
		page.active=false
		page.last={"day":day,"entries":done.duplicate()}
	return new_entries
