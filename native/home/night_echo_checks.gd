extends RefCounted
const Audit=preload("res://home/night_audit.gd")

func tap(t,code:Key) -> void:
	var e:=InputEventKey.new()
	e.physical_keycode=code
	e.pressed=true
	Input.parse_input_event(e)
	await t.settle(2)
	e=e.duplicate()
	e.pressed=false
	Input.parse_input_event(e)
	await t.settle(2)

func aim(t,audit,at:Vector3,target:Vector3) -> void:
	audit.player.position=at
	audit.player.velocity=Vector3.ZERO
	audit.camera.look_at(target)
	audit.yaw=audit.camera.rotation.y
	audit.pitch=audit.camera.rotation.x
	await audit.get_tree().physics_frame
	await t.settle(3)

func shot(t,name_:String) -> void:
	if DisplayServer.get_name()!="headless":await t.shot(name_)

func peak(capture:AudioEffectCapture) -> float:
	var out:=0.
	for f in capture.get_buffer(capture.get_frames_available()):
		out=maxf(out,maxf(absf(f.x),absf(f.y)))
	return out

func run(t,room) -> void:
	await t.face(Vector3(1.65,.01,-1.12),Vector3(1.75,1.17,-2.47))
	await tap(t,KEY_E)
	t.check(room.mode=="computer","normal desk E enters the physical computer")
	if room.mode!="computer":return
	await tap(t,KEY_Y)
	t.check(room.terminal.page==room.terminal.Page.NIGHT_AUDIT and not room.night_audit.active,"Y opens an opt-in briefing, not the mode")
	var normal_pose:Transform3D=room.player.transform
	var normal_state:String=var_to_str(room.s)
	var normal_process:Node.ProcessMode=room.process_mode
	var normal_circuits:Dictionary=room.home.d.circuits.duplicate(true)
	var main_view:Viewport=room.get_viewport()
	var day_render:bool=main_view.disable_3d
	var ambient_started:bool=room.ambient.playing and not room.ambient.stream_paused
	var mix:AudioEffectCapture
	var mix_idx:=AudioServer.get_bus_effect_count(0)
	if OS.get_cmdline_user_args().has("--night-mix-check") and room.s.sound:
		mix=AudioEffectCapture.new()
		AudioServer.add_bus_effect(0,mix)
	await tap(t,KEY_ENTER)
	var audit=room.night_audit
	t.check(room.mode=="night_audit" and audit.active,"Enter launches the computer's separate night apartment")
	if not audit.active:
		if mix:AudioServer.remove_bus_effect(0,mix_idx)
		return
	await t.settle(10)
	t.check(audit.view.world_3d!=room.get_world_3d() and main_view.disable_3d and room.process_mode==Node.PROCESS_MODE_DISABLED,"private world and frozen residential room")
	t.check(audit.geometry.size()>100 and audit.player.get_world_3d()==audit.view.world_3d,"night traverses the real layout with private collision")
	t.check(audit.sample("room_tone")!=null and audit.sample("resolved")!=null and audit.note_files.all(func(n):return n!=null),"all five original isolated audio streams load")
	t.check((not room.s.sound or audit.music.playing) and (not ambient_started or room.ambient.stream_paused),"night bed replaces day ambient without stacking sources")
	if mix:
		await room.get_tree().create_timer(.32).timeout
		var audible:=peak(mix)
		print("Night mix open peak ",audible)
		t.check(audible>.002 and audible<.55,"actual night output has a soft bed and wide peak headroom")
	await shot(t,"life-night-entry")
	await tap(t,KEY_F)
	t.check(not audit.lamp.visible,"flashlight turns off without charge or danger")
	await tap(t,KEY_F)
	t.check(audit.lamp.visible,"flashlight turns back on")
	var stands:=[Vector3(.37,.033,-1.14),Vector3(5.61,.033,-4.14),Vector3(7.66,.033,1.67)]
	await aim(t,audit,stands[0],Audit.TONE_AT[0])
	t.check(audit.pick_target()==Audit.CLOCK,"bedside clock is reachable in first person")
	await tap(t,KEY_E)
	t.check(audit.stage==Audit.BOWL,"clock points to a real next location")
	await aim(t,audit,Vector3(2.68,.035,-1.18),Vector3(4.15,1.0,-1.18))
	audit.focus_paused=true
	for i in 65:
		audit.advance_movement(Vector3(0.,0.,-1.),1./60.)
		await room.get_tree().physics_frame
	audit.focus_paused=false
	t.check(audit.player.position.x>3.55,"the actual copied doorway remains traversable")
	await aim(t,audit,stands[1],Audit.TONE_AT[1])
	await tap(t,KEY_E)
	t.check(audit.stage==Audit.POWER and not audit.restored,"kitchen outlet triggers power loss, not a chase")
	await room.get_tree().create_timer(.74).timeout
	t.check(audit.room_lights[0].light_energy<.22 and audit.emergency.light_energy<.01,"outage actually dims the scene without flashing")
	var side:=Vector3(4.32,.033,-1.65)
	await aim(t,audit,side,Audit.PANEL+Vector3(.06,.225,0.))
	t.check(audit.pick_target()==-1,"floating caption is not falsely clickable")
	await tap(t,KEY_E)
	t.check(audit.stage==Audit.POWER,"E on the caption cannot turn the switch")
	await aim(t,audit,side,audit.breaker_handle.position)
	t.check(audit.pick_target()==Audit.POWER and audit.breaker_handle.position==Audit.BREAKER_OFF,"physical amber handle and interaction share the exact anchor")
	await shot(t,"life-night-power-off")
	await tap(t,KEY_E)
	await room.get_tree().create_timer(.65).timeout
	t.check(audit.stage==Audit.LISTEN and audit.restored and audit.breaker_handle.position==Audit.BREAKER_ON and audit.emergency.light_energy>.30,"real E raises the visible plate and restores local amber power")
	t.check(audit.wall_imprint.visible and audit.imprint_ink.albedo_color.a>.23,"light quietly reveals a static trace on the wall")
	await shot(t,"life-night-breaker")
	var entered_before:Transform3D=audit.player.transform
	await room.get_tree().create_timer(.50).timeout
	t.check(audit.player.position.distance_to(entered_before.origin)<.05 and audit.stage==Audit.LISTEN,"standing under the light causes no pursuit or reset")
	if mix:mix.clear_buffer()
	for i in [2,0,1]:
		await aim(t,audit,stands[i],Audit.TONE_AT[i])
		t.check(audit.pick_target()==Audit.HEAR_BASE+i,"first-person ray resolves note station "+str(i))
		await tap(t,KEY_E)
		t.check(audit.tone_notes.has(i) and Audit.TONE_NAME[i] in audit.report.text and audit.cue.stream==audit.note_files[i],"matching note and reading go into the journal "+str(i))
		if mix and i==2:
			await room.get_tree().create_timer(.40).timeout
			var audible:=peak(mix)
			print("Night mix cue with bed peak ",audible)
			t.check(audit.cue.playing and audit.music.playing and audible>.006 and audible<.65,"rendered positional note mixes with the sustained bed without clipping")
	t.check(audit.stage==Audit.RECORD and audit.note_panel.visible and audit.note_panel.text.count("\n")==3,"three accessible captions and the recorder are unlocked together")
	await tap(t,KEY_R)
	t.check(not audit.note_panel.visible,"R can tuck away the accessible note list")
	await tap(t,KEY_R)
	t.check(audit.note_panel.visible and audit.note_panel.text.contains(audit.note_text(0)) and audit.note_panel.text.contains(audit.note_text(1)),"R recalls both relational clues without audio")
	var console_pose:=Vector3(7.57,.033,1.65)
	await aim(t,audit,console_pose,audit.tone_dials[0].position)
	t.check(audit.pick_target()==Audit.KEY_BASE,"first-person ray reaches the low key, not neighboring buttons")
	await tap(t,KEY_E)
	t.check(audit.entered==[0],"real E adds a single note")
	await tap(t,KEY_Q)
	t.check(audit.entered.is_empty(),"Q frees the draft without losing discovered clues")
	for j in 3:
		await aim(t,audit,console_pose,audit.tone_dials[0].position)
		await tap(t,KEY_E)
	t.check(audit.stage==Audit.RECORD and audit.entered.is_empty() and audit.tone_notes.size()==3,"wrong phrase has no penalty and can be retried")
	await shot(t,"life-night-recorder")
	for i:int in audit.answer:
		await aim(t,audit,console_pose,audit.tone_dials[i].position)
		t.check(audit.pick_target()==Audit.KEY_BASE+i,"physical recorder key is individually reachable "+str(i))
		await tap(t,KEY_E)
	t.check(audit.stage==Audit.RETURN and not audit.exit_ready and "我到家了" in audit.report.text,"correct phrase creates a calm ending with textual closure")
	await room.get_tree().create_timer(3.3).timeout
	await aim(t,audit,Vector3(1.62,.033,-.95),Audit.DESK)
	t.check(audit.exit_ready and audit.pick_target()==Audit.RETURN,"real computer becomes the closing target")
	await shot(t,"life-night-ending")
	var first_answer:Array=audit.answer.duplicate()
	var ending_source:AudioStreamPlayer=audit.music
	t.check(not room.s.sound or (ending_source.playing and ending_source.stream==audit.sample("resolved")),"ending melody replaces the unresolved bed")
	await tap(t,KEY_E)
	t.check(not audit.active and room.mode=="computer" and main_view.disable_3d==day_render and room.process_mode==normal_process,"finishing restores ordinary rendering and input")
	t.check(room.player.transform==normal_pose and room.home.d.circuits==normal_circuits and var_to_str(room.s)==normal_state,"pose, day lights, cloth and all residential save state remain unchanged")
	t.check((not is_instance_valid(ending_source) or not ending_source.playing) and (not ambient_started or (room.ambient.playing and not room.ambient.stream_paused)),"night music stops on exit and previous ambient resumes")
	if audit.active:audit.close()
	await tap(t,KEY_ENTER)
	t.check(audit.active and audit.answer!=first_answer and audit.tone_notes.is_empty(),"replay starts fresh with a different three-note phrase")
	audit._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	t.check(audit.focus_paused,"loss of focus leaves it idle and releases capture")
	await tap(t,KEY_ESCAPE)
	t.check(not audit.active and room.mode=="computer","Escape still exits immediately from the focus pause")
	if mix:AudioServer.remove_bus_effect(0,mix_idx)
