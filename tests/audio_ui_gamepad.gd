extends SceneTree
const UI = preload("res://game/ui/glazier_ui.gd")
var failures:=0
func check(ok:bool,msg:String)->void:
    if not ok:push_error(msg);failures+=1
func dt(sec:float)->void:
    await create_timer(sec,true,false,true).timeout
func joy(btn:JoyButton,down:bool)->void:
    var e:=InputEventJoypadButton.new()
    e.button_index=btn;e.pressed=down
    Input.parse_input_event(e)
func push(btn:JoyButton)->void:
    joy(btn,true); await dt(.08);joy(btn,false);await dt(.08)
func _initialize()->void:
    call_deferred("_test")
func _test()->void:
    var ui:=UI.new();root.add_child(ui)
    await process_frame
    ui.show_menu(false)
    await dt(.14)
    var focus:Control=root.gui_get_focus_owner()
    check(focus is Button and focus.text=="Новая игра","default new game focus")
    await push(JOY_BUTTON_DPAD_DOWN)
    focus=root.gui_get_focus_owner()
    print("gamepad down -> ",focus.text if focus is Button else "<no button>")
    check(focus is Button and focus.text=="Настройки","d-pad navigation")
    await push(JOY_BUTTON_A)
    check(ui._screen=="settings","gamepad accept settings")
    await push(JOY_BUTTON_B)
    check(ui._screen=="menu","gamepad cancel settings")
    ui.queue_free(); await dt(.1)
    print("UI gamepad failures=",failures)
    quit(1 if failures>0 else 0)
