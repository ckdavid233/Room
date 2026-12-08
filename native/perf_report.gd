extends Node
## Player-initiated, local only. A short real-frame trace without overhead while idle.
const SECONDS:=12.
const MAX_FRAMES:=7200
var room
var active:=false
var started:=0
var last:=0
var frames:=PackedFloat32Array()
var gpu:=PackedFloat32Array()
var cpu:=PackedFloat32Array()
var config_counts:Dictionary={}
var saves:=PackedFloat32Array()
var display_size:=Vector2i.ZERO
var tapped:=RID()

func setup(game) -> void:
	room=game
	process_mode=Node.PROCESS_MODE_ALWAYS
	set_process(false)

func request() -> void:
	if active:return
	if room.mode not in ["play","photo","night_audit"]:
		room.hud.tell("回到游戏后按 Shift + F3 记录卡顿。")
		return
	frames.clear();gpu.clear();cpu.clear();saves.clear();config_counts.clear()
	display_size=room.get_window().size
	tapped=RID()
	started=Time.get_ticks_usec()
	last=started
	active=true
	set_process(true)
	if room.mode!="night_audit":room.hud.tell("记录接下来 12 秒的帧时间，请按平常方式走动。")

func note_save(ms:float) -> void:
	if active:saves.append(ms)

func _process(_dt:float) -> void:
	var now:=Time.get_ticks_usec()
	var next:=float(now-last)*.001
	last=now
	if room.mode in ["play","photo","night_audit"] and next>0.:
		frames.append(next)
		var view:Viewport=room.night_audit.view if room.mode=="night_audit" and room.night_audit.active else room.get_viewport()
		var tag:RID=view.get_viewport_rid()
		if tag!=tapped:
			tapped=tag
			RenderingServer.viewport_set_measure_render_time(tag,true)
		var g:=RenderingServer.viewport_get_measured_render_time_gpu(tag)
		var c:=RenderingServer.viewport_get_measured_render_time_cpu(tag)
		if g>0. and is_finite(g):gpu.append(g)
		if c>0. and is_finite(c):cpu.append(c)
		var label:="%s / %s / %.2f"%[room.mode,"夜间独立视口" if room.mode=="night_audit" else room.render_label(),view.scaling_3d_scale]
		config_counts[label]=int(config_counts.get(label,0))+1
	if float(now-started)*.000001>=SECONDS or frames.size()>=MAX_FRAMES:finish()

static func describe(data:PackedFloat32Array) -> String:
	if data.is_empty():return "无有效样本"
	var sorted:=data.duplicate()
	sorted.sort()
	var n:=sorted.size()
	return "%d 样本 · P50 %.1f ms · P95 %.1f ms · 最慢 %.1f ms"%[n,sorted[floori(float(n-1)*.5)],sorted[floori(float(n-1)*.95)],sorted[n-1]]

func finish() -> void:
	active=false
	set_process(false)
	if frames.size()<12:
		room.hud.tell("有效帧太少，没有保存。游玩时可再按 Shift + F3。")
		return
	var stamp:=Time.get_datetime_string_from_system(true).replace(":","-").replace("T","_")
	var file_name:="帧时间-"+stamp+".txt"
	var dest:String=room.state.root_dir.path_join(file_name)
	var file:=FileAccess.open(dest,FileAccess.WRITE)
	if not file:
		room.hud.tell("没能保存卡顿报告，请检查存储空间。")
		return
	file.store_line("栖间 · 本地帧时间报告（UTC "+stamp+"）")
	file.store_line("版本："+str(ProjectSettings.get_setting("application/config/version","1.8.0")))
	file.store_line("显卡："+RenderingServer.get_video_adapter_name())
	file.store_line("CPU："+OS.get_processor_name())
	file.store_line("窗口：%d × %d"%[display_size.x,display_size.y])
	file.store_line("呈现帧间隔："+describe(frames))
	file.store_line("主视口 GPU："+describe(gpu))
	file.store_line("主视口渲染 CPU："+describe(cpu))
	file.store_line("区间内写盘："+describe(saves))
	file.store_line("超过 33.3 / 50 ms 的帧：%d / %d"%[count_slow(33.3),count_slow(50.)])
	file.store_line("场景 / 渲染档 / 内部分辨率比例（帧数）：")
	for label:String in config_counts:
		file.store_line("%s：%d"%[label,int(config_counts[label])])
	file.store_line("帧间隔包含渲染、程序逻辑与显示等待；主视口计时不等于整帧总耗时。报告不包含存档内容，也不会自动上传。")
	file.close()
	print("AFTERLIGHT PERF REPORT ",file_name)
	room.hud.tell("卡顿报告已保存在存档目录："+file_name)

func count_slow(threshold:float) -> int:
	var count:=0
	for f:float in frames:
		if f>threshold:count+=1
	return count
