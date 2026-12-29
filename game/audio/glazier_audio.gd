class_name GlazierAudio
extends Node
## Committed simulation sound edges enter here. No music clock drives game rules.
const ROOT := "res://assets/audio/"
const BUS_MUSIC := &"Music"
const BUS_EFFECTS := &"Effects"
const BUS_AMBIENCE := &"Ambience"
const BUS_SPACE := &"WorldFX"
const PAN_BUSES := [&"PanL", &"PanLeft", &"PanMid", &"PanRight", &"PanR"]
const SILENT_DB := -80.0
const VOICES := 18
const ALIASES := {
    "strike":"lunge", "return_blocked":"blocked", "cut":"split", "welded":"weld",
    "joint_stressed":"strain", "joint_broken":"shatter", "annealed":"catch",
    "heat_pulse":"heat", "flame_transferred":"transfer", "died":"death",
    "checkpoint":"kiln", "ability":"unlock", "boss_defeated":"boss_break",
    "player_jump":"jump", "player_land":"land", "player_dash":"dash",
    "recalled":"recall", "caught":"catch", "launched":"launch", "lodged":"lodge",
    "enemy_hit":"hit","enemy_defeated":"chip","reflect":"parry","deflect":"parry",
    "conducted":"heat","flow_reversed":"hinge","joint_opened":"split","joint_latched":"split",
    "carrier_take":"tool","carrier_drop":"chip","boss_phase":"boss_break",
}
const CRUCIAL := ["telegraph","hurt","death","signature","unlock","boss_break","weld","transfer"]
const UI_EVENTS := ["ui_move","ui_accept","ui_back"]

class Deck:
    var player: AudioStreamPlayer
    var key := ""
    var gain := 0.0
    var target := 0.0
    var pressure := 0.0
    var pair: AudioStreamSynchronized

var _bank: Dictionary
var _voices: Dictionary = {}
var _materials: Dictionary = {}
const GLASS_PITCH := {"amber":1.0,"copper":.94,"emerald":1.018,"green":1.018,
    "cobalt":.96,"opal":.97,"ruby":1.045,"garnet":1.035,"amethyst":1.015,"pearl":.95,"white":.95}
var _body_timbre := 1.0
var _boss_pressure_floor := 0.0
var _region_keys: Dictionary = {}
var _sfx_cache: Dictionary = {}
var _next_variant: Dictionary = {}
var _last_play: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _pool_priority: Array[int] = []
var _pool_serial: Array[int] = []
var _serial := 0
var _music_decks: Array[Deck] = []
var _air_decks: Array[Deck] = []
var _region := ""
var _boss := ""
var _mode := "idle"
var _combat := 0.0
var _paused := false
var _focus_lost := false
var _quiet := 0.0
var _duck := 1.0
var _environment: AudioEffectReverb
var _mix: Dictionary
var _user_music := 1.0
var _user_effects := 1.0
var _user_ambience := 1.0
var _ready_ok := false

func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(ROOT + "bank.json"))
    if not (data is Dictionary) or int(data.get("schema",0)) != 1:
        push_error("Glazier audio: invalid bank; gameplay can continue silently")
        return
    _bank = data
    _mix = _bank["mix"]
    _setup_buses()
    var world: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://design/world.json"))
    if world is Dictionary:
        for region: Dictionary in world.get("regions",[]):
            _region_keys[region["id"]] = region.get("audioKey",region["id"])
        for p: Dictionary in world.get("initialPlates",[]):
            _remember_plate(p)
        for room: Dictionary in world.get("rooms",[]):
            for p: Dictionary in room.get("stock",[]):
                _remember_plate(p)
            for p: Dictionary in room.get("fixtures",[]):
                if p.has("voice"): _remember_plate(p)
    for i in 2:
        _music_decks.append(_make_deck(BUS_MUSIC))
        _air_decks.append(_make_deck(BUS_AMBIENCE))
    for i in VOICES:
        var p := AudioStreamPlayer.new()
        p.bus = BUS_EFFECTS
        p.max_polyphony = 1
        add_child(p)
        _pool.append(p)
        _pool_priority.append(0)
        _pool_serial.append(0)
    _ready_ok = true
    set_volumes(_user_music,_user_effects,_user_ambience)

func _remember_plate(plate: Dictionary) -> void:
    if plate.has("id"):
        _materials[String(plate["id"])] = String(plate.get("glass","amber"))
    if plate.has("id") and plate.has("voiceIndex"):
        _voices[String(plate["id"])] = clampi(int(plate["voiceIndex"]),0,7)
    elif plate.has("id") and plate.has("voice"):
        var s := String(plate["voice"])
        if s.begins_with("signature_") and s.get_slice("_",1).is_valid_int():
            _voices[String(plate["id"])] = clampi(int(s.get_slice("_",1))-1,0,7)

func _ensure_bus(label: StringName, send: StringName = &"Master") -> int:
    var index := AudioServer.get_bus_index(label)
    if index < 0:
        AudioServer.add_bus()
        index = AudioServer.bus_count - 1
        AudioServer.set_bus_name(index,label)
    AudioServer.set_bus_send(index,send)
    return index

func _setup_buses() -> void:
    _ensure_bus(BUS_MUSIC)
    _ensure_bus(BUS_EFFECTS)
    _ensure_bus(BUS_AMBIENCE)
    var spatial_bus := _ensure_bus(BUS_SPACE,BUS_EFFECTS)
    # Setup is idempotent when returning to the main menu or replacing the UI scene.
    for i in AudioServer.get_bus_effect_count(spatial_bus):
        var effect := AudioServer.get_bus_effect(spatial_bus,i)
        if effect is AudioEffectReverb:
            _environment = effect
            break
    if _environment == null:
        _environment = AudioEffectReverb.new()
        _environment.dry = 1.0
        _environment.wet = 0.025
        _environment.room_size = 0.23
        _environment.damping = 0.68
        AudioServer.add_bus_effect(spatial_bus,_environment)
    for i in PAN_BUSES.size():
        var bid := _ensure_bus(PAN_BUSES[i],BUS_SPACE)
        if AudioServer.get_bus_effect_count(bid) == 0:
            var pan := AudioEffectPanner.new()
            pan.pan = (float(i)-2.0)*0.32
            AudioServer.add_bus_effect(bid,pan)
    # A limiter catches coincident independent actions; the bank's basic levels do not rely on it.
    var master := AudioServer.get_bus_index(&"Master")
    var limiter_present := false
    for i in AudioServer.get_bus_effect_count(master):
        if AudioServer.get_bus_effect(master,i) is AudioEffectHardLimiter:
            limiter_present = true
    if not limiter_present:
        var limiter := AudioEffectHardLimiter.new()
        limiter.ceiling_db = -1.0
        limiter.pre_gain_db = 0.0
        AudioServer.add_bus_effect(master,limiter)

func _make_deck(bus: StringName) -> Deck:
    var d := Deck.new()
    d.player = AudioStreamPlayer.new()
    d.player.bus = bus
    d.player.volume_db = SILENT_DB
    add_child(d.player)
    return d

func _load_audio(rel: String, loop: bool) -> AudioStream:
    var path := ROOT+rel
    var stream: AudioStream
    if ResourceLoader.exists(path):
        stream = ResourceLoader.load(path,"AudioStream") as AudioStream
    elif path.ends_with(".ogg") and FileAccess.file_exists(path):
        stream = AudioStreamOggVorbis.load_from_file(path)
    elif path.ends_with(".wav") and FileAccess.file_exists(path):
        stream = AudioStreamWAV.load_from_file(path,{"edit/normalize":false,"compress/mode":0})
    if stream == null:
        push_error("Glazier audio resource is missing: "+path)
        return null
    if stream is AudioStreamOggVorbis:
        # Never change an imported shared resource's loop flag in-place.
        stream = stream.duplicate() as AudioStreamOggVorbis
        stream.loop = loop
    return stream

func _music_stream(spec: Dictionary) -> AudioStream:
    var base := _load_audio(spec["base"],true)
    var layer := _load_audio(spec.get("encounter",spec.get("pressure","")),true)
    if base == null or layer == null:
        return base
    if absf(base.get_length()-layer.get_length()) > 1.0/32000:
        push_error("Glazier audio: stem duration mismatch")
        return base
    var pair := AudioStreamSynchronized.new()
    pair.stream_count = 2
    pair.set_sync_stream(0,base)
    pair.set_sync_stream(1,layer)
    pair.set_sync_stream_volume(0,0.0)
    pair.set_sync_stream_volume(1,SILENT_DB)
    return pair

func _active_deck(decks: Array[Deck], key: String) -> Deck:
    for d in decks:
        if d.key == key and not key.is_empty():
            return d
    return null

func _deck_for(decks: Array[Deck], key: String) -> Deck:
    var found := _active_deck(decks,key)
    if found != null: return found
    if decks[0].gain <= decks[1].gain:
        return decks[0]
    return decks[1]

func _clear_deck(d: Deck) -> void:
    d.player.stop()
    d.player.stream = null
    d.player.volume_db = SILENT_DB
    d.pair = null
    d.key = ""
    d.gain = 0.0
    d.target = 0.0
    d.pressure = 0.0

func _select(decks: Array[Deck], key: String, stream: AudioStream = null) -> void:
    for d in decks:
        d.target = 0.0
    if key.is_empty():
        return
    var d := _deck_for(decks,key)
    if d.key != key or not d.player.playing:
        if stream == null:
            return
        _clear_deck(d)
        d.key = key
        d.player.stream = stream
        d.pair = stream as AudioStreamSynchronized
        d.player.play()
        d.player.stream_paused = _focus_lost
    d.target = 1.0

func _ensure_region_audio() -> void:
    if _region.is_empty() or _mode != "game":
        return
    var spec: Dictionary = _bank["regions"][_region]
    if _active_deck(_air_decks,_region) == null:
        _select(_air_decks,_region,_load_audio(spec["ambience"],true))
    else:
        _select(_air_decks,_region)
    var key := _region
    if not _boss.is_empty(): key = "boss:"+_boss
    if _active_deck(_music_decks,key) == null:
        _select(_music_decks,key,_music_stream(spec if _boss.is_empty() else _bank["bosses"][_boss]))
    else:
        _select(_music_decks,key)

func set_region(region: String) -> void:
    if not _ready_ok: return
    var key: String = _region_keys.get(region,region)
    if not _bank["regions"].has(key):
        return
    if _region == key and _mode == "game":
        return
    _region = key
    _boss = ""
    _boss_pressure_floor = 0.0
    _combat = 0.0
    _mode = "game"
    _quiet = 0.0
    var depth: float = {"copper":0.20,"garden":0.38,"tide":0.47,"cathedral":0.83,"foundry":0.44}.get(key,0.30)
    _environment.room_size = depth
    _environment.wet = 0.035 + depth * 0.105
    _environment.damping = 0.80 - depth * 0.33
    _ensure_region_audio()

func set_combat(intensity: float, boss: String = "") -> void:
    if not _ready_ok or _mode != "game": return
    if not boss.is_empty() and not _bank["bosses"].has(boss):
        boss = ""
    _combat = clampf(intensity,0,1)
    if boss != _boss:
        _boss_pressure_floor = 0.0
        _boss = boss
        _ensure_region_audio()

func _oneshot(key: String) -> void:
    if not _ready_ok or _mode == key:
        return
    _mode = key
    _boss_pressure_floor = 0.0
    _boss = ""
    _combat = 0.0
    _quiet = 0.0
    _select(_music_decks,key,_load_audio(_bank["oneshots"][key],false))
    _select(_air_decks,"")

func intro() -> void:
    _oneshot("intro")

func ending() -> void:
    _oneshot("ending")

func set_volumes(music: float, effects: float, ambience: float) -> void:
    _user_music = clampf(music,0.0,1.0)
    _user_effects = clampf(effects,0.0,1.0)
    _user_ambience = clampf(ambience,0.0,1.0)
    if not _ready_ok: return
    for row in [[BUS_MUSIC,_user_music,_mix["music_db"]],[BUS_EFFECTS,_user_effects,_mix["effects_db"]],[BUS_AMBIENCE,_user_ambience,_mix["ambience_db"]]]:
        var id := AudioServer.get_bus_index(row[0])
        AudioServer.set_bus_mute(id,float(row[1]) <= 0.00001)
        AudioServer.set_bus_volume_db(id,linear_to_db(maxf(float(row[1]),0.0001))+float(row[2]))

func set_paused(paused: bool) -> void:
    _paused = paused
    if paused:
        for p in _pool:
            if p.bus != BUS_EFFECTS: p.stop()

func set_focused(focused: bool) -> void:
    ## Window focus may arrive while the tree is paused; preserve synchronized position.
    if not _ready_ok: return
    _focus_lost = not focused
    for d in _music_decks+_air_decks:
        d.player.stream_paused = _focus_lost
    if not focused:
        for p in _pool: p.stop()
        _last_play.clear()

func _notification(what: int) -> void:
    if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
        set_focused(false)
    elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
        set_focused(true)

func _process(delta: float) -> void:
    if not _ready_ok or _focus_lost: return
    _quiet = maxf(0.0,_quiet-delta)
    var target_duck := 1.0
    if _quiet > 0.0: target_duck = 0.045
    elif _paused: target_duck = db_to_linear(_mix["pause_music_db"])
    _duck = move_toward(_duck,target_duck,delta*(10.0 if target_duck<_duck else 2.4))
    var fade := maxf(.04,float(_mix["crossfade_ms"])/1000.0)
    var pressure_fade := maxf(.04,float(_mix["encounter_fade_ms"])/1000.0)
    for d in _music_decks:
        if d.key.is_empty(): continue
        d.gain = move_toward(d.gain,d.target,delta/fade)
        d.player.volume_db = linear_to_db(maxf(0.0001,d.gain*_duck))
        if d.pair != null:
            var desired := maxf(_combat,_boss_pressure_floor) if d.target>0 else 0.0
            d.pressure = move_toward(d.pressure,desired,delta/pressure_fade)
            d.pair.set_sync_stream_volume(1,linear_to_db(maxf(.0001,d.pressure)))
        if is_zero_approx(d.gain) and d.target==0:
            _clear_deck(d)
    for d in _air_decks:
        if d.key.is_empty(): continue
        d.gain = move_toward(d.gain,d.target,delta/fade)
        d.player.volume_db = linear_to_db(maxf(.0001,d.gain*(.26 if _paused else _duck)))
        if is_zero_approx(d.gain) and d.target == 0:
            _clear_deck(d)

func _voice_index(kind: String, count: int, plate_id: String) -> int:
    if kind == "signature":
        # Explicit authored voice from original world metadata. No runtime randomization.
        return clampi(int(_voices.get(plate_id,0)),0,count-1)
    var index := int(_next_variant.get(kind,0))
    _next_variant[kind] = (index+1)%count
    return index

func _choose_voice(priority: int) -> int:
    var fallback := -1
    for i in _pool.size():
        if not _pool[i].playing:
            return i
        if _pool_priority[i] > priority: continue
        if fallback == -1 or _pool_priority[i] < _pool_priority[fallback] or (_pool_priority[i]==_pool_priority[fallback] and _pool_serial[i]<_pool_serial[fallback]):
            fallback=i
    return fallback

func set_body_profile(body: Array) -> void:
    # Gentle timbral shift, preserving the timing and absolute interval of persistent voices.
    if body.is_empty():
        _body_timbre = 1.0
        return
    var acc := 0.0
    var count := 0
    for p: Dictionary in body:
        if p.get("kind","body")!="body":continue
        acc += float(GLASS_PITCH.get(String(p.get("glass","amber")),1.0))
        count += 1
    _body_timbre = acc/maxi(1,count) if count>0 else 1.0

func event(kind: String, world_x: float, hero_x: float, plate_id: String = "") -> void:
    if not _ready_ok or _focus_lost: return
    if kind=="boss_phase" and not _boss.is_empty():_boss_pressure_floor=1.0
    kind = ALIASES.get(kind,kind)
    if not _bank["sfx"].has(kind): return
    if _paused and not kind in UI_EVENTS: return
    if kind == "death":
        _quiet = float(_mix["postdeath_quiet_ms"])/1000
        for p in _pool: p.stop()
    elif kind == "boss_break":
        _quiet = float(_mix["fracture_quiet_ms"])/1000
    var entry: Dictionary = _bank["sfx"][kind]
    var now := Time.get_ticks_msec()
    # Limit retriggering each gesture without dropping distinct persistent signatures.
    var cooldown_key := kind + (":"+plate_id if kind=="signature" else "")
    if now-int(_last_play.get(cooldown_key,-1000000)) < int(entry["cooldown_ms"]):
        return
    var important := 2 if kind in CRUCIAL else (1 if kind in UI_EVENTS else 0)
    var index := _choose_voice(important)
    if index < 0: return
    var variant := _voice_index(kind,entry["files"].size(),plate_id)
    var rel: String = entry["files"][variant]
    if not _sfx_cache.has(rel):
        var stream := _load_audio(rel,false)
        if stream == null: return
        _sfx_cache[rel] = stream
    var player := _pool[index]
    player.stop()
    player.stream = _sfx_cache[rel]
    player.pitch_scale = 1.0
    if kind in UI_EVENTS or kind=="signature" or kind.begins_with("crack_"):
        player.bus = BUS_EFFECTS
    else:
        var pan := clampi(roundi((world_x-hero_x)*0.37)+2,0,4)
        player.bus = PAN_BUSES[pan]
        if kind in ["lunge","dash","land"] and _bank["sfx"][kind]["files"].size()>1:
            player.pitch_scale = [1.0,0.97,1.035][variant%3]
        if kind.begins_with("step_") or kind in ["lunge","dash","land","draw"]:
            player.pitch_scale *= _body_timbre
        elif kind in ["launch","lodge","recall","catch","impact_thin","impact_thick"] and _materials.has(plate_id):
            player.pitch_scale *= float(GLASS_PITCH.get(_materials[plate_id],1.0))
    player.volume_db = float(entry["gain_db"])
    _pool_priority[index] = important
    _serial += 1
    _pool_serial[index] = _serial
    _last_play[cooldown_key] = now
    player.play()

func reset_session() -> void:
    ## Root may call this on death-reload, resume a save, or starting a new game.
    _last_play.clear()
    _next_variant.clear()
    _quiet = 0.0
    for p in _pool: p.stop()
    for d in _music_decks+_air_decks: _clear_deck(d)
    _region = ""
    _boss = ""
    _boss_pressure_floor = 0.0
    _body_timbre = 1.0
    _mode = "idle"
    _combat = 0.0
    _paused = false

func _exit_tree() -> void:
    if _ready_ok:
        reset_session()
    for p in _pool:
        p.stop()
        p.stream = null
    _sfx_cache.clear()
    _music_decks.clear()
    _air_decks.clear()
