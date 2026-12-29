class_name GlazierBenchmark
extends Node
## Opt-in performance-only driver. Uses the shipping game render/view, ledger,
## room and controller. Fixture jumps and injected decorative burst events
## are deliberately NOT used as campaign-completion evidence.
const DEFAULT_WIDTH: int = 1920
const DEFAULT_HEIGHT: int = 1080
const FRAME_BUDGET_MS: float = 1000.0 / 60.0
const TRAVEL: Array[String] = [
    "court.bench", "garden.iris", "tide.trough", "choir.lung", "white.mark",
    "garden.pruning", "tide.lockhouse", "choir.bell", "white.die"]
var session: GlazierSession
var view: GlazierView
var audio: GlazierAudio
var ui: GlazierUI
var report_path: String = ""
var cap: int = 0
var quality: int = 1
var requested_size: Vector2i = Vector2i(DEFAULT_WIDTH,DEFAULT_HEIGHT)
var quick: bool = false
var long: bool = false
var phases: Array[Dictionary] = []
var results: Array[Dictionary] = []
var metadata: Dictionary = {}
var current: Dictionary = {}
var phase_index: int = -1
var phase_tick: int = 0
var measure_tick: int = 0
var warm_frames: int = 0
var warm_limit: int = 60
var minimum_ticks: int = 480
var minimum_frames: int = 240
var operations: int = 0
var target_operations: int = 0
var interval: int = 60
var travel_index: int = 0
var rendered_at_start: int = 0
var last_frame_stamp: int = 0
var start_stamp: int = 0
var step_timer: float = 0.0
var stop_requested: bool = false
var started: bool = false
var effects: Array = []
var frame_ms: Array[float] = []
var view_ms: Array[float] = []
var process_ms: Array[float] = []
var physics_ms: Array[float] = []
var draws: Array[float] = []
var primitives: Array[float] = []
var objects_rendered: Array[float] = []
var operation_ms: Array[float] = []
var rss_start: int = 0
var rss_peak: int = 0
var rss_end: int = 0
var nodes_start: int = 0
var peak_nodes: int = 0
var nodes_end: int = 0
var resource_start: int = 0
var peak_resources: int = 0
var resource_end: int = 0
var counters: Dictionary = {}
var simulated_shatter: int = 0
var max_live_bursts: int = 0
var max_live_chips: int = 0
var local_error: String = ""
var memory_samples: Array[Dictionary] = []
var clock_ticks_hz: int = 0
var cpu_begin_ticks: int = -1
var cpu_end_ticks: int = -1
var gpu_paths: Array[String] = []
var gpu_devices: Dictionary = {}

static func temporary_save_path() -> String:
    return "user://benchmark/run-%d-%d/body-of-glass.save" % [OS.get_process_id(),Time.get_ticks_usec()]

static func valid_new_fixture_path(path: String) -> bool:
    var dedicated: String=ProjectSettings.globalize_path("user://benchmark/").simplify_path()
    if not dedicated.ends_with("/"):dedicated+="/"
    var owned: String=ProjectSettings.globalize_path(path).simplify_path()
    return owned.begins_with(dedicated) and owned.get_base_dir()!=dedicated.trim_suffix("/") and not FileAccess.file_exists(owned) and not FileAccess.file_exists(owned+".bak")

func setup(s: GlazierSession,v: GlazierView,a: GlazierAudio,u: GlazierUI) -> void:
    session=s
    view=v
    audio=a
    ui=u
    set_process(false)
    set_physics_process(false)

func _option(argument: String,prefix: String) -> String:
    return argument.substr(prefix.length())

func _error(message: String) -> void:
    if stop_requested: return
    local_error=message
    stop_requested=true
    push_error("Glazier benchmark: "+message)
    set_process(false)
    set_physics_process(false)
    _write_report()
    _shutdown(2)

func _shutdown(code: int) -> void:
    # Let the audio mixer release active AudioStreamPlayback references
    # after measurements end, just like the normal game's graceful quit.
    if audio!=null:
        audio.reset_session()
        await get_tree().create_timer(.20,true,false,true).timeout
    get_tree().quit(code)

func start(args: PackedStringArray) -> void:
    if started or session==null or view==null or audio==null or ui==null:
        _error("benchmark improperly initialized")
        return
    for argument: String in args:
        if argument=="--bench-quick": quick=true
        elif argument=="--bench-long": long=true
        elif argument.begins_with("--bench-report="): report_path=_option(argument,"--bench-report=")
        elif argument.begins_with("--bench-cap="):
            var c: String = _option(argument,"--bench-cap=")
            if not c.is_valid_int() or not int(c) in [0,60]: _error("--bench-cap=0 or 60");return
            cap=int(c)
        elif argument.begins_with("--bench-quality="):
            var q: String = _option(argument,"--bench-quality=")
            if not q.is_valid_int() or not int(q) in [0,1,2]: _error("--bench-quality=0..2");return
            quality=int(q)
        elif argument.begins_with("--bench-size="):
            var wh: PackedStringArray = _option(argument,"--bench-size=").split("x")
            if wh.size()!=2 or not wh[0].is_valid_int() or not wh[1].is_valid_int(): _error("--bench-size=1920x1080");return
            requested_size=Vector2i(int(wh[0]),int(wh[1]))
            if requested_size.x<320 or requested_size.x>3840 or requested_size.y<180 or requested_size.y>2160 or requested_size.x*9!=requested_size.y*16:
                _error("size must be 16:9 from 320x180 to 3840x2160");return
        elif argument.begins_with("--bench-"):
            _error("unknown benchmark option "+argument);return
    if report_path.is_empty():
        report_path=OS.get_user_data_dir().path_join("benchmark").path_join("report-%d-%d.json"%[OS.get_process_id(),Time.get_unix_time_from_system()])
    report_path=ProjectSettings.globalize_path(report_path)
    if not report_path.is_absolute_path() or not report_path.ends_with(".json"):
        _error("absolute .json report filename required");return
    var owned: String = session.store.path.simplify_path()
    if not valid_new_fixture_path(owned):
        _error("requires new unique user://benchmark/<run>/body-of-glass.save; will not overwrite a normal or existing save")
        return
    if report_path.simplify_path()==owned or report_path.simplify_path()==owned+".bak":
        _error("report filename collides with temporary save");return
    if DirAccess.make_dir_recursive_absolute(owned.get_base_dir())!=OK:
        _error("unable to create dedicated fixture directory");return
    if DisplayServer.get_name()!="headless":
        DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
        DisplayServer.window_set_size(requested_size)
        # Controlled cap, separate from display refresh/VSync. A renderer with
        # compositor throttling may still be capped despite this request.
        DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
    Engine.max_fps=cap if cap!=0 else (120 if DisplayServer.get_name()=="headless" else 0)
    OS.low_processor_usage_mode=false
    view.set_quality(quality)
    audio.set_paused(false)
    ui.show_game()
    warm_limit=12 if quick else 60
    minimum_ticks=48 if quick else 480
    minimum_frames=48 if quick else 240
    interval=16 if quick else 60
    phases=[
        {"name":"normal_play","room":"court.hopper"},
        {"name":"greenhouse","room":"garden.iris"},
        {"name":"boss_gardener","room":"garden.pruning"},
        {"name":"boss_last_form","room":"white.die"},
        {"name":"destruction_burst","room":"garden.pruning"},
        {"name":"transitions","room":"court.bench","ops":4 if quick else 12},
        {"name":"reloads","room":"choir.lung","ops":3 if quick else 8}]
    if long:
        phases.append({"name":"long_streaming","room":"court.bench","ops":100})
    if OS.get_name()=="Linux":
        var info: Array = []
        if OS.execute("getconf",["CLK_TCK"],info,true)==0 and not info.is_empty():
            clock_ticks_hz=int(str(info[0]).strip_edges())
        var drm: DirAccess=DirAccess.open("/sys/class/drm")
        if drm:
            for card: String in drm.get_directories():
                if not card.begins_with("card") or not card.substr(4).is_valid_int():continue
                var path: String="/sys/class/drm/"+card+"/device"
                if FileAccess.file_exists(path+"/gpu_busy_percent"):
                    gpu_paths.append(path)
                    gpu_devices[path]={"vendor":_read_small(path+"/vendor").strip_edges(),"device":_read_small(path+"/device").strip_edges()}
    metadata=_environment()
    metadata["save_isolation"]=true
    started=true
    set_physics_process(true)
    set_process(true)
    _begin_next()

func _environment() -> Dictionary:
    return {
        "godot":Engine.get_version_info(),
        "feature_release":OS.has_feature("release"),
        "os":OS.get_name(),"cpu":OS.get_processor_name(),"logical_processors":OS.get_processor_count(),
        "renderer":RenderingServer.get_current_rendering_method(),
        "rendering_driver":RenderingServer.get_current_rendering_driver_name(),
        "adapter":RenderingServer.get_video_adapter_name(),
        "adapter_vendor":RenderingServer.get_video_adapter_vendor(),
        "adapter_api":RenderingServer.get_video_adapter_api_version(),
        "device_type":int(RenderingServer.get_video_adapter_type()),
        "display_server":DisplayServer.get_name(),
        "requested_resolution":[requested_size.x,requested_size.y],
        "effective_engine_max_fps":Engine.max_fps,
        "requested_cap":cap,"vsync":"disabled by harness",
        "nominal_physics_hz":Engine.physics_ticks_per_second,
        "quality":quality,"quick":quick,"long":long,
        "audio_driver":AudioServer.get_driver_name(),
        "screen_refresh_hz":DisplayServer.screen_get_refresh_rate() if DisplayServer.get_name()!="headless" else -1.0,
        "cpu_clock_ticks_hz":clock_ticks_hz,"sysfs_gpu_devices":gpu_devices,
        "mesa_worker_hint":OS.get_environment("LP_NUM_THREADS"),
        "force_software_gl":OS.get_environment("LIBGL_ALWAYS_SOFTWARE")=="1",
        "vulkan_icd_override_present":OS.has_environment("VK_DRIVER_FILES"),
        
        "world_revision":session.world.get("revision",""),
        "algorithm":"wall-clock elapsed between adjacent processed/drawn frame callbacks; includes scheduling, normal physics and previous rendering submission; not a GPU fence/timestamp measurement",
        "notes":["fixture entry bypasses progression only in this isolated benchmark","destruction_burst injects bounded decorative shatter events through the actual view pipeline in addition to live gameplay; no ledger plate minting","no target Vega 7 claim unless adapter actually measured there","headless without renderer is CPU-only smoke and cannot establish rendered performance","capped mode uses engine max_fps=60 with vsync disabled; report compositor/display limits separately"]
    }

func _resolution() -> Dictionary:
    var actual: Vector2i = get_viewport().get_texture().get_size()
    var visible: Vector2 = get_viewport().get_visible_rect().size
    var scale: float = get_viewport().scaling_3d_scale
    var window: Vector2i = DisplayServer.window_get_size() if DisplayServer.get_name()!="headless" else Vector2i.ZERO
    return {"window":[window.x,window.y],
        "viewport_texture":[actual.x,actual.y],"logical_view":[visible.x,visible.y],"scaling_3d":scale,
        "nominal_internal_3d":[roundi(actual.x*scale),roundi(actual.y*scale)]}

static func _read_small(path: String) -> String:
    var proc: FileAccess=FileAccess.open(path,FileAccess.READ)
    if proc==null:return ""
    # procfs/sysfs may advertise size 0, so get_file_as_string can return nothing.
    return proc.get_buffer(16384).get_string_from_utf8()

func _rss() -> int:
    if OS.get_name()!="Linux":return -1
    var t: String=_read_small("/proc/self/status")
    for line: String in t.split("\n",false):
        if line.begins_with("VmRSS:"):
            return int(line.trim_prefix("VmRSS:").strip_edges().split(" ",false)[0])
    return -1

func _cpu_ticks() -> int:
    if clock_ticks_hz<=0:return -1
    var raw: String=_read_small("/proc/self/stat")
    var tail: int=raw.rfind(")")
    if tail<0:return -1
    # After the parenthesized comm (which may contain spaces), fields start
    # with state #3; utime, stime are the next indices 11 and 12.
    var fields: PackedStringArray=raw.substr(tail+1).strip_edges().split(" ",false)
    if fields.size()<=12:return -1
    return int(fields[11])+int(fields[12])

func _memory() -> void:
    rss_end=_rss()
    rss_peak=maxi(rss_peak,rss_end)
    nodes_end=int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
    peak_nodes=maxi(peak_nodes,nodes_end)
    resource_end=int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))
    peak_resources=maxi(peak_resources,resource_end)
    if rss_start < 0: rss_start=rss_end
    if nodes_start==0: nodes_start=nodes_end
    if resource_start==0: resource_start=resource_end
    cpu_end_ticks=_cpu_ticks()
    if cpu_begin_ticks<0:cpu_begin_ticks=cpu_end_ticks
    var gpu: Dictionary={}
    for path: String in gpu_paths:
        var value: String=_read_small(path+"/gpu_busy_percent").strip_edges()
        if value.is_valid_int():gpu[path]=clampi(int(value),0,100)
    memory_samples.append({"elapsed_seconds":float(Time.get_ticks_usec()-start_stamp)/1000000.0,
        "simulated_ticks":measure_tick,"operations":operations,"rss_kib":rss_end,"nodes":nodes_end,
        "resources":resource_end,"cpu_ticks":cpu_end_ticks,"sysfs_gpu_percent":gpu})

func _point(value: Variant) -> Vector2:
    if value is Vector2: return value
    if value is Array and value.size()>=2:return Vector2(float(value[0]),float(value[1]))
    return Vector2.ZERO

func _feet(room: Dictionary,middle: bool) -> Vector2:
    if not middle: return _point(room.spawn)
    var x: float = float(room.size[0])*.57
    var best: Vector2 = _point(room.spawn)
    var distance: float = INF
    for i: int in range(int(room.floorCount)):
        var v: Array = room.solids[i]
        if float(v[1])>=0.0: continue
        var here: Vector2 = Vector2(clampf(x,float(v[0])+.42,float(v[0])+float(v[2])-.42),float(v[1])+float(v[3]))
        if absf(here.x-x)<distance:
            best=here
            distance=absf(here.x-x)
    return best

func _room_enter(id: String,wall_clock_op: bool) -> void:
    if not session.rooms.has(id):
        _error("missing fixture "+id);return
    var t0: int = Time.get_ticks_usec()
    session._enter(id,_feet(session.rooms[id],true),wall_clock_op)
    _drain()
    if wall_clock_op:
        operation_ms.append(float(Time.get_ticks_usec()-t0)/1000.0)
    if not session.save_error.is_empty():
        _error("fixture transition save: "+session.save_error)

func _drain() -> void:
    for event: Dictionary in session.drain():
        var kind: String = str(event.get("kind",""))
        counters[kind]=int(counters.get(kind,0))+1
        var at: Vector2 = _point(event.get("position",Vector2.ZERO))
        if kind=="room_entered":
            # Room reload must also reconstruct the same production scene;
            # never benchmark only stale assets with a different game state.
            view.enter_room(session.room_data)
            audio.set_region(str(session.room_data.region))
            ui.show_message(str(session.room_data.name),2.0)
            effects.clear()
        elif kind=="plate_moved":
            var transition: String = str(event.get("new",""))
            var cue: String = str({"flight":"launch","return":"recall","lodged":"lodge","body":"catch","fixture":"exchange","support":"weld"}.get(transition,""))
            if not cue.is_empty(): audio.event(cue,at.x,session.player.pos.x,str(event.get("id","")))
        else:
            audio.event(kind,at.x,session.player.pos.x,str(event.get("id","")))
        effects.append(event)

func _begin_next() -> void:
    if stop_requested:return
    phase_index+=1
    if phase_index>=phases.size():
        stop_requested=true
        set_physics_process(false)
        set_process(false)
        metadata["resolution_final"]=_resolution()
        metadata["actual_drawn_frames"]=Engine.get_frames_drawn()-int(metadata.get("drawn_frames_initial",0))
        metadata["render_measurements_valid"]=DisplayServer.get_name()!="headless" and int(metadata["actual_drawn_frames"])>0
        _write_report()
        _shutdown(0 if local_error.is_empty() else 2)
        return
    current=phases[phase_index]
    phase_tick=0
    measure_tick=0
    warm_frames=0
    step_timer=0
    operations=0
    target_operations=int(current.get("ops",0))
    travel_index=0
    last_frame_stamp=0
    frame_ms.clear();view_ms.clear();process_ms.clear();physics_ms.clear()
    draws.clear();primitives.clear();objects_rendered.clear();operation_ms.clear()
    rss_start=-1;rss_peak=-1;rss_end=-1
    nodes_start=0;peak_nodes=0;nodes_end=0
    resource_start=0;peak_resources=0;resource_end=0
    cpu_begin_ticks=-1;cpu_end_ticks=-1;memory_samples.clear()
    counters.clear();effects.clear()
    simulated_shatter=0;max_live_bursts=0;max_live_chips=0
    # Fresh fixture state + all legal abilities; do not unlock/modify live
    # player save. Bosses remain undefeated and retain actual scripted AI.
    var start_open: int = Time.get_ticks_usec()
    session.new_game()
    for a: Dictionary in session.world.abilities:session.flags[str(a.id)]=true
    session._sync_abilities()
    session.drain()
    _room_enter(str(current.room),false)
    if stop_requested:return
    session.safe=session.snapshot()
    if not session.save():
        _error("fixture initial save: "+session.save_error);return
    session.drain()
    current["cold_fixture_ms"]=float(Time.get_ticks_usec()-start_open)/1000.0
    if phase_index==0:
        metadata["drawn_frames_initial"]=Engine.get_frames_drawn()
        metadata["resolution_initial"]=_resolution()
        metadata["engine_start_to_first_fixture_setup_ms"]=Time.get_ticks_msec()
    print("BENCH starting ",current.name," fixture=",session.room_id)

func _command() -> Dictionary:
    var target: Vector2 = session.player.pos+Vector2.RIGHT
    var best: float = INF
    var boxes: Dictionary = session.chamber.actor_boxes()
    var ids: Array = boxes.keys()
    ids.sort()
    for id: String in ids:
        var r: Rect2=boxes[id]
        var diff: float = r.get_center().distance_to(session.player.pos)
        if diff<best:
            best=diff;target=r.get_center()
    var direction: float = 1.0 if (phase_tick/75)%2==0 else -1.0
    var aim: Vector2 = (target-session.player.pos-Vector2(0,.82)).normalized()
    if absf(aim.x)<.001 and absf(aim.y)<.001:aim=Vector2(direction,0)
    if best<5.4:
        var d: float = target.x-session.player.pos.x
        direction = signf(d) if absf(d)>1.1 else -signf(d)
    if session.player.pos.x<1.6: direction=1
    if session.player.pos.x>float(session.room_data.size[0])-1.6:direction=-1
    return {"move":direction,"aim":aim,"jump_pressed":phase_tick%79==0,"jump_held":phase_tick%79<37,
        "dash_pressed":phase_tick%113==15,"attack_pressed":phase_tick%27==1,"attack_held":phase_tick%27>=1 and phase_tick%27<=8,
        "shot_pressed":phase_tick%49==6,"recall_pressed":phase_tick%49==32,"heat_pressed":phase_tick%91==44}

func _reload() -> void:
    var t0: int = Time.get_ticks_usec()
    var bundle: Dictionary = session.load_available()
    if not session.resume(bundle):
        _error("actual resume fixture rejected, status="+str(bundle.get("status","")));return
    _drain()
    operation_ms.append(float(Time.get_ticks_usec()-t0)/1000.0)

func _physics_process(_dt: float) -> void:
    if stop_requested or current.is_empty():return
    phase_tick+=1
    var measured: bool = warm_frames>=warm_limit
    if measured: measure_tick+=1
    session.tick(_command())
    _drain()
    if not session.save_error.is_empty():
        _error("fixture tick: "+session.save_error);return
    var name: String = current.name
    if name=="destruction_burst" and phase_tick%16==3:
        # Shape-identical real production particle geometry over ordinary
        # boss play. Three non-ledger destruction messages per pulse keep
        # several MultiMeshes alive, bounded by the runtime's own limiter.
        for i: int in range(3):
            var at: Vector2=session.player.pos+Vector2((i-1)*1.24,.5+.18*i)
            effects.append({"kind":"shatter","position":at,"tick":session.active_ticks,"id":"benchmark_ornament_%d"%i})
            if measured: simulated_shatter+=1
    if measured and operations<target_operations and measure_tick%interval==0:
        if name=="reloads":
            _reload()
        elif name in ["transitions","long_streaming"]:
            travel_index=(travel_index+1)%TRAVEL.size()
            _room_enter(TRAVEL[travel_index],true)
        if stop_requested:return
        operations+=1
    step_timer+=1.0/60.0
    if session.player.grounded and absf(session.player.vel.x)>.9 and step_timer>.28:
        step_timer=0
        var mass: int=session.ledger.body_count()
        audio.event("step_light" if mass<=3 else ("step_heavy" if mass>=6 else "step_mid"),session.player.pos.x,session.player.pos.x)
    var state: Dictionary=session.view_state()
    audio.set_body_profile(state.player.body)
    var threat: float=0.0
    for actor: Dictionary in state.get("actors",[]):
        if _point(actor.get("pos",Vector2.ZERO)).distance_to(session.player.pos)<6.0: threat=maxf(threat,.65)
    audio.set_combat(threat,str(state.get("boss","")))

func _process(delta: float) -> void:
    if stop_requested or current.is_empty():return
    var now: int=Time.get_ticks_usec()
    var measured: bool=warm_frames>=warm_limit and last_frame_stamp!=0
    if measured:
        frame_ms.append(float(now-last_frame_stamp)/1000.0)
        process_ms.append(float(Performance.get_monitor(Performance.TIME_PROCESS))*1000.0)
        physics_ms.append(float(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS))*1000.0)
        draws.append(float(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
        primitives.append(float(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
        objects_rendered.append(float(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)))
    last_frame_stamp=now
    var t0: int=Time.get_ticks_usec()
    var state: Dictionary=session.view_state()
    state["effects"]=effects;effects=[]
    state["room_name"]=str(session.room_data.name)
    state["region_name"]=""
    for region: Dictionary in session.world.regions:
        if region.id==session.room_data.region:state["region_name"]=str(region.name);break
    state["hint"]=""
    if not state.options.is_empty():
        var interaction: Dictionary=state.options.front()
        state.hint="F  "+str(interaction.get("name",interaction.get("text",interaction.get("kind",""))))
    state["look"]=0.0;state["shake"]=.4;state["flashes"]=.6
    view.render_frame(state,delta)
    ui.update_hud(state)
    if phase_index==0 and warm_frames==0:
        metadata["engine_start_to_first_processed_view_ms"]=Time.get_ticks_msec()
    if measured:
        view_ms.append(float(Time.get_ticks_usec()-t0)/1000.0)
        if frame_ms.size()==1 or frame_ms.size()%30==0:_memory()
        if view.objects!=null:
            var burst_count: int=view.objects.bursts.size()
            max_live_bursts=maxi(max_live_bursts,burst_count)
            var chips: int=0
            for b: Dictionary in view.objects.bursts:
                var mm: MultiMeshInstance3D=b.chips
                chips+=mm.multimesh.instance_count
            max_live_chips=maxi(max_live_chips,chips)
    else:
        warm_frames+=1
        if warm_frames==warm_limit:
            rendered_at_start=Engine.get_frames_drawn()
            start_stamp=Time.get_ticks_usec()
            _memory()
    if measured and frame_ms.size()>=minimum_frames and measure_tick>=minimum_ticks and operations>=target_operations:
        _complete()

static func distribution(values: Array[float]) -> Dictionary:
    if values.is_empty(): return {"count":0}
    var ordered: Array[float] = values.duplicate()
    ordered.sort()
    var n: int=ordered.size()
    return {"count":n,"p50":ordered[maxi(0,ceili(n*.5)-1)],"p95":ordered[maxi(0,ceili(n*.95)-1)],
        "p99":ordered[maxi(0,ceili(n*.99)-1)],"max":ordered.back(),"mean":float(ordered.reduce(func(a:float,b:float)->float:return a+b,0.0))/n}

func _complete() -> void:
    _memory()
    var misses: int=0
    var severe: int=0
    for dt: float in frame_ms:
        if dt>FRAME_BUDGET_MS:misses+=1
        if dt>2.0*FRAME_BUDGET_MS:severe+=1
    var elapsed: float=float(Time.get_ticks_usec()-start_stamp)/1000000.0
    var cpu_seconds: float=-1.0
    if cpu_begin_ticks>=0 and cpu_end_ticks>=cpu_begin_ticks and clock_ticks_hz>0:
        cpu_seconds=float(cpu_end_ticks-cpu_begin_ticks)/float(clock_ticks_hz)
    var summary: Dictionary={
        "name":current.name,"fixture":current.room,"cold_fixture_ms":current.cold_fixture_ms,
        "elapsed_seconds":elapsed,
        "process_cpu_seconds":cpu_seconds,
        "process_cpu_core_equivalents":cpu_seconds/elapsed if cpu_seconds>=0.0 and elapsed>0.0 else -1.0,
        "memory_samples":memory_samples.duplicate(true),
        "simulated_ticks":measure_tick,"drawn_frames":Engine.get_frames_drawn()-rendered_at_start,
        "frame_ms":distribution(frame_ms),"view_hud_script_ms":distribution(view_ms),"godot_process_ms":distribution(process_ms),
        "godot_physics_ms":distribution(physics_ms),"draw_calls":distribution(draws),"primitives":distribution(primitives),"rendered_objects":distribution(objects_rendered),
        "frames_over_16_67":misses,"fraction_over_16_67":float(misses)/frame_ms.size(),"fraction_over_33_33":float(severe)/frame_ms.size(),
        "current_resolution":_resolution(),"rss_kib":{"start":rss_start,"end":rss_end,"peak_sampled":rss_peak},
        "nodes":{"start":nodes_start,"end":nodes_end,"peak_sampled":peak_nodes},
        "resources":{"start":resource_start,"end":resource_end,"peak_sampled":peak_resources},
        "video_bytes":int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)),
        "completed_transition_or_reload_ops":operations,"operation_ms":distribution(operation_ms),
        "all_phase_event_counts_including_warmup":counters.duplicate(),
        "injected_measured_shatter_events":simulated_shatter,"observed_max_particle_bursts":max_live_bursts,"observed_max_decorative_chips":max_live_chips,
        "raw_frame_ms":frame_ms.duplicate()}
    results.append(summary)
    print("BENCH ",current.name," frame(ms) p50/p95/p99=",snappedf(float(summary.frame_ms.p50),.01),"/",snappedf(float(summary.frame_ms.p95),.01),"/",snappedf(float(summary.frame_ms.p99),.01),
        " >16.67=",snappedf(float(summary.fraction_over_16_67)*100,.1),"% draw=",summary.draw_calls.p95," RSS KiB peak=",rss_peak," chips=",max_live_chips," ops=",operations)
    current={}
    call_deferred("_begin_next")

func _write_report() -> void:
    if report_path.is_empty():return
    var output: Dictionary={"schema":1,"complete":local_error.is_empty() and results.size()==phases.size() and not phases.is_empty(),
        "error":local_error,"metadata":metadata,"phases":results}
    var parent_dir: String=report_path.get_base_dir()
    if DirAccess.make_dir_recursive_absolute(parent_dir)!=OK:
        local_error="unable to make report directory";return
    var f: FileAccess=FileAccess.open(report_path,FileAccess.WRITE)
    if f==null:
        local_error="unable to open benchmark report";return
    f.store_string(JSON.stringify(output,"\t"))
    f.flush();f.close()
    print("BENCH report: ",report_path," complete=",output.complete)
