extends SceneTree
# Captures the same shipping main.tscn and HUD via ordinary menu/input; no state writes,
# no save injection, no debug room jump. Use an isolated XDG data dir for new-game QA.
var out:=""
var app:Node
func _initialize()->void:
    for s:String in OS.get_cmdline_user_args():
        if s.begins_with("--out="):out=s.substr(6)
    if out.is_empty():push_error("Pass -- --out=/absolute/evidence/folder");quit(2);return
    DirAccess.make_dir_recursive_absolute(out)
    call_deferred("_go")
func frames(n:int)->void:
    for i:int in n:await physics_frame
func snap(name:String)->void:
    await process_frame;await RenderingServer.frame_post_draw
    var image:=root.get_texture().get_image()
    if image.is_empty() or image.save_png(out.path_join(name+".png"))!=OK:
        push_error("Could not save actual main-scene capture: "+name)
        quit(2)
func _go()->void:
    app=load("res://game/main.tscn").instantiate();root.add_child(app)
    await frames(7);await snap("01-main-menu")
    app.ui.action.emit("new",true)
    await frames(18);await snap("02-hearth")
    Input.action_press("move_right");await frames(40);Input.action_release("move_right")
    await frames(3);Input.action_press("fire");await frames(1);Input.action_release("fire")
    await frames(7);await snap("03-in-flight")
    Input.action_press("jump");await frames(14);Input.action_release("jump")
    await snap("04-above-the-bench")
    await frames(36);Input.action_press("map");await frames(2);Input.action_release("map")
    await snap("05-map")
    print("MAIN CAPTURE room=",app.session.room_id," health=",app.session.ledger.body_count()," mode=",app.mode)
    app.audio.reset_session()
    await create_timer(.15,true,false,true).timeout
    app.queue_free()
    await process_frame
    quit()
