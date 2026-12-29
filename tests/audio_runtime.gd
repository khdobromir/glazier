extends SceneTree
const Audio = preload("res://game/audio/glazier_audio.gd")
var failures := 0

func check(ok: bool, what: String) -> void:
    if not ok:
        push_error(what)
        failures += 1

func dt(sec: float) -> void:
    await create_timer(sec,true,false,true).timeout

func rms(buffer: PackedVector2Array) -> float:
    var sum := 0.0
    for v: Vector2 in buffer:
        sum += v.length_squared() / 2.0
    return sqrt(sum/maxi(1,buffer.size()))

func _initialize() -> void:
    call_deferred("_test")

func _test() -> void:
    var a := Audio.new()
    root.add_child(a)
    await process_frame
    check(a._ready_ok,"bank boot")
    a.set_region("court")
    await dt(1.0)
    var d = a._active_deck(a._music_decks,"copper")
    check(d!=null and d.player.playing and d.gain>.99,"region crossfade")
    var ambient = a._active_deck(a._air_decks,"copper")
    check(ambient != null and ambient.player.playing,"region ambient")
    check(d.pair.get_stream_count()==2,"synchronized engine stream")
    for i in 2:
        check(d.pair.get_sync_stream(i).loop,"loop flags")
    var old := float(d.player.get_playback_position())
    a.set_region("court")
    await dt(.25)
    check(float(d.player.get_playback_position()) > old+.06,"same region didn't restart")
    # Capture actual mixed samples to verify layer control, not just resource attributes.
    var cap := AudioEffectCapture.new()
    cap.buffer_length = 1.0
    var bid := AudioServer.get_bus_index(&"Music")
    AudioServer.add_bus_effect(bid,cap)
    # Isolate synchronized second stream. First is silent for the duration of this probe.
    d.pair.set_sync_stream_volume(0,-80.0)
    a.set_combat(0.)
    await dt(.2)
    cap.clear_buffer()
    await dt(.25)
    var quiet := rms(cap.get_buffer(cap.get_frames_available()))
    a.set_combat(1.0)
    await dt(.85)
    cap.clear_buffer()
    await dt(.35)
    var active := rms(cap.get_buffer(cap.get_frames_available()))
    print("Synchronized isolation rms: ",quiet," -> ",active)
    check(active>0.0008 and active>quiet*6,"live pressure layer output")
    d.pair.set_sync_stream_volume(0,0.)
    a.set_region("garden")
    await dt(1.0)
    check(a._active_deck(a._music_decks,"copper")==null,"finished previous music")
    check(a._active_deck(a._music_decks,"garden").player.playing,"garden active")
    a.set_combat(.82,"gardener")
    await dt(1.0)
    var boss = a._active_deck(a._music_decks,"boss:gardener")
    check(boss != null and boss.pressure>.79 and boss.player.playing,"boss synced")
    var p := float(boss.player.get_playback_position())
    a.set_focused(false)
    await dt(.18)
    check(boss.player.stream_paused,"focus pauses synchronized audio")
    check(absf(float(boss.player.get_playback_position())-p)<.06,"focus position frozen")
    a.set_focused(true)
    await dt(.18)
    check(not boss.player.stream_paused and float(boss.player.get_playback_position())>p+.06,"focus resume")
    a.event("signature",0.,0.,"body.01")
    a.event("signature",0.,0.,"body.08")
    check(a._sfx_cache.has("sfx/signature_01.wav") and a._sfx_cache.has("sfx/signature_08.wav"),"persistent plate voice")
    a.event("hurt",1.,0.)
    check(a._sfx_cache.has("sfx/hurt_01.wav"),"damage event")
    var serial := a._serial
    a.event("hurt",1.,0.)
    check(a._serial==serial,"repeat suppression")
    a.set_paused(true)
    await dt(.4)
    check(a._duck<.30,"pause ducks")
    a.event("jump",0.,0.)
    check(a._serial==serial,"no world event during pause")
    a.event("ui_accept",0.,0.)
    check(a._serial>serial,"UI sound during pause")
    a.set_paused(false)
    a.set_volumes(0.,0.5,0.2)
    check(AudioServer.is_bus_mute(bid),"music mute")
    check(not AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Effects")),"effects independently enabled")
    check(not AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Ambience")),"ambience independently enabled")
    a.set_volumes(1.,1.,1.)
    a.event("boss_defeated",0.,0.)
    check(a._quiet>.5,"fracture breath")
    a.set_combat(0.)
    await dt(1.1)
    check(a._active_deck(a._music_decks,"garden")!=null,"regional return")
    a.ending()
    await dt(1.0)
    var e = a._active_deck(a._music_decks,"ending")
    check(e!=null and not e.player.stream.loop,"one-shot finale")
    a.reset_session()
    await dt(.15)
    check(a._active_deck(a._music_decks,"ending")==null,"session reset")
    AudioServer.remove_bus_effect(bid,0)
    # Release timer and external RefCounted deck references before shutting down.
    d=null;ambient=null;boss=null;e=null
    a.queue_free()
    await dt(.3)
    print("Audio runtime failures=",failures)
    quit(1 if failures>0 else 0)
