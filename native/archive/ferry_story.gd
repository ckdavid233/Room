extends RefCounted

const KEYS := ["gate", "crossing", "return"]
const TITLES := ["雾门", "过海", "离岸"]
const TIMES := ["05:40", "15:10", "21:08"]
const ITEMS := ["牛皮纸底片袋", "《Window Seat》唱片套", "靛蓝速写本"]
const SOURCES := ["书桌左手边，抽屉的铜把手已经磨亮了。", "唱机柜前有一张朝外摆着的唱片套。看看它背面。", "窗边小桌上那本蓝色速写本，扉页好像厚了一层。"]
const LETTERS := [
	"早班船还没到。铁门已经开了，长椅上还留着一点雾水。我以为我拍的是那扇门。",
	"坐在我前面的人一路没回头。到今天，我只记得玻璃上的雨，比海面亮一点。",
	"靠岸时我没有举相机。等缆绳落回甲板，才看见船离开以后，灯还在水里。"
]
const PRINT_HINTS := [
	"试着分开铁栅的黑和雾里的船。让雾保留灰度，别把整片天空洗成纸白。",
	"玻璃上的雨点应该清楚，人物的肩膀仍要有衣褶。可以先用中等反差做试条。",
	"只留几扇船窗发亮。顺着缆绳看过去，暗处还应能辨认绳股。"
]
const REF_TIME := [7.0, 11.0, 17.0]
const REF_GRADE := [2.0, 3.0, 3.5]
const FOCUS := [34.0, 62.0, 78.0]
const CUSTOM := 3

static func defaults() -> Dictionary:
	return {"found":[], "prints":{}, "order":[0,1,2], "drawer":false,
		"draft":{}, "edition":0, "sheet":"", "edition_sound":"", "edition_title":"", "custom_file":"", "chosen_file":"", "custom_print":{}}

static func normalize(raw:Dictionary) -> Dictionary:
	var clean:=defaults()
	for k in clean:
		if raw.has(k) and typeof(raw[k])==typeof(clean[k]):
			clean[k]=raw[k].duplicate(true) if raw[k] is Array or raw[k] is Dictionary else raw[k]
	var found:Array=[]
	for val in clean.found:
		if val is int and val>=0 and val<3 and not val in found:found.append(val)
	clean.found=found
	if clean.order.size()!=3 or not (0 in clean.order and 1 in clean.order and 2 in clean.order):
		clean.order=[0,1,2]
	var prints:Dictionary={}
	for id in found:
		var recipe:Variant=clean.prints.get(str(id))
		if recipe is Dictionary and valid_print(recipe):
			prints[str(id)]=recipe
	clean.prints=prints
	if not valid_print(clean.custom_print):clean.custom_print={}
	if clean.custom_file!=str(clean.custom_file).get_file():clean.custom_file=""
	if clean.chosen_file!=str(clean.chosen_file).get_file():clean.chosen_file=""
	if clean.sheet!=str(clean.sheet).get_file():clean.sheet=""
	if clean.edition_sound!=str(clean.edition_sound).get_file() or not str(clean.edition_sound).ends_with(".wav"):clean.edition_sound=""
	clean.edition=maxi(0,int(clean.edition))
	var d:Dictionary=clean.draft
	if not d.is_empty():
		var id:int=clampi(int(d.get("slot",0)),0,3)
		if (id==CUSTOM and clean.custom_file!="") or id in found:
			var draft:=new_draft(id)
			draft.seconds=clampf(float(d.get("seconds",10)),3,28)
			draft.grade=clampf(float(d.get("grade",2.5)),1,5)
			draft.focus=clampf(float(d.get("focus",50)),0,100)
			draft.bath=clampf(float(d.get("bath",0)),0,1.5)
			draft.tested=bool(d.get("tested",false))
			draft.stage=clampi(int(d.get("stage",0)),0,2)
			draft.strokes=valid_strokes(d.get("strokes",[]))
			clean.draft=draft
		else:clean.draft={}
	return clean

static func valid_print(recipe:Dictionary) -> bool:
	var file:Variant=recipe.get("file","")
	return file is String and not file.is_empty() and file==file.get_file() and file.ends_with(".jpg") and recipe.has("seconds") and recipe.has("grade") and recipe.has("focus") and recipe.has("bath")

static func new_draft(id:int) -> Dictionary:
	return {"slot":id,"seconds":10.0,"grade":2.5,"focus":50.0,"bath":0.0,"stage":0,"tested":false,"strokes":[]}

static func valid_strokes(value:Variant) -> Array:
	var clean:Array=[]
	if value is Array:
		for entry in value:
			if entry is Vector4 and entry.is_finite() and clean.size()<12:
				clean.append(Vector4(clampf(entry.x,0,1),clampf(entry.y,0,1),clampf(entry.z,.035,.28),clampf(entry.w,-.90,.90)))
	return clean

static func reference_settings(id:int) -> Vector3:
	if id==CUSTOM:return Vector3(10,2.5,50)
	return Vector3(REF_TIME[id], REF_GRADE[id], FOCUS[id])

static func wording(d:Dictionary) -> String:
	var ref:=reference_settings(d.slot)
	var focus:float=absf(d.focus-ref.z)
	var density:=log(float(d.seconds)/ref.x)/log(2.0)+(float(d.bath)-1.0)*.58
	var focus_note:="颗粒清楚" if focus<7 else ("边缘偏软" if focus<16 else "焦点偏离")
	var density_note:="阶调均衡" if absf(density)<.32 else ("暗部偏重" if density>0 else "纸白偏多")
	var contrast:float=d.grade-ref.y
	var contrast_note:="层次舒展" if absf(contrast)<.8 else ("反差较硬" if contrast>0 else "反差柔和")
	return "%s  ·  %s  ·  %s"%[focus_note,density_note,contrast_note]
