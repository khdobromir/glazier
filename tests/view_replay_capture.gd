extends SceneTree
# Replay UI-free normalized commands from a real QA run into the shipping session
# (not into a mock). Off-screen ticks need no image readback. The clip covers its
# exact simulation interval; every sampled frame comes from main.tscn and the real HUD.
const Session=preload("res://game/session.gd")
var app:Node
var target:Dictionary
var out:=""
var step_index:=0
var snaps:Dictionary={}
var witness:Array=[]
var event_trace:Array=[]
var start_clip:=-1
var frames_in_clip:=0
var collected:Array=[]
var room_ticks:=0
var previous_room:=""
var failures:=PackedStringArray()
var group_idx:=0
var at_tick:=0
var clip_room:="garden.pruning"
var clip_length:=480
var clip_stride:=3
var clip_w:=1280
var clip_h:=720
var note_age:=0.
var previous_hp:Dictionary={}
var pending_boss_hit:=false

func arg(k:String,fall:String)->String:
    for s:String in OS.get_cmdline_user_args():
        if s.begins_with("--"+k+"="):return s.substr(k.length()+3)
    return fall
func _initialize()->void:
    out=arg("out","");var path:=arg("trace","")
    if path.is_empty() or out.is_empty():push_error("Pass -- --trace=/path/qa.json --out=/path/capture");quit(2);return
    target=JSON.parse_string(FileAccess.get_file_as_string(path))
    if not target.has("inputs") or target.inputs.is_empty():push_error("Run has no input commands");quit(2);return
    clip_room=arg("clip-room","garden.pruning");clip_stride=clampi(int(arg("stride","3")),1,6)
    clip_length=clampi(int(arg("ticks","480")),60,600)
    DirAccess.make_dir_recursive_absolute(out.path_join("motion"))
    call_deferred("_start")
func _start()->void:
    app=load("res://game/main.tscn").instantiate();root.add_child(app)
    await process_frame
    app.ui.action.emit("new",true)
    app.set_physics_process(false);app.set_process(false);app.ui.set_process(false)
    if not app.session.active:push_error("New did not enter the game");quit(2);return
    process_frame.connect(_drive)

func record_snap(tag:String,why:String,img:Image)->void:
    var file:=out.path_join(tag+".png")
    if img.save_png(file)!=OK:failures.append("Cannot write "+file)
    snaps[tag]={"room":app.session.room_id,"tick":step_index,"mass":app.session.ledger.body_count(),"reason":why}
    print("SAMPLE ",tag," ",snaps[tag])

func flags_true()->Array:
    var f:Array=[]
    for k:Variant in app.session.flags:
        if app.session.flags[k]:f.append(k)
    f.sort();return f

func tick(c:Dictionary)->void:
    app.ui._process(1./60.)
    app.session.tick(c)
    step_index+=1
    var events:Array=app.session.drain()
    var in_room:String=app.session.room_id
    if in_room!=previous_room:
        room_ticks=0;previous_room=in_room;previous_hp.clear()
        witness.append({"tick":step_index,"room":in_room})
        # Same new room nodes as production; do not model or move game entities here.
        app.view.enter_room(app.session.room_data);app.last_room=in_room
        app.ui.show_message(str(app.session.room_data.name),2.)
    room_ticks+=1
    if in_room==clip_room and start_clip<0 and room_ticks>=35:start_clip=step_index
    var in_clip:=start_clip>=0 and step_index>=start_clip and step_index<start_clip+clip_length
    if in_clip:
        for ev:Dictionary in events:
            var record:Dictionary={"tick":step_index-start_clip,"kind":str(ev.get("kind",""))}
            if ev.has("id"):record.id=str(ev.id)
            if ev.has("new"):record.to=str(ev.new)
            if ev.has("position"):record.position=[ev.position.x,ev.position.y]
            event_trace.append(record)
        collected.append_array(events)
    var actors:Array=app.session.chamber.view().get("actors",[])
    for a:Dictionary in actors:
        if not bool(a.get("boss",false)):continue
        var prev:float=previous_hp.get(str(a.id),a.max_hp)
        if float(a.hp)<prev:pending_boss_hit=true
        previous_hp[str(a.id)]=float(a.hp)

func tags_for_tick()->Dictionary:
    var d:Dictionary={}
    var rid:String=app.session.room_id;var region:String=app.session.room_data.region
    if not snaps.has("01-copper") and rid=="court.hearth" and room_ticks>=50:d["01-copper"]="First court; ordinary movement."
    if not snaps.has("02-garden") and rid=="garden.iris" and room_ticks>=35:d["02-garden"]="Iris hall with a live mantis."
    if not snaps.has("03-tide") and rid in ["tide.trough","tide.skims","tide.gallery"] and room_ticks>=35:d["03-tide"]="Tide route, live moving player."
    if not snaps.has("04-choir") and rid in ["choir.bell","choir.loft"] and room_ticks>=58:d["04-choir"]="Cathedral, route actually reached."
    if not snaps.has("05-white") and rid in ["white.tongs","white.die"] and room_ticks>=55:d["05-white"]="White foundry reached on the same save."
    if not snaps.has("06-one-plate") and app.session.ledger.body_count()==1:d["06-one-plate"]="Exactly one slotted protective pane in the real ledger."
    if not snaps.has("07-boss-contact") and pending_boss_hit:d["07-boss-contact"]="A simulated boss HP decrement on this tick."
    if not snaps.has("08-fused-support"):
        for e:Dictionary in app.session.ledger.view(rid):
            if str(e.kind)=="support" and room_ticks>10:d["08-fused-support"]="Actual welded support with its persistent ID.";break
    return d

func _drive()->void:
    process_frame.disconnect(_drive)
    var work:=0
    while group_idx<target.inputs.size() and work<480:
        var g:Dictionary=target.inputs[group_idx]
        if bool(g.get("save_resume",false)):
            if not app.session.save():failures.append("Save rejected")
            var n:=Session.new();n.setup(app.world,"user://body-of-glass.save")
            if not n.resume(n.load_available()):failures.append("Restore rejected")
            app.session=n;group_idx+=1;at_tick=0;continue
        var c:Dictionary=(g.cmd as Dictionary).duplicate()
        if c.get("aim") is Array:c.aim=Vector2(float(c.aim[0]),float(c.aim[1]))
        tick(c);work+=1;at_tick+=1
        if at_tick>=int(g.ticks):group_idx+=1;at_tick=0
        var tags:=tags_for_tick()
        pending_boss_hit=false
        var segment:=start_clip>=0 and step_index>=start_clip and step_index<start_clip+clip_length
        var capture_motion:=segment and (step_index-start_clip)%clip_stride==0
        if tags.is_empty() and not capture_motion:continue
        # The source command timings are 60Hz. Only the presentation cadence is decimated.
        app.effects=collected.duplicate();collected.clear()
        app._process(float(clip_stride)/60.)
        await RenderingServer.frame_post_draw
        var image:=root.get_texture().get_image()
        if image.is_empty():failures.append("Empty render target");break
        for tag:String in tags:record_snap(tag,tags[tag],image)
        if capture_motion:
            var reduced:=image.duplicate() as Image
            reduced.resize(clip_w,clip_h,Image.INTERPOLATE_LANCZOS)
            reduced.save_png(out.path_join("motion/f%04d.png"%frames_in_clip));frames_in_clip+=1
        break
    if group_idx>=target.inputs.size() or not failures.is_empty():
        await finish()
    else:process_frame.connect(_drive)

func finish()->void:
    var same:bool=app.session.room_id==target.room and app.session.flags==target.flags and app.session.ending==target.ending and step_index==int(target.frames)
    var f:=FileAccess.open(out.path_join("chronicle.json"),FileAccess.WRITE)
    f.store_string(JSON.stringify({"source_status":target.status,"end_state_matches":same,"room":app.session.room_id,"flags":flags_true(),"frames":step_index,"samples":snaps,"journey":witness,"clip":{"room":clip_room,"start_tick":start_clip,"fps":60./clip_stride,"frames":frames_in_clip,"events":event_trace},"notes":failures}, "  "))
    f.close()
    print("REPLAY CAPTURE ",snaps.size()," stills, ",frames_in_clip," animation frames, end match ",same," after ",step_index)
    app.audio.reset_session();await create_timer(.15,true,false,true).timeout
    app.queue_free();await process_frame
    quit(0 if same and failures.is_empty() else 1)
