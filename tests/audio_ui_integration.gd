extends SceneTree
# Main owns persistence, integration test isolates the real game configuration to a temporary XDG directory.
var failures:=0
func check(ok: bool,msg:String) -> void:
    if not ok:push_error(msg);failures+=1

func dt(sec:float) -> void:
    await create_timer(sec,true,false,true).timeout

func joy(btn: JoyButton, down: bool) -> void:
    var e:=InputEventJoypadButton.new()
    e.button_index=btn;e.pressed=down
    Input.parse_input_event(e)

func push(btn:JoyButton) -> void:
    joy(btn,true); await dt(.08);joy(btn,false);await dt(.08)

func _initialize() -> void:
    call_deferred("_test")

func _test() -> void:
    var actual: Node=load("res://game/main.tscn").instantiate()
    root.add_child(actual)
    await dt(.3)
    var ui: GlazierUI=actual.ui
    var focus: Control=root.gui_get_focus_owner()
    check(focus is Button and focus.text in ["Новая игра","Продолжить"],"menu focus")
    await push(JOY_BUTTON_DPAD_DOWN)
    focus=root.gui_get_focus_owner()
    print("gamepad down -> ",focus.text if focus is Button else "<no button>")
    check(focus is Button and focus.text in ["Новая игра","Настройки"],"gamepad menu movement")
    if focus is Button and focus.text!="Настройки":await push(JOY_BUTTON_DPAD_DOWN)
    await push(JOY_BUTTON_A)
    check(ui._screen=="settings","gamepad accept settings")
    await push(JOY_BUTTON_B)
    check(ui._screen=="menu","gamepad cancel settings")
    actual._action("remap",{"action":"jump","device":"keyboard","physical_keycode":KEY_J})
    var found:=false
    for e:InputEvent in InputMap.action_get_events("jump"):
        if e is InputEventKey and e.physical_keycode==KEY_J:found=true
    check(found,"root applies key remap")
    var cfg:=ConfigFile.new()
    check(cfg.load("user://settings.cfg")==OK and cfg.get_value("game","bindings",{}).has("jump"),"root persists remap")
    actual._action("settings",{"music":0.0,"effects":0.7,"ambience":0.2})
    check(AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Music")),"settings routed to real music bus")
    check(not AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Effects")),"effects unchanged by music mute")
    actual.audio.reset_session()
    await dt(.15)
    actual.queue_free()
    await dt(.15)
    print("Main UI/audio integration failures=",failures)
    quit(1 if failures else 0)
