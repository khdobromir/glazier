extends SceneTree
## Replay a validated input-only campaign through the shipping session and main event
## handler. The UI orchestration is disabled only to prevent duplicate simulation;
## audio runs in real time. No teleports, damage injection, inventory edits or grants.
var trace_path := ""
var expected_boss_tick := 0
var verdict := 0
var app: Node
var stereo_peak := 0.0
var stereo_energy := 0.0
var mono_energy := 0.0
var n := 0
var chunks := {}
var counts := {}
var capture: AudioEffectCapture
var bus := 0
func _initialize() -> void:
    for s: String in OS.get_cmdline_user_args():
        if s.begins_with("--trace="):trace_path=s.substr(8)
    if trace_path.is_empty():push_error("Pass -- --trace=/path/to/campaign-report.json");quit(2);return
    call_deferred("_test")
func check(ok:bool,msg:String)->void:
    if not ok:push_error(msg);verdict=1
func dt(sec:float)->void:
    await create_timer(sec,true,false,true).timeout
func collect() -> void:
    if capture==null:return
    var m:=capture.get_frames_available()
    if m<=0:return
    var x:=capture.get_buffer(m)
    for v:Vector2 in x:
        stereo_peak=maxf(stereo_peak,maxf(absf(v.x),absf(v.y)))
        stereo_energy+=.5*v.length_squared()
        mono_energy+=pow(.5*(v.x+v.y),2.0)
    n+=x.size()
func store(key:String) -> void:
    collect()
    var rms:=sqrt(stereo_energy/maxi(1,n))
    var mono:=sqrt(mono_energy/maxi(1,n))
    chunks[key]={"frames":n,"peak_dbfs":linear_to_db(maxf(1e-8,stereo_peak)),
        "rms_dbfs":linear_to_db(maxf(1e-8,rms)),"mono_rms_dbfs":linear_to_db(maxf(1e-8,mono)),
        "mono_loss_db":linear_to_db(maxf(1e-8,mono/maxf(1e-8,rms)))}
    n=0;stereo_peak=0;stereo_energy=0;mono_energy=0
    capture.clear_buffer()
func _test()->void:
    var trace:Variant=JSON.parse_string(FileAccess.get_file_as_string(trace_path))
    if not (trace is Dictionary) or not trace.has("inputs") or not trace.has("events"):
        push_error("trace missing inputs/events");quit(2);return
    for e:Dictionary in trace.events:
        if e.get("kind")=="boss_defeated" and e.get("target")=="collector":
            expected_boss_tick=int(e.frame);break
    if expected_boss_tick<=0:push_error("trace must contain first boss victory");quit(2);return
    app=load("res://game/main.tscn").instantiate()
    root.add_child(app)
    await process_frame
    app.set_physics_process(false)
    app.set_process(false)
    app.ui.action.emit("new",true)
    app.audio.set_volumes(1.,1.,1.)
    await dt(.25)
    var s:GlazierSession=app.session
    capture=AudioEffectCapture.new();capture.buffer_length=1.5
    bus=AudioServer.get_bus_index(&"Master")
    AudioServer.add_bus_effect(bus,capture)
    var index:=AudioServer.get_bus_effect_count(bus)-1
    var frames:=0
    var stage:="walk"
    var combat_frame:=0
    var phase_seen:=false
    var defeated:=false
    var step_timer:=0
    for part:Dictionary in trace.inputs:
        if part.get("save_resume",false):
            if frames<expected_boss_tick:push_error("Unexpected reload before first-boss fixture");verdict=1
            break
        for i in int(part.get("ticks",0)):
            if defeated or frames>=expected_boss_tick+5:break
            frames+=1
            var command:Dictionary=part["cmd"].duplicate(true)
            if command.get("aim") is Array:
                var a: Array=command["aim"]
                command["aim"]=Vector2(float(a[0]),float(a[1]))
            s.tick(command)
            var events:=s.drain()
            for e:Dictionary in events:
                var k:=String(e.get("kind",""))
                counts[k]=int(counts.get(k,0))+1
                if k=="boss_phase" and e.get("target")=="collector":phase_seen=true
                if k=="boss_defeated" and e.get("target")=="collector":defeated=true
            app._handle_events(events)
            var state:=s.view_state()
            var boss:=String(state.get("boss",""))
            var fighting:=0.0
            for actor:Dictionary in state.get("actors",[]):
                var p:Vector2=actor.get("pos",Vector2.ZERO)
                if p.distance_to(s.player.pos)<6.0:fighting=.65
            app.audio.set_combat(fighting,boss if not state.get("arena_open",false) else "")
            app.audio.set_body_profile(state.player.body)
            # Same mass buckets and cadence as the root, never drives game state.
            step_timer+=1
            if s.player.grounded and absf(s.player.vel.x)>.9 and step_timer>=17:
                step_timer=0
                var mass:=s.ledger.body_count()
                app.audio.event("step_light" if mass<=3 else ("step_heavy" if mass>=6 else "step_mid"),s.player.pos.x,s.player.pos.x)
            if boss=="collector" and stage=="walk":
                stage="music_on";store("approach");combat_frame=frames
            elif stage=="music_on" and phase_seen:
                store("boss_music_on")
                app.audio.set_volumes(0.,1.,1.)
                stage="music_off"
            if frames%10==0:collect()
            await physics_frame
        if defeated or frames>=expected_boss_tick+5:break
    store("boss_music_off")
    check(defeated and phase_seen,"replayed actual Collector victory and phase")
    check(combat_frame>0 and chunks.has("boss_music_on"),"actual boss music state")
    for k:String in ["telegraph","strike","enemy_hit","boss_phase","boss_defeated"]:
        check(int(counts.get(k,0))>0,"committed "+k+" cue")
    for label:String in ["boss_music_on","boss_music_off"]:
        if not chunks.has(label):continue
        var row:Dictionary=chunks[label]
        check(int(row.frames)>32000 and float(row.peak_dbfs)<-0.01 and float(row.rms_dbfs)>-55 and float(row.mono_loss_db)>-5.0,label+" clipping/silence/mono")
    check(AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Music")),"real music mute")
    check(app.audio._sfx_cache.has("sfx/telegraph_01.wav"),"real telegraph cue delivered")
    check(app.audio._sfx_cache.has("sfx/hit_01.wav"),"enemy impact cue delivered")
    print("ACTUAL BOSS MIX ",JSON.stringify({"report":chunks,"event_counts":counts,"frames":frames,"room":s.room_id,"defeated":defeated}))
    AudioServer.remove_bus_effect(bus,index)
    app.audio.reset_session();await dt(.15)
    app.queue_free();await dt(.15)
    quit(verdict)
