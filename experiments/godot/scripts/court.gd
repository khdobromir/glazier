extends Node3D
const Palette=preload("res://scripts/palette.gd")
const Show=preload("res://scripts/choreography.gd")
@export var player_origin:=Vector3(-5.4,3.,.03)
@export var mantis_origin:=Vector3(6.2,3.,.03)
@export var right_support_offset:=Vector3.ZERO
@export_range(2.85,3.54,.01) var telegraph_start_seconds:=3.14
var show:=Show.new()
var clock:=0.
var tick:=0
var step_hz:=24
var warm_frames:=48
var mode:="interactive"
var out:=""
var prepared:=false
var last_us:=0
var raw: FileAccess
var actual_size:=Vector2i.ZERO

func option(key:String, fallback:String)->String:
    for s: String in OS.get_cmdline_user_args():
        if s.begins_with("--"+key+"="): return s.substr(key.length()+3)
    return fallback

func background() -> void:
    var scene_env:=WorldEnvironment.new()
    var env:=Environment.new()
    env.background_mode=Environment.BG_COLOR
    env.background_color=Color("#102f39")
    env.tonemap_mode=Environment.TONE_MAPPER_LINEAR
    scene_env.environment=env
    add_child(scene_env)
    var wall:=MeshInstance3D.new()
    var quad:=QuadMesh.new()
    quad.size=Vector2(29,15)
    var mat:=ShaderMaterial.new()
    mat.shader=preload("res://shaders/atmosphere.gdshader")
    wall.mesh=quad; wall.material_override=mat
    wall.position=Vector3(0.,5.6,-14.)
    add_child(wall)

func make_chips(pal:Palette)->MultiMeshInstance3D:
    var chips:=MultiMeshInstance3D.new()
    var mesh:=PrismMesh.new()
    mesh.size=Vector3(1.,1.,.48); mesh.left_to_right=.25
    mesh.material=pal.get_surface("amber_cast",4)
    var group:=MultiMesh.new()
    group.transform_format=MultiMesh.TRANSFORM_3D
    group.mesh=mesh
    group.instance_count=64
    chips.multimesh=group; chips.visible=false
    add_child(chips)
    return chips

func die(reason: String) -> void:
    push_error(reason); get_tree().quit(2)

func _ready() -> void:
    var path:=option("art",ProjectSettings.globalize_path("res://../../assets/art/generated"))
    mode=option("mode","interactive")
    step_hz=clampi(int(option("hz","24")),1,120)
    out=option("out",OS.get_user_data_dir().path_join("iris-study"))
    var pal:=Palette.new(path)
    if pal.swatches.is_empty(): die("Material kit missing in "+path); return
    background()
    var cam:=Camera3D.new()
    cam.projection=Camera3D.PROJECTION_ORTHOGONAL; cam.size=11.25
    cam.position=Vector3(0.,5.625,18); cam.near=.1; cam.far=48.
    cam.current=true; add_child(cam)
    var room:=pal.load_cast(self,path,"greenhouse",-5)
    var human:=pal.load_cast(self,path,"hero",4)
    var bug:=pal.load_cast(self,path,"mantis",4)
    var shot:=pal.load_cast(self,path,"shard",6)
    var lure:=pal.load_cast(self,path,"shard",3)
    if not room or not human or not bug or not shot or not lure:
        die("Incomplete casting kit");return
    var support:=room.find_child("platform_R",true,false) as Node3D
    var crack:=room.find_child("crack",true,false) as Node3D
    if support: support.position+=right_support_offset
    if crack: crack.position+=right_support_offset
    human.position=player_origin;bug.position=mantis_origin+right_support_offset
    show.telegraph_start=telegraph_start_seconds
    show.support_offset=right_support_offset
    shot.scale=Vector3.ONE*.66
    show.setup(human,bug,shot,lure,cam,room,make_chips(pal))
    var weld:=MeshInstance3D.new()
    var glow:=QuadMesh.new()
    glow.size=Vector2(1.2,.72)
    weld.mesh=glow
    var weld_mat:=ShaderMaterial.new()
    weld_mat.shader=preload("res://shaders/weld.gdshader")
    weld_mat.render_priority=11
    weld.material_override=weld_mat
    weld.position=Vector3(2.5,2.965,.64)+right_support_offset
    add_child(weld)
    show.weld=weld_mat
    show.pose(0.)
    actual_size=Vector2i(get_viewport().get_visible_rect().size)
    print("GLAZIER ",Engine.get_version_info().string," ",RenderingServer.get_current_rendering_method()," ",RenderingServer.get_video_adapter_name()," ", actual_size)
    if mode!="interactive":
        if DirAccess.make_dir_recursive_absolute(out)!=OK: die("Cannot make "+out);return
    if mode=="bench":
        raw=FileAccess.open(out.path_join("frames.csv"),FileAccess.WRITE)
        if not raw: die("Cannot create timing trace");return
        raw.store_line("frame,phase_s,phase,interval_ms")
    if mode=="verify":
        var checks:Dictionary={}
        checks["all eight authored sockets"]=show.h.has("plate_7") and show.h.has("plate_0")
        checks["swept 10 km/s against 1 mm sheet"]=show.arc.segment_fraction(Vector2(-100.,0.),Vector2(100.,0.),Rect2(0.,-.1,.001,.2))>=0.
        checks["shot intersects ledge in timing window"]=absf(show.latch-4.02)<.025
        checks["latch at lip"]=absf(show.arc.contact_point.x-2.5-right_support_offset.x)<.001
        show.pose(3.84)
        checks["flight owns visible plate"]=show.plate.visible and not (show.h["plate_3"] as Node3D).visible
        show.pose(4.5)
        var a:=show.plate.position
        show.pose(5.04)
        checks["anchored position independent of frame stepping"]=a.distance_to(show.plate.position)<.001
        show.pose(6.7)
        checks["64 chips but original plate restored"]=show.debris.visible and show.debris.multimesh.instance_count==64 and (show.h["plate_3"] as Node3D).visible and not show.plate.visible
        print("CHECKS ",JSON.stringify(checks))
        get_tree().quit(1 if checks.values().has(false) else 0)
        return
    RenderingServer.frame_post_draw.connect(_presented)
    prepared=true

func _process(delta: float) -> void:
    if not prepared:return
    if mode=="interactive": clock=fmod(clock+minf(delta,.12),8.)
    else:
        var seq:=tick-warm_frames if mode=="bench" else tick
        clock=fmod(float(posmod(seq,8*step_hz))/step_hz,8.)
        if mode=="bench" and tick<warm_frames:clock=8.*float(tick)/warm_frames
        if mode=="still": clock=float(option("at","0.6"))
        if mode=="album":
            var moments:=[.6,3.6,4.5,6.7]
            clock=float(moments[mini(tick/2,3)])
    show.pose(clock)

func write_shot(file_name: String) -> void:
    var tex:=get_viewport().get_texture()
    var img:=tex.get_image() if tex else null
    if not img or img.is_empty(): die("Renderer does not return an image");return
    if img.save_png(out.path_join(file_name))!=OK: die("Cannot write "+file_name);return
    actual_size=img.get_size()

func _presented() -> void:
    if not prepared or mode=="interactive":return
    var now:=Time.get_ticks_usec()
    if mode=="album" and tick%2==1: write_shot("t%03d.png"%roundi(clock*10))
    if mode=="still" and tick==2: write_shot("court.png")
    if mode=="record":write_shot("frame%04d.png"%tick)
    if mode=="bench" and tick>=warm_frames:
        var phase:="idle" if clock<1. else ("stress" if clock>=6. and clock<7.9 else "field")
        raw.store_line("%d,%.5f,%s,%.5f"%[tick-warm_frames,clock,phase,float(now-last_us)/1000.])
    last_us=now
    tick+=1
    var done:=(mode=="album" and tick>=8) or (mode=="still" and tick>=3) or (mode=="record" and tick>=8*step_hz) or (mode=="bench" and tick>=warm_frames+8*step_hz)
    if done:
        var manifest:=FileAccess.open(out.path_join("info.json"),FileAccess.WRITE)
        if manifest:
            manifest.store_string(JSON.stringify({"engine":Engine.get_version_info().string,"renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name(),"display":DisplayServer.get_name(),"viewport":[actual_size.x,actual_size.y],"cpu":OS.get_processor_name(),"threads":OS.get_processor_count(),"peak_static_bytes":OS.get_static_memory_peak_usage(),"timing":mode,"hz":step_hz,"warmup_frames":warm_frames if mode=="bench" else 0}, "  "))
        if raw:raw.close()
        prepared=false
        call_deferred("_finish")
        
func _finish()->void:
    # Fence outstanding render work after the final measured frame, never in the sample.
    RenderingServer.force_sync()
    if mode=="bench":
        # Explicit one-off readback after all intervals; some software WSI paths
        # wait on an unsignalled final swap image during renderer teardown.
        var final_image:=get_viewport().get_texture().get_image()
        if final_image==null or final_image.is_empty(): die("No final render target");return
    print("GLAZIER_CAPTURE_COMPLETE")
    get_tree().quit()

