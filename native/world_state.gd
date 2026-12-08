extends RefCounted

var root_dir := "user://"
var photo_dir := "user://photos"
var save_path := "user://room.cfg"
const TIMES := ["07:12", "15:46", "18:24", "21:08"]
const HOURS := ["晨光", "午后", "日落", "入夜"]
const ENGLISH := ["MORNING LIGHT", "LATE AFTERNOON", "GOLDEN HOUR", "NIGHTFALL"]
const TITLES := ["被角的晨光", "半掩的午后", "日落放映室", "留一盏夜灯"]
const HINTS := ["清晨铺好床，让枕边进入画面。", "午后放下百叶，拍下窗边的光。", "日落时分，把书桌的屏幕收入镜头。", "夜里打开床头灯，拍下那一抹暖光。"]

var data := {
	"hour": 1, "day": 1, "made": false, "lamp": false, "blinds": false,
	"chair": false, "vinyl": false, "quality": 0, "sound": true, "sensitivity": 1,
	"stamps": [], "prints": {}, "props": {}, "pose": [], "terminal_solved": false, "archive": {}, "cloth":[], "linen_alignment":0,
	"weather":0,"forecast":0,"vent":false,"record_side":0,"hand":true,"temporal":true,"head_motion":2,"mirror_detail":1,"water_splash":true,"rocketbox_avatar":false,"shade":{},"silver":{},"bird":{},
	"recorder":false,"takes":[],"score_file":"","tea":{},"camera_profile":{},"shots":{},"harbour":{},"drapes":[0.,0.],"deck":{},"optics":{},"post":{},"task_light":{},"chronometer":{},"boatyard":{},"home":{},"ritual":{}
}
var config := ConfigFile.new()

func restore() -> void:
	if OS.get_cmdline_user_args().has("--qa"):
		root_dir = OS.get_environment("AFTERLIGHT_QA_DIR")
		if root_dir == "":
			root_dir = OS.get_cache_dir().path_join("afterlight-qa")
		root_dir = root_dir.path_join("progress")
		DirAccess.make_dir_recursive_absolute(root_dir)
		photo_dir = root_dir.path_join("photos")
		save_path = root_dir.path_join("room.cfg")
	var result := config.load(save_path)
	if result != OK:
		result = config.load(save_path + ".bak")
	if result == OK:
		for key in data.keys():
			var value = config.get_value("room", key, data[key])
			if typeof(value) == typeof(data[key]):
				data[key] = value
	data.linen_alignment = 0 if data.made else clampi(data.linen_alignment, 0, 2)
	data.hour = clampi(data.hour, 0, 3)
	data.quality = clampi(data.quality, 0, 3)
	data.head_motion = clampi(int(data.head_motion), 0, 2)
	data.mirror_detail = clampi(int(data.mirror_detail), 0, 2)
	data.weather=clampi(data.weather,0,1)
	data.forecast=clampi(data.forecast,0,2)
	data.record_side=clampi(data.record_side,0,1)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(photo_dir))

func store() -> bool:
	for key in data:
		config.set_value("room", key, data[key])
	if config.save(save_path + ".new") != OK:
		return false
	var dir := DirAccess.open(root_dir)
	if dir.file_exists("room.cfg"):
		if dir.file_exists("room.cfg.bak"):
			dir.remove("room.cfg.bak")
		if dir.rename("room.cfg","room.cfg.bak") != OK:
			return false
	return dir.rename("room.cfg.new","room.cfg") == OK

func photo_files() -> PackedStringArray:
	var found := DirAccess.get_files_at(photo_dir)
	var images := PackedStringArray()
	for file in found:
		if file.ends_with(".jpg"):
			images.append(file)
	images.sort()
	images.reverse()
	return images

