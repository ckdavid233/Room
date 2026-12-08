extends RefCounted
## An exported build identifies its Git commit; editor sessions do not claim one.
const METADATA:="res://build_revision.json"

static func label() -> String:
	var release:=str(ProjectSettings.get_setting("application/config/version",""))
	if not FileAccess.file_exists(METADATA):
		return release+"  ·  源码运行"
	var parsed:Variant=JSON.parse_string(FileAccess.get_file_as_string(METADATA))
	if not parsed is Dictionary:
		return release+"  ·  构建未知"
	var short_id:=str(parsed.get("short",""))
	if short_id.length()!=10:
		return release+"  ·  未记录提交"
	return release+"  ·  "+short_id+(" + 本地修改" if parsed.get("dirty",true) else "")
