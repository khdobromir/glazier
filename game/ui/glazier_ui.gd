class_name GlazierUI
extends CanvasLayer
## UI holds transient presentation only. Every persistent decision is emitted to the game.
signal action(name: String, data: Variant)
signal cue(name: String)

const INK := Color("#07191f")
const GLASS := Color("#b2e3dc")
const GOLD := Color("#e6bc76")
const DIM := Color("#92b0b3")
const WHITE := Color("#e9f4f0")
const PANEL := Color(0.022,0.072,0.089,0.94)
const ACTIONS := [
    ["move_left","Влево"],["move_right","Вправо"],["jump","Прыжок"],
    ["drop","Спуск"],["dash","Манёвр"],["attack","Удар / вытяжка"],
    ["fire","Отделить пластину"],["recall","Возврат"],["pulse","Жар"],
    ["interact","Взаимодействие"],["transfer","Перенос пламени"],["release","Снять спайку"],
    ["cycle_slot","Следующая пластина"],["look_up","Взгляд вверх"],["look_down","Взгляд вниз"],["map","Карта"],["pause","Пауза"]
]
const ABILITY_NAMES := {"return_cut":"Обратный рез","weld":"Спайка","draw":"Вытяжка",
    "conduct":"Жар по стеклу","transfer":"Перенос пламени"}

class Rosette extends Control:
    const MATERIAL := {"amber":Color("#efb04d"),"copper":Color("#d6895a"),
      "green":Color("#83cb9e"),"emerald":Color("#7fc59d"),"jade":Color("#80ccac"),
      "cobalt":Color("#648fcb"),"opal":Color("#d7eff2"),"ruby":Color("#cf665c"),
      "garnet":Color("#aa597e"),"violet":Color("#b09ac9"),"white":Color("#e8e5d7")}
    var states: Array[Dictionary] = []
    var mass := 8
    var heat := 100.0
    var selected := -1
    func update_shape(data: Array, current_mass: int, current_heat: float, chosen: int=-1) -> void:
        mass = current_mass
        heat = current_heat
        selected = chosen
        states.clear()
        for i in 8: states.append({"kind":"missing","glass":"amber"})
        var explicit := false
        for plate: Variant in data:
            if not plate is Dictionary: continue
            var loc: Dictionary = plate.get("location",plate.get("loc",{}))
            var kind := String(plate.get("kind",loc.get("kind",loc.get("tag","body"))))
            var slot: int = int(plate.get("slot",loc.get("slot",-1)))
            if slot>=0 and slot<8 and kind in ["body","weapon","blade"]:
                states[slot]={"kind":kind,"glass":plate.get("glass","amber")}
                explicit=true
        if not explicit:
            for i in clampi(mass,0,8): states[i]={"kind":"body","glass":"amber"}
        queue_redraw()
    func _draw() -> void:
        var c := size/2
        var r := minf(size.x,size.y)*.37
        draw_arc(c,r+9,0,TAU,64,Color(0.54,0.67,0.58,.30),1.2,true)
        draw_arc(c,r-20,-PI/2,-PI/2+TAU*clampf(heat/100,0,1),50,Color("#d9ac67"),2.4,true)
        for i in 8:
            var a := TAU*float(i)/8.0-PI/2
            var radial := Vector2.from_angle(a)
            var tangent := radial.orthogonal()
            var q := c + radial*r
            var poly:=PackedVector2Array([q+radial*11, q+tangent*12,
                q-radial*11,q-tangent*12])
            var outline:=poly.duplicate()
            outline.append(poly[0])
            var row: Dictionary=states[i] if states.size()==8 else {"kind":"body","glass":"amber"}
            var k: String=row["kind"]
            var color: Color=MATERIAL.get(row["glass"],Color("#a3b9b8"))
            if i==selected: draw_circle(q,17,Color("#e6bc76"),false,1.8,true)
            if k=="body":
                draw_colored_polygon(poly,color.darkened(.22))
                draw_polyline(outline,color.lightened(.42),2,true)
                draw_line(poly[0],poly[1],Color(1,1,1,.62),1.2,true)
            elif k in ["weapon","blade"]:
                draw_colored_polygon(poly,Color(0.32,0.4,0.37,.57))
                draw_polyline(outline,GOLD,1.8,true)
                draw_line(poly[1],poly[3],GOLD,1.6,true)
            else:
                draw_colored_polygon(poly,Color(0.045,0.10,0.13,.77))
                draw_polyline(outline,Color(0.35,0.49,0.47,.65),1.3,true)
                draw_line(poly[0],poly[2],Color(0.4,0.54,0.49,.62),1.1,true)
        var flame := PackedVector2Array([c+Vector2(-7,9),c+Vector2(-10,-2),c+Vector2(2,-15),c+Vector2(1,-2),c+Vector2(11,2),c+Vector2(5,12)])
        draw_colored_polygon(flame,Color("#f4cd86"))
        draw_line(c+Vector2(-1,4),c+Vector2(3,-2),Color("#fff6c1"),3,true)

class Leadwork extends Control:
    func _draw() -> void:
        var w:=size.x
        var h:=size.y
        draw_rect(Rect2(Vector2.ZERO,size),Color("#06151e"))
        var center:=Vector2(w*.5,h*.45)
        for i in 9:
            var radius:=h*(.126+.054*i)
            draw_arc(center,radius,-PI,0,70,Color(0.19,0.43,0.44,0.23 if i%2 else 0.39),2.3,true)
        for i in 17:
            var a:=PI+PI*float(i)/16
            var v:=Vector2.from_angle(a)
            draw_line(center+v*h*.12,center+v*h*.49,Color(0.35,0.52,0.47,.26),1.7,true)
        # A subdued radial flower, an original UI motif rather than a painted game backdrop.
        for i in 12:
            var angle:=TAU*float(i)/12
            var points:=PackedVector2Array([center, center+Vector2.from_angle(angle-.23)*h*.17,
                center+Vector2.from_angle(angle)*h*.24,center+Vector2.from_angle(angle+.23)*h*.17])
            var tint:=Color(0.14,0.36,0.32,.19) if i%3 else Color(0.46,0.26,0.12,.22)
            draw_colored_polygon(points,tint)
        for j in 9:
            var x:=w*(.04+float(j)*.115)
            draw_line(Vector2(x,h*.48),Vector2(x,h),Color(0.20,0.42,0.44,.22),2,true)
        draw_line(Vector2(w*.04,h*.94),Vector2(w*.96,h*.94),Color(0.58,0.53,0.38,.42),2,true)

class Chart extends Control:
    signal room_selected(room: Dictionary)
    var selected := ""
    var _rects: Dictionary = {}
    var _shown_rooms: Dictionary = {}
    var world: Dictionary
    var visited: Array
    var current: String
    var plates: Array
    var flags: Dictionary
    var font: Font
    var visible_ids: Dictionary = {}
    func configure(w: Dictionary,v: Array,c: String,p: Array,f: Dictionary,style: Font) -> void:
        world=w;visited=v;current=c;plates=p;flags=f;font=style
        selected=current
        focus_mode=Control.FOCUS_ALL
        visible_ids.clear()
        for id: String in visited: visible_ids[id]=true
        visible_ids[current]=true
        queue_redraw()
    func _draw() -> void:
        var coords: Dictionary={}
        var rooms: Dictionary={}
        var edges: Array=world.get("links",[])
        for r: Dictionary in world.get("rooms",[]):
            rooms[r["id"]]=r
            if visible_ids.has(r["id"]): coords[r["id"]]=Vector2(float(r["map"][0]),-float(r["map"][1]))
        if coords.is_empty(): return
        var lo:=Vector2(100000,100000)
        var hi:=-lo
        for v: Vector2 in coords.values(): lo=lo.min(v); hi=hi.max(v)
        var extent:Vector2=(hi-lo)+Vector2(2,2)
        var step:=clampf(minf((size.x-50)/extent.x,(size.y-95)/extent.y),30,112)
        var origin:=size/2-(lo+hi)*.5*step
        for edge: Dictionary in edges:
            var a: String=edge.get("a","")
            var b: String=edge.get("b","")
            var hidden: bool=edge.get("secret",false)
            if coords.has(a) and coords.has(b) and (not hidden or flags.get(edge["id"],false)):
                draw_line(origin+coords[a]*step,origin+coords[b]*step,Color("#7d9d97"),2.0,true)
            elif not hidden and (coords.has(a) or coords.has(b)) and rooms.has(a) and rooms.has(b):
                var known: String=a if coords.has(a) else b
                var other: String=b if known==a else a
                var m: Array=rooms[other]["map"]
                var direction: Vector2=(Vector2(m[0],-float(m[1]))-coords[known]).normalized()
                if direction.length()<.01:continue
                var center: Vector2=origin+coords[known]*step
                var boundary:=step*minf(.35/maxf(absf(direction.x),.0001),.225/maxf(absf(direction.y),.0001))
                var st:=center+direction*(boundary+3.0)
                var fin:=center+direction*(boundary+step*.25)
                draw_dashed_line(st,fin,Color("#d0ad75"),2.0,4.0)
                draw_circle(fin,3,Color("#d0ad75"),false,1,true)
        var region_color: Dictionary={"court":Color("#c79d62"),"garden":Color("#6ab599"),
          "tide":Color("#668ed0"),"choir":Color("#ac718d"),"cathedral":Color("#ac718d"),"white":Color("#d2d7cd")}
        for id: String in coords:
            var room: Dictionary=rooms[id]
            var at: Vector2=origin+coords[id]*step
            var dims:=Vector2(step*.70,step*.45)
            var rc:=Rect2(at-dims/2,dims)
            _rects[id]=rc
            _shown_rooms[id]=room
            var ink: Color=region_color.get(room.get("region"),Color("#98b7bb"))
            draw_rect(rc,ink.darkened(.68))
            draw_rect(rc,ink if id!=current else Color("#fff2bd"),false,2.0 if id!=current else 3.2)
            if room.get("checkpoint",false) or room.get("furnace",false):
                draw_circle(at,5.5,Color("#e0c185"),true,-1,true)
            if id==current:
                draw_circle(at,4.2,Color("#fff7e2"),true,-1,true)
            if id==selected:
                draw_rect(rc.grow(5),Color("#fff1be"),false,1.8,true)
            var owned:=0
            var support:=0
            for p: Variant in plates:
                if not p is Dictionary:continue
                var loc: Dictionary=p.get("loc",p.get("location",{}))
                var kind: String=p.get("kind",loc.get("kind",""))
                if p.get("room",loc.get("room",""))!=id:continue
                if kind=="support":support+=1
                elif p.get("claim","player")=="player" and kind in ["loose","lodged","collector","fixture"]:owned+=1
            if owned>0:draw_circle(at+Vector2(dims.x*.32,-dims.y*.29),3.7,Color("#f4c578"),true,-1,true)
            if support>0:draw_line(at+Vector2(-6,dims.y*.29),at+Vector2(6,dims.y*.29),Color("#9de0c9"),2.5,true)

    func _select_room(id: String) -> void:
        if not _shown_rooms.has(id):return
        selected=id
        room_selected.emit(_shown_rooms[id])
        queue_redraw()

    func _gui_input(e: InputEvent) -> void:
        if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
            for id: String in _rects:
                var r: Rect2=_rects[id]
                if r.grow(4).has_point(e.position):
                    _select_room(id);grab_focus();accept_event();return
        var direction:=Vector2.ZERO
        if e.is_action_pressed("ui_left"):direction=Vector2.LEFT
        elif e.is_action_pressed("ui_right"):direction=Vector2.RIGHT
        elif e.is_action_pressed("ui_up"):direction=Vector2.UP
        elif e.is_action_pressed("ui_down"):direction=Vector2.DOWN
        if direction==Vector2.ZERO or not _rects.has(selected):return
        var origin:Vector2=_rects[selected].get_center()
        var winner:=""
        var best:=1.e20
        for id: String in _rects:
            if id==selected:continue
            var delta:Vector2=_rects[id].get_center()-origin
            var alignment:=delta.normalized().dot(direction)
            if alignment<.25:continue
            var metric:=delta.length()/(alignment*alignment)
            if metric<best:best=metric;winner=id
        if not winner.is_empty():_select_room(winner);accept_event()

var _root: Control
var _hud: Control
var _overlay: Control
var _toast: Label
var _hint: Label
var _room_label: Label
var _detail_label: Label
var _heat_label: Label
var _rosette: Rosette
var _screen := "menu"
var _settings: Dictionary = {
    "music":1.0,"effects":1.0,"ambience":1.0,"fullscreen":false,
    "quality":1,"shake":1.0,"flashes":1.0,"vsync":true,
}
var _last_state: Dictionary={}
var _previous_screen := "pause"
var _can_continue:=false
var _remapping: String=""
var _remap_button: Button
var _toast_time:=0.0
var _toast_scope:=""
var _map_chart: Chart
var _style: Theme

func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    layer=8
    _ensure_menu_pad("ui_accept",JOY_BUTTON_A)
    _ensure_menu_pad("ui_cancel",JOY_BUTTON_B)
    _style=_theme()
    _root=Control.new()
    _root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _root.mouse_filter=Control.MOUSE_FILTER_IGNORE
    _root.theme=_style
    add_child(_root)
    _make_hud()
    _overlay=Control.new()
    _overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE
    _root.add_child(_overlay)
    _toast.reparent(_root)
    _root.move_child(_toast,-1)

func _ensure_menu_pad(bind: String, button: JoyButton) -> void:
    if not InputMap.has_action(bind):InputMap.add_action(bind)
    for existing: InputEvent in InputMap.action_get_events(bind):
        if existing is InputEventJoypadButton and existing.button_index==button:return
    var e:=InputEventJoypadButton.new()
    e.button_index=button
    InputMap.action_add_event(bind,e)

func _panel_style(color: Color, edge: Color, radius: int=8, border: int=1) -> StyleBoxFlat:
    var box:=StyleBoxFlat.new()
    box.bg_color=color
    box.border_color=edge
    box.set_border_width_all(border)
    box.set_corner_radius_all(radius)
    box.content_margin_left=20
    box.content_margin_right=20
    box.content_margin_top=12
    box.content_margin_bottom=12
    return box

func _theme() -> Theme:
    var t:=Theme.new()
    t.default_font_size=26
    t.set_color("font_color","Label",WHITE)
    t.set_color("font_color","Button",WHITE)
    t.set_color("font_hover_color","Button",Color("#fff0bc"))
    t.set_color("font_focus_color","Button",Color("#fff0bc"))
    t.set_color("font_pressed_color","Button",GOLD)
    t.set_stylebox("normal","Button",_panel_style(Color("#10272e"),Color("#3a5e60"),6,1))
    t.set_stylebox("hover","Button",_panel_style(Color("#17393d"),GOLD,6,2))
    t.set_stylebox("pressed","Button",_panel_style(Color("#244446"),GOLD,6,1))
    t.set_stylebox("disabled","Button",_panel_style(Color("#0c2027"),Color("#223838"),6,1))
    var focus:=_panel_style(Color(0,0,0,0),GOLD,6,2)
    t.set_stylebox("focus","Button",focus)
    t.set_color("font_disabled_color","Button",Color("#678185"))
    t.set_stylebox("panel","PanelContainer",_panel_style(PANEL,Color("#658380"),12,1))
    t.set_constant("separation","VBoxContainer",14)
    t.set_constant("separation","HBoxContainer",12)
    return t

func _label(text: String, pixels: int=26, color: Color=WHITE, centered: bool=false) -> Label:
    var l:=Label.new()
    l.text=text
    l.add_theme_font_size_override("font_size",pixels)
    l.add_theme_color_override("font_color",color)
    if centered:l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
    l.mouse_filter=Control.MOUSE_FILTER_IGNORE
    return l

func _btn(text: String,parent: Node,cb: Callable) -> Button:
    var b:=Button.new()
    b.text=text
    b.custom_minimum_size=Vector2(0,55)
    b.pressed.connect(func():cue.emit("ui_accept");cb.call())
    b.focus_entered.connect(func():cue.emit("ui_move"))
    parent.add_child(b)
    return b

func _emit(name: String, data: Variant=null) -> void:
    action.emit(name,data)

func _focus_later(c: Control) -> void:
    call_deferred("_safe_focus",c)

func _safe_focus(c: Control) -> void:
    if is_instance_valid(c) and c.is_inside_tree() and c.is_visible_in_tree() and c.focus_mode!=Control.FOCUS_NONE:
        c.grab_focus()

func _make_hud() -> void:
    _hud=Control.new()
    _hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _hud.mouse_filter=Control.MOUSE_FILTER_IGNORE
    _root.add_child(_hud)
    var panel:=PanelContainer.new()
    panel.position=Vector2(30,28)
    panel.custom_minimum_size=Vector2(370,132)
    panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
    _hud.add_child(panel)
    var row:=HBoxContainer.new()
    row.mouse_filter=Control.MOUSE_FILTER_IGNORE
    panel.add_child(row)
    _rosette=Rosette.new()
    _rosette.custom_minimum_size=Vector2(112,114)
    _rosette.mouse_filter=Control.MOUSE_FILTER_IGNORE
    row.add_child(_rosette)
    var column:=VBoxContainer.new()
    column.add_theme_constant_override("separation",1)
    column.alignment=BoxContainer.ALIGNMENT_CENTER
    column.mouse_filter=Control.MOUSE_FILTER_IGNORE
    row.add_child(column)
    _heat_label=_label("8 / 8   ·   ЖАР 100",23,GOLD)
    column.add_child(_heat_label)
    _detail_label=_label("ЦЕЛОСТНОСТЬ  ·  КОНТУР",18,DIM)
    column.add_child(_detail_label)
    _room_label=_label("",25,WHITE)
    _room_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
    _room_label.offset_right=-34
    _room_label.offset_left=-560
    _room_label.offset_top=43
    _room_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
    _hud.add_child(_room_label)
    _hint=_label("",23,Color("#e7eacc"),true)
    _hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
    _hint.offset_left=-645;_hint.offset_right=645;_hint.offset_top=-100;_hint.offset_bottom=-54
    _hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
    _hint.add_theme_color_override("font_shadow_color",Color("#06161a"))
    _hint.add_theme_constant_override("shadow_offset_x",2)
    _hint.add_theme_constant_override("shadow_offset_y",2)
    _hud.add_child(_hint)
    _toast=_label("",26,GOLD,true)
    _toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
    _toast.offset_left=-620;_toast.offset_right=620;_toast.offset_top=172;_toast.offset_bottom=286
    _toast.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
    _toast.add_theme_color_override("font_shadow_color",Color("#071318"))
    _toast.add_theme_constant_override("shadow_offset_y",3)
    _hud.add_child(_toast)

func _clear_overlay() -> void:
    for child: Node in _overlay.get_children():
        _overlay.remove_child(child)
        child.queue_free()
    _remapping=""
    _remap_button=null
    if is_instance_valid(_toast):_toast.visible=(_toast_scope==_screen)

func _frame(menu_backdrop: bool=false, width: float=600, height: float=0) -> VBoxContainer:
    _clear_overlay()
    var bg: Control
    if menu_backdrop:
        bg=Leadwork.new()
    else:
        var shade:=ColorRect.new();shade.color=Color(0.010,0.028,0.040,.84);bg=shade
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    bg.mouse_filter=Control.MOUSE_FILTER_STOP
    _overlay.add_child(bg)
    var center:=CenterContainer.new()
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _overlay.add_child(center)
    var panel:=PanelContainer.new()
    panel.custom_minimum_size=Vector2(width,height)
    center.add_child(panel)
    var margin:=MarginContainer.new()
    for side in ["top","bottom"]:margin.add_theme_constant_override("margin_"+side,23)
    for side in ["left","right"]:margin.add_theme_constant_override("margin_"+side,25)
    panel.add_child(margin)
    var col:=VBoxContainer.new()
    margin.add_child(col)
    return col

func _title(col: Node, title: String, sub: String="") -> void:
    col.add_child(_label(title,46,GOLD,true))
    if not sub.is_empty():col.add_child(_label(sub,20,DIM,true))
    var sep:=HSeparator.new();col.add_child(sep)

func show_menu(can_continue: bool) -> void:
    _screen="menu"
    _can_continue=can_continue
    _hud.hide()
    var col:=_frame(true,640)
    col.add_child(_label("G L A Z I E R",66,GOLD,true))
    col.add_child(_label("Т Е Л О   И З   С Т Е К Л А",21,DIM,true))
    col.add_child(_label("Солнце исчезло. Огонь остаётся.",24,WHITE,true))
    col.add_child(HSeparator.new())
    var cont:=_btn("Продолжить",col,func():_emit("continue"))
    cont.disabled=not can_continue
    var new:=_btn("Новая игра",col,func():
        if _can_continue: _confirm_new()
        else:_emit("new"))
    _btn("Настройки",col,func():_show_settings("menu"))
    _btn("Клавиши и управление",col,func():_show_controls("menu"))
    _btn("Выход",col,func():_emit("quit"))
    _focus_later(cont if can_continue else new)

func _confirm_new() -> void:
    _screen="confirm"
    var col:=_frame(true,680)
    _title(col,"Начать заново?","Существующее сохранение будет заменено.")
    var proceed:=_btn("Да, начать новую игру",col,func():_emit("new",true))
    var cancel:=_btn("Вернуться",col,func():show_menu(_can_continue))
    _focus_later(cancel)
    proceed.tooltip_text="Это действие перезаписывает прогресс."
    
func show_game() -> void:
    _screen="game"
    _clear_overlay()
    _hud.show()

func show_pause() -> void:
    _screen="pause"
    _hud.show()
    var col:=_frame(false,580)
    _title(col,"Пауза","Пока ещё тлеет огонь.")
    var b:=_btn("Продолжить",col,func():_emit("resume"))
    _btn("Настройки",col,func():_show_settings("pause"))
    _btn("Клавиши и управление",col,func():_show_controls("pause"))
    _btn("Вернуться к печи",col,func():_confirm_restart())
    _btn("Главное меню",col,func():_emit("menu"))
    _focus_later(b)

func _confirm_restart() -> void:
    _screen="restart"
    var col:=_frame(false,690)
    _title(col,"Вернуться к печи?","Все изменения после контрольной точки откатятся.")
    _btn("Вернуться к печи",col,func():_emit("restart_checkpoint",true))
    var b:=_btn("Отмена",col,func():show_pause())
    _focus_later(b)

func is_blocking() -> bool:
    return _screen!="game"

func back() -> bool:
    ## Return true if a dialog handled a cancel/back edge; root can otherwise toggle pause.
    if not _remapping.is_empty():
        cue.emit("ui_back")
        if is_instance_valid(_remap_button):_remap_button.text=_binding_name(_remapping)
        _remapping=""
        return true
    match _screen:
        "confirm":show_menu(_can_continue)
        "restart":show_pause()
        "settings":_return_to(_previous_screen)
        "controls":_show_settings(_previous_screen)
        "map":_emit("close_map")
        "pause":_emit("resume")
        _:return false
    cue.emit("ui_back")
    return true

func set_settings(settings: Dictionary) -> void:
    for key: Variant in settings:
        _settings[key]=settings[key]

func _change_setting(key: String,value: Variant) -> void:
    _settings[key]=value
    _emit("settings",_settings.duplicate(true))

func _slider(col: Node,key:String,title:String,start:float=0,end:float=1) -> HSlider:
    var line:=HBoxContainer.new()
    var left:=_label(title,24)
    left.custom_minimum_size.x=260
    line.add_child(left)
    var slider:=HSlider.new()
    slider.min_value=start;slider.max_value=end;slider.step=.05
    slider.value=float(_settings.get(key,1.0))
    slider.custom_minimum_size=Vector2(260,42)
    slider.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    line.add_child(slider)
    var value:=_label("%d%%"%roundi(slider.value*100.0),22,GOLD)
    value.custom_minimum_size.x=80
    line.add_child(value)
    slider.value_changed.connect(func(v):value.text="%d%%"%roundi(v*100.0);_change_setting(key,v))
    col.add_child(line)
    return slider

func _toggle(col: Node,key: String,title:String) -> CheckButton:
    var box:=CheckButton.new()
    box.text=title
    box.button_pressed=bool(_settings.get(key,false))
    box.custom_minimum_size.y=44
    box.toggled.connect(func(v):_change_setting(key,v))
    col.add_child(box)
    return box

func _show_settings(from: String) -> void:
    _previous_screen=from
    _screen="settings"
    var col:=_frame(from=="menu",780)
    _title(col,"Настройки","Звук, камера и свет")
    var first:=_slider(col,"music","Музыка")
    _slider(col,"effects","Эффекты")
    _slider(col,"ambience","Окружение")
    _slider(col,"shake","Тряска камеры")
    _slider(col,"flashes","Яркость вспышек")
    _toggle(col,"fullscreen","Полноэкранный режим")
    _toggle(col,"vsync","Вертикальная синхронизация")
    var quality_line:=HBoxContainer.new()
    var qlabel:=_label("Качество графики",24,DIM)
    qlabel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    quality_line.add_child(qlabel)
    var q:=OptionButton.new()
    for text in ["Экономное","Обычное","Высокое"]:q.add_item(text)
    q.select(clampi(int(_settings.get("quality",1)),0,2))
    q.item_selected.connect(func(v):_change_setting("quality",v))
    quality_line.add_child(q)
    col.add_child(quality_line)
    _btn("Управление",col,func():_show_controls(from))
    _btn("Назад",col,func():_return_to(from))
    _focus_later(first)

func _return_to(screen: String) -> void:
    if screen=="menu":show_menu(_can_continue)
    else:show_pause()

func _binding_name(key: String) -> String:
    if not InputMap.has_action(key):return "—"
    var bindings: Array=[]
    for e: InputEvent in InputMap.action_get_events(key):
        if e is InputEventKey:
            var code: Key=e.physical_keycode if e.physical_keycode!=0 else e.keycode
            bindings.append(OS.get_keycode_string(code))
        elif e is InputEventMouseButton: bindings.append("Мышь "+str(e.button_index))
        elif e is InputEventJoypadButton:bindings.append("Геймпад "+str(e.button_index))
        elif e is InputEventJoypadMotion:bindings.append("Ось %d%s"%[e.axis,"+" if e.axis_value>0 else "−"])
    return " / ".join(bindings) if not bindings.is_empty() else "—"

func _show_controls(from: String) -> void:
    _screen="controls"
    _previous_screen=from
    var col:=_frame(from=="menu",920)
    _title(col,"Управление","Выберите действие и нажмите новую клавишу или кнопку.")
    var scroll:=ScrollContainer.new()
    scroll.custom_minimum_size=Vector2(834,620)
    scroll.follow_focus=true
    col.add_child(scroll)
    var grid:=GridContainer.new()
    grid.columns=2
    grid.add_theme_constant_override("h_separation",24)
    grid.add_theme_constant_override("v_separation",5)
    scroll.add_child(grid)
    var first: Button
    for a: Array in ACTIONS:
        var name:=String(a[0])
        var text:=_label(a[1],24)
        text.custom_minimum_size.x=300
        grid.add_child(text)
        var b:=Button.new()
        b.text=_binding_name(name)
        b.custom_minimum_size=Vector2(480,42)
        b.add_theme_font_size_override("font_size",20)
        b.pressed.connect(func():
            _remapping=name
            _remap_button=b
            b.text="Нажмите клавишу / кнопку…")
        grid.add_child(b)
        if not InputMap.has_action(name):b.disabled=true
        if first==null and not b.disabled:first=b
    _btn("Назад",col,func():_show_settings(from))
    if first!=null:_focus_later(first)
    
func _input(e: InputEvent) -> void:
    if _remapping.is_empty() or not is_instance_valid(_remap_button):return
    var remap: Dictionary={"action":_remapping}
    if e is InputEventKey and e.pressed and not e.echo:
        if e.physical_keycode==KEY_ESCAPE:
            _remap_button.text=_binding_name(_remapping);_remapping="";get_viewport().set_input_as_handled();return
        remap.merge({"device":"keyboard","physical_keycode":int(e.physical_keycode if e.physical_keycode!=0 else e.keycode)},true)
    elif e is InputEventMouseButton and e.pressed:
        remap.merge({"device":"mouse","button_index":int(e.button_index)},true)
    elif e is InputEventJoypadButton and e.pressed:
        remap.merge({"device":"gamepad_button","button_index":int(e.button_index)},true)
    elif e is InputEventJoypadMotion and absf(e.axis_value)>.78:
        remap.merge({"device":"gamepad_axis","axis":int(e.axis),"axis_value":signf(e.axis_value)},true)
    else:return
    var old:=_remapping
    _remapping=""
    _emit("remap",remap)
    _remap_button.text=_binding_name(old)
    get_viewport().set_input_as_handled()

func _unhandled_input(e: InputEvent) -> void:
    if is_blocking() and e.is_action_pressed("ui_cancel") and not (InputMap.has_action("pause") and e.is_action_pressed("pause")):
        if back(): get_viewport().set_input_as_handled()

func show_map(world: Dictionary, visited: Array, current: String, plates: Array, flags: Dictionary) -> void:
    _screen="map"
    var col:=_frame(false,1380,780)
    _title(col,"Карта","Следы пройденных мест, не карта неизвестных путей.")
    _map_chart=Chart.new()
    _map_chart.custom_minimum_size=Vector2(1240,565)
    _map_chart.size_flags_vertical=Control.SIZE_EXPAND_FILL
    col.add_child(_map_chart)
    _map_chart.configure(world,visited,current,plates,flags,_style.default_font if _style.default_font!=null else ThemeDB.fallback_font)
    var room_title:=_label("",23,GOLD,true)
    col.add_child(room_title)
    _map_chart.room_selected.connect(func(r:Dictionary):
        room_title.text=String(r.get("name",r.get("id",""))) + ("  ·  Печь" if r.has("checkpoint") else "") + ("  ·  Вы здесь" if r.get("id")==current else ""))
    for r:Dictionary in world.get("rooms",[]):
        if r.get("id")==current:
            room_title.text=String(r.get("name",current))+"  ·  Вы здесь"
            break
    col.add_child(_label("Стрелки / крестовина: места  ·  ●  пластина / печь  ·  ━  опора  ·  - -  видимый выход",21,DIM,true))
    var close:=_btn("Закрыть карту",col,func():_emit("close_map"))
    _focus_later(_map_chart)
    _map_chart.focus_next=close.get_path()

func show_message(text: String, seconds: float=3.0) -> void:
    if not is_instance_valid(_toast):return
    if _screen=="game":
        _toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
        _toast.offset_top=172;_toast.offset_bottom=286
    else:
        _toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
        _toast.offset_top=-124;_toast.offset_bottom=-26
    _toast.offset_left=-620;_toast.offset_right=620
    _toast_scope=_screen
    _toast.visible=true
    _toast.text=text
    _toast_time=maxf(seconds,.05)
    _toast.modulate.a=1.0

func update_hud(state: Dictionary) -> void:
    if not is_instance_valid(_hud):return
    _last_state=state
    var player: Dictionary=state.get("player",state)
    var mass:=int(player.get("mass",player.get("body_count",8)))
    var heat:=float(player.get("heat",100))
    var body: Array=player.get("body",state.get("plates",[]))
    _rosette.update_shape(body,mass,heat,int(state.get("selected_slot",-1)))
    _heat_label.text="%d / 8   ·   ЖАР %d"%[mass,roundi(heat)]
    var held:=0
    var returned:=0
    for p: Dictionary in state.get("plates",[]):
        if p.get("claim","world")=="player":
            if p.get("kind")=="support":held+=1
            elif p.get("kind") in ["flight","return","loose","lodged","collector"]:returned+=1
    _detail_label.text="ВНЕ ТЕЛА %d  ·  ОПОРЫ %d"%[returned,held] if returned+held>0 else (
        "ХРУПКОЕ ТЕЛО" if mass<=2 else ("ТЯЖЁЛЫЙ КОНТУР" if mass>=6 else "СВОБОДНЫЙ КОНТУР"))
    var room: Variant=state.get("room_name",state.get("room",""))
    if room is Dictionary:room=room.get("name","")
    var region: String=String(state.get("region_name",""))
    _room_label.text=(region+"  /  " if not region.is_empty() else "")+String(room)
    _hint.text=String(state.get("hint",""))

func show_credits(lines: Array) -> void:
    _screen="credits"
    _hud.hide()
    var col:=_frame(true,980)
    _title(col,"Тело из стекла","GLAZIER")
    var scroll:=ScrollContainer.new()
    scroll.custom_minimum_size=Vector2(820,525)
    col.add_child(scroll)
    var list:=VBoxContainer.new()
    list.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    scroll.add_child(list)
    for line: Variant in lines:
        var l:=_label(String(line),29,WHITE,true)
        l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
        l.custom_minimum_size.x=800
        list.add_child(l)
    var b:=_btn("Вернуться в мир",col,func():_emit("credits_done"))
    _focus_later(b)

func _process(delta: float) -> void:
    if _toast_time>0 and is_instance_valid(_toast):
        _toast.visible=(_toast_scope==_screen)
        _toast_time=maxf(0,_toast_time-delta)
        _toast.modulate.a=minf(1.0,_toast_time*3)
        if _toast_time<=0:_toast.text=""
