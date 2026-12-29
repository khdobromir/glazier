extends SceneTree
const UI = preload("res://game/ui/glazier_ui.gd")
var failures := 0
var decisions: Array = []

func check(ok: bool, msg: String) -> void:
    if not ok:
        push_error(msg)
        failures+=1

func find_button(from: Node, title: String) -> Button:
    if from is Button and from.text==title:return from
    for kid: Node in from.get_children():
        var b:=find_button(kid,title)
        if b!=null:return b
    return null

func find_slider(from: Node) -> HSlider:
    if from is HSlider:return from
    for kid: Node in from.get_children():
        var b:=find_slider(kid)
        if b!=null:return b
    return null

func check_fits(ui: GlazierUI, label: String) -> void:
    var view: Rect2=ui._root.get_viewport_rect()
    for c: Control in ui._overlay.get_children():
        if c is CenterContainer:
            for child: Control in c.get_children():
                var r: Rect2=child.get_global_rect()
                print(label," viewport ",view.size," panel ",r)
                check(view.grow(1.0).encloses(r),label+" panel overflow")

func _initialize() -> void:
    call_deferred("_test")

func _test() -> void:
    var ui:=UI.new()
    root.add_child(ui)
    await process_frame
    ui.action.connect(func(n,d):decisions.append([n,d]))
    var new_action := "move_left"
    if not InputMap.has_action(new_action):InputMap.add_action(new_action)
    var aa:=InputEventKey.new()
    aa.physical_keycode=KEY_A
    InputMap.action_add_event(new_action,aa)
    ui.show_menu(false)
    await process_frame
    check(ui.is_blocking(),"menu is blocking")
    check(find_button(ui._overlay,"Продолжить").disabled,"cannot continue without save")
    find_button(ui._overlay,"Новая игра").pressed.emit()
    check(decisions.back()[0]=="new","new game signal")
    ui.show_menu(true)
    await process_frame
    find_button(ui._overlay,"Новая игра").pressed.emit()
    check(ui._screen=="confirm","protected save confirmation")
    check(ui.back() and ui._screen=="menu","back from confirmation")
    ui.show_pause()
    check(ui._screen=="pause","pause")
    find_button(ui._overlay,"Настройки").pressed.emit()
    await process_frame
    await process_frame
    check_fits(ui,"settings")
    var slider:=find_slider(ui._overlay)
    slider.value=.4
    check(decisions.back()[0]=="settings" and is_equal_approx(decisions.back()[1]["music"],.4),"settings changes emitted")
    ui._show_controls("pause")
    await process_frame
    await process_frame
    check_fits(ui,"controls")
    var b:=find_button(ui._overlay,ui._binding_name("move_left"))
    check(b!=null,"existing input mapping")
    b.pressed.emit()
    var key:=InputEventKey.new();key.physical_keycode=KEY_J;key.pressed=true
    ui._input(key)
    check(decisions.back()[0]=="remap" and decisions.back()[1]["action"]=="move_left" and decisions.back()[1]["physical_keycode"]==KEY_J,"remap event")
    ui.show_game()
    check(not ui.is_blocking(),"game is not blocking")
    ui.update_hud({"player":{"mass":2,"heat":63,"body":[{"id":"one","kind":"body","slot":4,"glass":"ruby"},{"id":"two","kind":"body","slot":2,"glass":"cobalt"},{"id":"three","kind":"weapon","slot":0,"glass":"amber"}]},
        "plates":[{"id":"off","kind":"support","claim":"player"}],"room_name":"Зимний сад","region_name":"Сад","selected_slot":4})
    check(ui._rosette.states[0]["kind"]=="weapon" and ui._rosette.states[4]["glass"]=="ruby","rosette exact current slots and states")
    check(ui._rosette.selected==4 and ui._heat_label.text=="2 / 8   ·   ЖАР 63","selected position and health")
    check(ui._detail_label.text.contains("ОПОРЫ 1"),"support ownership caption")
    ui.show_message("Возвращение",0.15)
    await create_timer(.25).timeout
    check(ui._toast.text=="","toast expiry")
    var world: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://design/world.json"))
    ui.show_message("Старая игровая подсказка",10.0)
    ui.show_map(world,["court.hearth","court.bench"],"court.hearth",[],{})
    await process_frame
    await process_frame
    check(ui._map_chart.visible_ids.size()==2,"map fog only visited")
    check(not ui._toast.visible,"gameplay toast cannot obscure map heading")
    # Chart input navigates in actual screen coordinates; browser/device not required.
    var nav:=InputEventKey.new();nav.physical_keycode=KEY_RIGHT;nav.keycode=KEY_RIGHT;nav.pressed=true
    ui._map_chart._gui_input(nav)
    check(ui._map_chart.selected=="court.bench","explored room map selection")
    check_fits(ui,"map")
    check(ui.back() and decisions.back()[0]=="close_map","map back signal")
    ui.show_credits(["Пластина ложится в верхнюю петлю.","Работа закончена."])
    await process_frame
    await process_frame
    check_fits(ui,"credits")
    find_button(ui._overlay,"Вернуться в мир").pressed.emit()
    check(decisions.back()[0]=="credits_done","postcredits signal")
    root.remove_child(ui)
    ui.queue_free()
    await process_frame
    print("UI runtime failures=",failures)
    quit(1 if failures>0 else 0)
