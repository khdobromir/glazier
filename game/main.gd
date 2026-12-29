extends Node3D
## Device/UI orchestration only. The session owns game state; view and audio are consumers.
var world: Dictionary
var session: GlazierSession
var view: GlazierView
var audio: GlazierAudio
var ui: GlazierUI
var settings: Dictionary = {
	"music":0.72,"effects":0.75,"ambience":0.65,"quality":1,"fullscreen":false,
	"shake":0.4,"flashes":0.6,"vsync":true,"ui_scale":1.0,"bindings":{}
}
var loaded: Dictionary = {}
var mode := "menu"
var effects: Array = []
var mouse_aim := true
var last_room := ""
var step_timer := 0.0
var focused := true
var release_ticks := 0
var quitting := false

const ACTIONS := ["move_left","move_right","jump","drop","attack","fire","recall","pulse","dash",
	"interact","map","pause","transfer","release","look_up","look_down","cycle_slot"]

func _ready() -> void:
	var manifest := FileAccess.get_file_as_string("res://design/world.json")
	var parsed: Variant = JSON.parse_string(manifest)
	if not parsed is Dictionary:
		push_error("Missing or invalid world manifest")
		get_tree().quit(2)
		return
	world = parsed
	if not "--benchmark" in OS.get_cmdline_user_args(): _load_settings()
	_install_controls()
	view = GlazierView.new()
	add_child(view)
	view.setup(world)
	view.set_quality(int(settings.quality))
	audio = GlazierAudio.new()
	add_child(audio)
	audio.set_volumes(float(settings.music),float(settings.effects),float(settings.ambience))
	ui = GlazierUI.new()
	add_child(ui)
	ui.action.connect(_action)
	ui.cue.connect(func(kind:String):audio.event(kind,0.0,0.0))
	ui.set_settings(settings)
	session = GlazierSession.new()
	var args:=OS.get_cmdline_user_args()
	if "--benchmark" in args:
		mode="benchmark"
		var bench_script:=load("res://game/benchmark.gd")
		if bench_script==null:
			push_error("Missing benchmark module"); get_tree().quit(2); return
		session.setup(world,bench_script.temporary_save_path())
		var benchmark:Node=bench_script.new()
		add_child(benchmark); benchmark.setup(session,view,audio,ui); benchmark.start(args)
		return
	session.setup(world,"user://body-of-glass.save")
	loaded=session.load_available()
	ui.show_menu(loaded.get("status","") in ["ok","recovered"])
	var start_room: Dictionary = {}
	for r: Dictionary in world.rooms:
		if r.id == world.start: start_room=r; break
	if not start_room.is_empty(): view.enter_room(start_room)
	_apply_settings(false)
	audio.intro()
	get_tree().set_auto_accept_quit(false)

func _key(action: String, key: Key) -> void:
	var e := InputEventKey.new()
	e.physical_keycode=key
	InputMap.action_add_event(action,e)

func _mouse(action: String, button: MouseButton) -> void:
	var e := InputEventMouseButton.new()
	e.button_index=button
	InputMap.action_add_event(action,e)

func _button(action:String, button:JoyButton) -> void:
	var e:=InputEventJoypadButton.new()
	e.button_index=button
	InputMap.action_add_event(action,e)

func _axis(action:String, axis:JoyAxis, strength:float) -> void:
	var e:=InputEventJoypadMotion.new()
	e.axis=axis
	e.axis_value=strength
	InputMap.action_add_event(action,e)

func _install_controls() -> void:
	for a: String in ACTIONS:
		if not InputMap.has_action(a): InputMap.add_action(a,0.2)
		InputMap.action_erase_events(a)
	_key("move_left",KEY_A); _key("move_right",KEY_D); _key("jump",KEY_SPACE); _key("drop",KEY_S)
	_mouse("attack",MOUSE_BUTTON_LEFT); _mouse("fire",MOUSE_BUTTON_RIGHT)
	_key("recall",KEY_E); _key("pulse",KEY_Q); _key("dash",KEY_SHIFT); _key("interact",KEY_F)
	_key("map",KEY_TAB); _key("pause",KEY_ESCAPE); _key("transfer",KEY_G); _key("release",KEY_R)
	_key("look_up",KEY_W); _key("look_down",KEY_DOWN)
	_axis("move_left",JOY_AXIS_LEFT_X,-1); _axis("move_right",JOY_AXIS_LEFT_X,1)
	_button("move_left",JOY_BUTTON_DPAD_LEFT); _button("move_right",JOY_BUTTON_DPAD_RIGHT)
	_button("jump",JOY_BUTTON_A); _button("attack",JOY_BUTTON_X); _button("fire",JOY_BUTTON_RIGHT_SHOULDER)
	_button("recall",JOY_BUTTON_LEFT_SHOULDER); _button("pulse",JOY_BUTTON_B)
	_axis("dash",JOY_AXIS_TRIGGER_RIGHT,1); _button("interact",JOY_BUTTON_Y)
	_button("map",JOY_BUTTON_BACK); _button("pause",JOY_BUTTON_START)
	_axis("transfer",JOY_AXIS_TRIGGER_LEFT,1); _button("release",JOY_BUTTON_RIGHT_STICK)
	_button("look_up",JOY_BUTTON_DPAD_UP); _button("drop",JOY_BUTTON_DPAD_DOWN)
	_button("cycle_slot",JOY_BUTTON_LEFT_STICK)
	for a: String in settings.get("bindings",{}):
		for binding: Dictionary in settings.bindings[a]: _set_binding(a,binding)

func _set_binding(a:String,b:Dictionary) -> void:
	if not InputMap.has_action(a): return
	var device:=String(b.get("device",""))
	for old:InputEvent in InputMap.action_get_events(a):
		if (device in ["keyboard","mouse"] and (old is InputEventKey or old is InputEventMouseButton)) or (device.begins_with("gamepad") and (old is InputEventJoypadButton or old is InputEventJoypadMotion)):
			InputMap.action_erase_event(a,old)
	if device=="keyboard":
		_key(a,int(b.get("physical_keycode",KEY_NONE)) as Key)
	elif device=="mouse":
		_mouse(a,int(b.get("button_index",1)) as MouseButton)
	elif device=="gamepad_button":
		_button(a,int(b.get("button_index",JOY_BUTTON_INVALID)) as JoyButton)
	elif device=="gamepad_axis":
		_axis(a,int(b.get("axis",0)) as JoyAxis,float(b.get("axis_value",1)))

func _load_settings() -> void:
	var c:=ConfigFile.new()
	if c.load("user://settings.cfg")==OK:
		for key:String in settings:
			settings[key]=c.get_value("game",key,settings[key])
	settings.music=clampf(float(settings.music),0,1)
	settings.effects=clampf(float(settings.effects),0,1)
	settings.ambience=clampf(float(settings.ambience),0,1)
	settings.quality=clampi(int(settings.quality),0,2)

func _apply_settings(write:bool=true) -> void:
	if audio != null: audio.set_volumes(float(settings.music),float(settings.effects),float(settings.ambience))
	if view != null:
		view.set_quality(int(settings.quality))
		view.set_effect_strength(float(settings.flashes))
	if DisplayServer.get_name()!="headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if bool(settings.fullscreen) else DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if bool(settings.vsync) else DisplayServer.VSYNC_DISABLED)
	if write:
		var c:=ConfigFile.new()
		for key:String in settings: c.set_value("game",key,settings[key])
		c.save("user://settings.cfg")

func _input(event:InputEvent) -> void:
	if event is InputEventMouseMotion or event is InputEventMouseButton: mouse_aim=true
	if event is InputEventJoypadMotion and absf(event.axis_value)>0.25: mouse_aim=false
	if event is InputEventJoypadButton and event.pressed: mouse_aim=false
	if mode=="game" and event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode>=KEY_1 and event.physical_keycode<=KEY_8: session.selected_slot=int(event.physical_keycode-KEY_1)
		if event.physical_keycode==KEY_F11:
			settings.fullscreen=not settings.fullscreen; _apply_settings()
			ui.set_settings(settings)

func _notification(what:int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_quit()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		focused=false
		if audio != null and audio.has_method("set_focused"): audio.set_focused(false)
		for a:String in ACTIONS: Input.action_release(a)
		if mode=="game": _pause()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		focused=true
		if audio != null and audio.has_method("set_focused"): audio.set_focused(true)

func _start(is_new:bool) -> void:
	if is_new:
		if loaded.get("status","")!="empty" and not session.store.archive_slot():
			ui.show_message("Старое сохранение не удалось защитить.",4)
			return
		session.new_game()
	else:
		loaded=session.load_available()
		if not session.resume(loaded):
			ui.show_message("Сохранение недоступно.",4)
			return
	Engine.max_fps=0
	mode="game"
	last_room=""
	ui.show_game()
	audio.set_paused(false)
	_handle_events(session.drain())
	if is_new:
		ui.show_message("Медные дворы · Последний заказ\nДойдите до Руты. A/D — шаг, Space — прыжок, F — взаимодействие.",8)

func _pause() -> void:
	if mode!="game": return
	mode="pause"
	Engine.max_fps=30
	session.save()
	ui.show_pause()
	audio.set_paused(true)

func _resume() -> void:
	Engine.max_fps=0
	mode="game"
	ui.show_game()
	audio.set_paused(false)

func _action(name:String, data:Variant=null) -> void:
	match name:
		"new","new_game","confirm_new": _start(true)
		"continue","continue_game": _start(false)
		"resume","close_map": _resume()
		"quit","exit": _quit()
		"menu","main_menu":
			if session.active: session.save()
			mode="menu"; loaded=session.load_available(); ui.show_menu(loaded.get("status","") in ["ok","recovered"])
			audio.set_paused(false); audio.intro()
		"restart_checkpoint","recover":
			if session.active and session.recover(): _resume(); _handle_events(session.drain())
		"settings":
			if data is Dictionary:
				settings.merge(data,true); _apply_settings()
		"remap":
			if data is Dictionary:
				var a:=String(data.get("action",""))
				if a in ACTIONS:
					var item:Dictionary=data.duplicate()
					var previous:Array=settings.bindings.get(a,[])
					var device:=String(item.device)
					var next:Array=[]
					for p:Dictionary in previous:
						if String(p.device).begins_with("gamepad")!=device.begins_with("gamepad"): next.append(p)
					next.append(item); settings.bindings[a]=next; _set_binding(a,item); _apply_settings(); ui.set_settings(settings)
		"credits_done":
			audio.set_region(String(session.room_data.region)); _resume()
		"map":
			_map()

func _quit() -> void:
	if quitting: return
	quitting=true
	if session != null and session.active: session.save()
	if audio != null:
		audio.reset_session()
		await get_tree().create_timer(0.12,true,false,true).timeout
	get_tree().quit()

func _map() -> void:
	if mode!="game": return
	mode="map"
	Engine.max_fps=30
	var plates: Array = []
	for id: String in session.visited: plates.append_array(session.ledger.view(id))
	ui.show_map(world,session.visited,session.room_id,plates,session.flags)
	audio.set_paused(true)

func _command() -> Dictionary:
	if Input.is_action_pressed("release"): release_ticks+=1
	else: release_ticks=0
	var move:=Input.get_axis("move_left","move_right")
	var aim:=Vector2(session.player.facing,0)
	if mouse_aim:
		aim=(view.screen_to_world(get_viewport().get_mouse_position())-session.player.pos-Vector2(0,0.8)).normalized()
	else:
		var joys:=Input.get_connected_joypads()
		if not joys.is_empty():
			var d:=Vector2(Input.get_joy_axis(joys[0],JOY_AXIS_RIGHT_X),-Input.get_joy_axis(joys[0],JOY_AXIS_RIGHT_Y))
			if d.length()>0.25: aim=d.normalized()
	return {"move":move,"aim":aim,"jump_pressed":Input.is_action_just_pressed("jump"),"jump_held":Input.is_action_pressed("jump"),
		"drop":Input.is_action_pressed("drop"),"dash_pressed":Input.is_action_just_pressed("dash"),
		"attack_pressed":Input.is_action_just_pressed("attack"),"attack_held":Input.is_action_pressed("attack"),
		"shot_pressed":Input.is_action_just_pressed("fire"),"recall_pressed":Input.is_action_just_pressed("recall"),
		"heat_pressed":Input.is_action_just_pressed("pulse"),"interact_pressed":Input.is_action_just_pressed("interact"),
		"transfer_pressed":Input.is_action_just_pressed("transfer"),"release_pressed":release_ticks==19}

func _physics_process(_dt:float) -> void:
	if mode=="benchmark" or session == null or not focused: return
	if mode!="game":
		if Input.is_action_just_pressed("pause"): ui.back()
		return
	if Input.is_action_just_pressed("pause"): _pause(); return
	if Input.is_action_just_pressed("map"): _map(); return
	if ui.is_blocking(): return
	if Input.is_action_just_pressed("cycle_slot"): session.selected_slot=(session.selected_slot+1)%8
	session.tick(_command())
	_handle_events(session.drain())
	var state:=session.view_state()
	audio.set_body_profile(state.player.body)
	var actors:Array=state.get("actors",[])
	var active_boss:=String(state.get("boss",""))
	var fighting:=0.0
	for a:Dictionary in actors:
		var at:Vector2=a.get("pos",a.get("xy",Vector2.ZERO))
		if at.distance_to(session.player.pos)<6.0: fighting=maxf(fighting,1.0 if int(a.get("phase",1))>=2 else 0.65)
	audio.set_combat(fighting,active_boss if not state.get("arena_open",false) else "")
	step_timer += 1.0/60.0
	if session.player.grounded and absf(session.player.vel.x)>0.9 and step_timer>0.28:
		step_timer=0
		audio.event("step_light" if session.ledger.body_count()<=3 else ("step_heavy" if session.ledger.body_count()>=6 else "step_mid"),session.player.pos.x,session.player.pos.x)

func _handle_events(items:Array) -> void:
	for e:Dictionary in items:
		var kind:=String(e.get("kind",""))
		var p:Vector2=e.get("position",Vector2.ZERO)
		var herox:=session.player.pos.x
		match kind:
			"room_entered":
				if last_room!=session.room_id:
					last_room=session.room_id
					view.enter_room(session.room_data)
					audio.set_region(String(session.room_data.region))
					ui.show_message(String(session.room_data.name),2)
			"notice": ui.show_message(String(e.text),4)
			"credits":
				mode="credits"; audio.ending()
				ui.show_credits(e.lines)
			"ending":
				ui.show_message(String(e.text)+"\n"+String(e.after),8)
			"plate_moved":
				var transition:=String(e.get("new",""))
				var cue:=String({"flight":"launch","return":"recall","lodged":"lodge","body":"catch","fixture":"exchange","support":"weld"}.get(transition,""))
				if not cue.is_empty(): audio.event(cue,p.x,herox,String(e.get("id","")))
			_:
				audio.event(kind,p.x,herox,String(e.get("id","")))
		effects.append(e)

func _process(delta:float) -> void:
	if mode=="benchmark" or session == null or not session.active: return
	var state:=session.view_state()
	state["effects"]=effects
	effects=[]
	state["room_name"]=String(session.room_data.name)
	state["region_name"]=""
	for region:Dictionary in world.regions:
		if region.id==session.room_data.region: state["region_name"]=String(region.name); break
	state["hint"]=""
	if not state.options.is_empty():
		var i:Dictionary=state.options.front()
		state.hint="F  "+String(i.get("name",i.get("text",i.get("kind",""))))
	state["look"]=Input.get_axis("look_down","look_up")
	state["shake"]=float(settings.shake)
	state["flashes"]=float(settings.flashes)
	if mode=="game" or not state.effects.is_empty(): view.render_frame(state,delta if mode=="game" else 0.0)
	ui.update_hud(state)
