class_name GlazierLedger
extends RefCounted
## Owns all significant panes. Runtime views are derived from immutable identities + one record per ID.
const MAX_BODY := 8
const MAX_HEAT := 100
const PULSE_COST := 25
const HARD_ANNEAL := 48
const SOFT_ANNEAL := 96
const STEP := 1.0 / 60.0
const SKIN := 0.055
const SHOT_SPEED := 24.0
const RETURN_SPEED := 19.0
const REACH := 1.85
const FOUNDATIONS := ["weld_anchor", "flame_socket", "heat_seam"]
const ABILITIES := ["return_cut", "weld", "draw", "conduct", "transfer"]
const SLOTTED := ["body", "weapon"]
const RECOVERABLE := ["loose", "lodged", "collector"]
const TAGS := ["body", "weapon", "flight", "return", "lodged", "loose", "support", "carried", "fixture", "collector"]

var abilities: Dictionary = {}
var heat: int = MAX_HEAT
var tick: int = 0
var invulnerable_ticks: int = 0
var first_gift: String = ""
var content_revision: String = ""
var last_reason: String = ""
var manifest: Dictionary = {}
var _plates: Dictionary = {}
var _rooms: Dictionary = {}
var _fixtures: Dictionary = {}
var _pass: int = 0
var _actor_history: Dictionary = {}
var _active_room: String = ""
var _known_flags: Dictionary = {}
var _ending_ids: Dictionary = {}

static func vec(raw: Variant) -> Vector2:
	if raw is Vector2:
		return raw
	return Vector2(float(raw[0]), float(raw[1]))

static func xy(value: Vector2) -> Array:
	return [value.x, value.y]

func new_game(world: Dictionary) -> void:
	manifest.clear()
	content_revision = str(world.get("revision","world.1"))
	_plates.clear()
	_rooms.clear()
	_fixtures.clear()
	_known_flags.clear()
	_ending_ids.clear()
	_known_flags["offered"]=true
	_known_flags["credits"]=true
	for a: Dictionary in world.get("abilities",[]): _known_flags[a["id"]]=true
	for boss: Dictionary in world.get("bosses",[]): _known_flags[boss["id"]]=true
	for link: Dictionary in world.get("links",[]):
		for flag: String in link.get("requires",[]): _known_flags[flag]=true
	for ending: Dictionary in world.get("ending",{}).get("variants",[]): _ending_ids[ending["id"]]=true
	abilities.clear()
	heat = MAX_HEAT
	tick = 0
	invulnerable_ticks = 0
	_pass = 0
	_actor_history.clear()
	_pending.clear()
	_active_room = str(world.get("start", ""))
	first_gift = ""
	last_reason = ""
	for entry: Dictionary in world["initialPlates"]:
		var id: String = entry["id"]
		manifest[id] = entry.duplicate(true)
		_plates[id] = {"tag":"body", "claim":"player", "slot":int(entry["slot"]), "ready":0}
	for room: Dictionary in world["rooms"]:
		var rid: String = room["id"]
		_rooms[rid] = room
		for grant: Dictionary in room.get("grants",[]):
			if grant.get("flag") is String: _known_flags[grant["flag"]]=true
		for entry: Dictionary in room.get("stock", []):
			var id: String = entry["id"]
			manifest[id] = entry.duplicate(true)
			_plates[id] = _loc("loose", rid, vec(entry["at"]) + Vector2(0,0.12), "world")
			_plates[id]["auto_pickup"] = true
		for f: Dictionary in room.get("features", []):
			if f.get("kind")=="route_joint": _known_flags[f["id"]]=true
			if f.has("fixture"):
				var name: String = str(f["fixture"])
				if not _fixtures.has(name):
					_fixtures[name] = {}
				_fixtures[name][rid] = f["at"]
	_canonical_order()

# The JSON writer sorts dictionary keys. Match that ordering before the first
# live tick too, so tied pickups/pass contacts do not choose a different ID on reload.
func _canonical_order() -> void:
	var ids: Array = _plates.keys()
	ids.sort()
	var ordered: Dictionary = {}
	for id: String in ids:
		ordered[id] = _plates[id]
	_plates = ordered

func flag_exists(flag: String) -> bool:
	return _known_flags.has(flag)

func ending_exists(ending: String) -> bool:
	return ending.is_empty() or _ending_ids.has(ending)

func _reject(reason: String) -> bool:
	last_reason = reason
	return false

func _loc(tag: String, room: String, p: Vector2, claim: String = "player", ready: int = 0) -> Dictionary:
	return {"tag":tag, "room":room, "xy":xy(p), "claim":claim, "ready":ready}

func _slotted(tag: String, slot: int) -> Dictionary:
	return {"tag":tag, "slot":slot, "claim":"player", "ready":0}

func _enabled(key: String) -> bool:
	return abilities.get(key,false) == true

func body_count() -> int:
	var n: int = 0
	for p: Dictionary in _plates.values():
		n += int(p["tag"] == "body")
	return n

func _body_ids() -> Array[String]:
	var result: Array[String] = []
	for id: String in _plates:
		if _plates[id]["tag"] == "body":
			result.append(id)
	result.sort_custom(func(a: String,b: String) -> bool: return int(_plates[a]["slot"]) < int(_plates[b]["slot"]))
	return result

func _free_slot() -> int:
	var used: Dictionary = {}
	for p: Dictionary in _plates.values():
		if str(p["tag"]) in SLOTTED:
			used[int(p["slot"])] = true
	for n: int in range(MAX_BODY):
		if not used.has(n):
			return n
	return -1

func _present(id: String, p: Dictionary) -> Dictionary:
	var record: Dictionary = manifest[id].duplicate(true)
	record.merge(p.duplicate(true),true)
	record["id"] = id
	record["kind"] = p["tag"]
	record["warm"] = int(p.get("warm_until",0)) > tick
	if p.has("xy"):
		record["xy"] = vec(p["xy"])
	if p["tag"] == "support":
		record["rect"] = _support(p)
	return record

func body_view() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id: String in _plates:
		var p: Dictionary = _plates[id]
		if str(p["tag"]) in SLOTTED:
			result.append(_present(id,p))
	result.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return int(a["slot"]) < int(b["slot"]))
	return result

func view(room: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id: String in _plates:
		var p: Dictionary = _plates[id]
		if str(p["tag"]) in SLOTTED:
			continue
		if p["tag"] == "fixture" and _fixtures.has(p["anchor"]) and _fixtures[p["anchor"]].has(room):
			var mirror: Dictionary = _present(id,p)
			mirror["room"] = room
			mirror["xy"] = vec(_fixtures[p["anchor"]][room])
			result.append(mirror)
		elif p.get("room") == room:
			result.append(_present(id,p))
	return result

func begin_blade(count: int) -> bool:
	if not _enabled("draw"):
		return _reject("Вытяжка ещё не освоена")
	var body: Array[String] = _body_ids()
	var already: int = body_view().size() - body.size()
	var n: int = mini(mini(clampi(count,0,2)-already,2-already),body.size()-1)
	for i: int in range(maxi(n,0)):
		var id: String = body[body.size()-1-i]
		_plates[id] = _slotted("weapon",int(_plates[id]["slot"]))
	return already + maxi(n,0) > 0

func retract_blade(max_mass: int = 8,room: String = "",hero: Vector2 = Vector2.ZERO) -> void:
	for id: String in _plates:
		if _plates[id]["tag"] != "weapon": continue
		var p: Dictionary = _plates[id]
		if body_count()>=max_mass and _rooms.has(room):
			# Retraction cannot force a too-large collider into a narrow passage. This is
			# the same plate, left at the master's feet (not a newly created pickup).
			_plates[id] = _loc("loose",room,hero+Vector2(0,0.12))
			_pending.append(_event("plate_moved",id,hero,{"old":"weapon","new":"loose"}))
		else:
			_plates[id] = _slotted("body",int(p["slot"]))

func launch(room: String, from: Vector2, aim: Vector2) -> bool:
	var owned: Array[String] = _body_ids()
	if owned.size() <= 1 or aim.length_squared() < 0.01 or not _rooms.has(room):
		return _reject("Последняя пластина прикрывает огонь")
	var id: String = owned.back()
	var p: Dictionary = _loc("flight",room,from)
	_pass += 1
	p["pass"] = _pass
	p["velocity"] = xy(aim.normalized()*SHOT_SPEED)
	_plates[id] = p
	_pending.append(_event("plate_moved",id,from,{"old":"body","new":"flight"}))
	last_reason = ""
	return true

func recall(room: String) -> int:
	if not _enabled("return_cut"):
		_reject("Обратный рез ещё не освоен")
		return 0
	var n: int = 0
	for id: String in _plates:
		var p: Dictionary = _plates[id]
		var free: bool = p["tag"] in RECOVERABLE or (p["tag"] == "carried" and p.get("mode") == "embedded")
		if not free or p.get("room") != room or p["claim"] != "player" or tick < int(p.get("ready",0)):
			continue
		var r: Dictionary = _loc("return",room,vec(p["xy"]))
		_pass += 1
		r["pass"] = _pass
		r["hit"] = []
		_plates[id] = r
		_pending.append(_event("plate_moved",id,vec(r["xy"]),{"old":p["tag"],"new":"return"}))
		n += 1
	last_reason = "" if n else "Нет свободного отожжённого стекла поблизости"
	return n

## Closed segment sweep against a square-inflated AABB. Touching and leaving an initial edge
## is not a new impact. Relative movement gives the same answer for moving actors.
static func sweep(a: Vector2, b: Vector2, rect: Rect2, inflate: float = SKIN) -> float:
	var r: Rect2 = rect.grow(inflate)
	var d: Vector2 = b-a
	if r.grow(0.000001).has_point(a):
		# Sweeping from just inside a surface while exiting should not glue the pane to it.
		var edge: Array[float] = [a.x-r.position.x, r.end.x-a.x, a.y-r.position.y,r.end.y-a.y]
		var idx: int = edge.find(edge.min())
		var normals: Array[Vector2] = [Vector2.LEFT,Vector2.RIGHT,Vector2(0,-1),Vector2(0,1)]
		if edge[idx] < 0.001 and d.dot(normals[idx]) >= 0.0:
			return -1.0
	var lo: float = 0.0
	var hi: float = 1.0
	for axis: int in [0,1]:
		if absf(d[axis]) < 0.000001:
			if a[axis] < r.position[axis] or a[axis] > r.end[axis]:
				return -1.0
			continue
		var t1: float = (r.position[axis]-a[axis])/d[axis]
		var t2: float = (r.end[axis]-a[axis])/d[axis]
		lo = maxf(lo,minf(t1,t2))
		hi = minf(hi,maxf(t1,t2))
		if lo > hi:
			return -1.0
	return lo

func _first_wall(a: Vector2,b: Vector2,solids: Array[Rect2],inflate: float = SKIN,moving: Array[Dictionary] = []) -> Dictionary:
	var first: float = 2.0
	var idx: int = -1
	for i: int in range(solids.size()):
		var t: float = sweep(a,b,solids[i],inflate)
		if t >= 0.0 and t < first:
			first = t
			idx = i
	for i: int in range(moving.size()):
		var end_rect: Rect2 = moving[i]["rect"]
		var delta: Vector2 = moving[i].get("delta",Vector2.ZERO)
		var old_rect: Rect2 = Rect2(end_rect.position-delta,end_rect.size)
		var t: float = sweep(a,b-delta,old_rect,inflate)
		if t >= 0.0 and t < first:
			first = t
			idx = solids.size()+i
	return {"t":first,"index":idx}

func visible(a: Vector2,b: Vector2,solids: Array[Rect2]) -> bool:
	return float(_first_wall(a,b,solids,0.0)["t"]) >= 0.93

func _event(kind: String,id: String,at: Vector2,extra: Dictionary = {}) -> Dictionary:
	var result := {"kind":kind,"id":id,"position":at,"tick":tick}
	result.merge(extra,true)
	return result

func _nearest_anchor(room: String,p: Vector2,allowed: Array,reach: float) -> Dictionary:
	if not _rooms.has(room):
		return {}
	var chosen: Dictionary = {}
	var distance: float = reach
	for f: Dictionary in _rooms[room].get("features",[]):
		var key: String = str(f.get("kind",""))
		var action: String = str(f.get("action",""))
		if key not in allowed and not (key == "route_joint" and action in allowed):
			continue
		var d: float = p.distance_to(vec(f["at"]))
		if d < distance:
			distance = d
			chosen = f
	if "weld" in allowed:
		for id: String in _plates:
			var plate: Dictionary = _plates[id]
			if plate["tag"]!="support" or plate.get("room")!=room: continue
			for side: int in [-1,1]:
				var socket: String = "join:%s:%d" % [id,side]
				if not _socket_open(room,socket): continue
				var at: Vector2 = vec(plate["xy"])+Vector2(1.25*side,0)
				var d: float = p.distance_to(at)
				# The projectile stops at the exposed lip; next pane extends beyond it.
				if d<distance:
					distance=d; chosen={"id":socket,"at":xy(at),"kind":"weld_anchor"}
	return chosen

func _float_pass(room: String, hero: Vector2, hero_box: Rect2, solids: Array[Rect2], actors: Dictionary, expansion_clear: bool,moving: Array[Dictionary],max_mass: int) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	for id: String in _plates:
		var p: Dictionary = _plates[id]
		if p.get("room") != room:
			continue
		if p["tag"] == "carried":
			if actors.has(p["carrier"]):
				p["xy"] = xy((actors[p["carrier"]] as Rect2).get_center())
			continue
		if p["tag"] not in ["flight","return"]:
			continue
		var returning: bool = p["tag"] == "return"
		var a: Vector2 = vec(p["xy"])
		var center: Vector2 = hero_box.get_center()
		var v: Vector2 = (center-a).normalized()*RETURN_SPEED if returning else vec(p["velocity"])
		if not returning:
			v.y -= 4.0*STEP
			p["velocity"] = xy(v)
		var b: Vector2 = a+v*STEP
		if returning and a.distance_to(center) < RETURN_SPEED*STEP:
			b = center
		var collision: Array[Rect2] = solids.duplicate()
		collision.append_array(support_rects(room))
		var wall: Dictionary = _first_wall(a,b,collision,SKIN,moving)
		var stop_at: float = float(wall["t"])
		var contacts: Array[Dictionary] = []
		for aid: String in actors:
			if str(p.get("ignore_carrier","")) == aid and tick < int(p.get("ignore_until",0)): continue
			var r: Rect2 = actors[aid]
			var old_rect: Rect2 = _actor_history.get(aid,r)
			var t: float = sweep(a,b-(r.position-old_rect.position),old_rect)
			if t >= 0.0 and t < stop_at-0.000001:
				contacts.append({"t":t,"id":aid})
		contacts.sort_custom(func(a1: Dictionary,b1: Dictionary) -> bool:
			if is_equal_approx(float(a1["t"]),float(b1["t"])):
				return str(a1["id"]) < str(b1["id"])
			return float(a1["t"]) < float(b1["t"]))
		var catch_time: float = sweep(a,b,hero_box) if returning else -1.0
		if catch_time >= 0.0 and catch_time < stop_at:
			stop_at = catch_time
		if returning:
			for f: Dictionary in _rooms[room].get("features",[]):
				if f.get("action") != "return_cut" and f.get("kind") != "suspension":
					continue
				var cut_at: Vector2 = vec(f["at"])
				var wire: Rect2 = Rect2(cut_at+Vector2(-0.13,0.08),Vector2(0.26,1.82))
				if f.get("kind") == "suspension": wire = Rect2(cut_at-Vector2(0.17,0.8),Vector2(0.34,1.6))
				var t: float = sweep(a,b,wire)
				if t >= 0.0 and t < stop_at:
					var hits: Array = p["hit"]
					var key: String = str(f["id"])
					if key not in hits:
						hits.append(key)
						events.append(_event("cut",id,cut_at,{"target":key,"link":f.get("link","")}))
		for contact: Dictionary in contacts:
			if float(contact["t"]) > stop_at:
				break
			var aid: String = contact["id"]
			var touch: Vector2 = a.lerp(b,float(contact["t"]))
			if returning:
				var hits: Array = p["hit"]
				if aid in hits:
					continue
				hits.append(aid)
			else:
				if _carrier_known(room,aid):
					var embedded: Dictionary = _loc("carried",room,touch)
					embedded["carrier"] = aid
					embedded["mode"] = "embedded"
					_plates[id] = embedded
				else:
					var on_seam: Dictionary = _loc("lodged",room,touch-v.normalized()*0.008)
					on_seam["anchor"] = aid
					_plates[id] = on_seam
			events.append(_event("plate_hit",id,touch,{"target":aid,"from":a,"amount":2.5 if returning else 1.4,"hit_kind":"return" if returning else "shot","mode":"return" if returning else "shot"}))
			if not returning:
				break
		if not returning and _plates[id]["tag"] in ["carried","lodged"]:
			continue
		if catch_time >= 0.0 and catch_time < float(wall["t"])-0.000001:
			var slot: int = _free_slot()
			if slot >= 0 and expansion_clear and body_count()<max_mass:
				_plates[id] = _slotted("body",slot)
				events.append(_event("plate_moved",id,center,{"old":"return","new":"body"}))
			else:
				var side: float = signf(a.x-center.x)
				if side == 0.0: side = 1.0
				_plates[id] = _loc("loose",room,hero+Vector2(side*0.55,0.12))
				events.append(_event("plate_moved",id,hero,{"old":"return","new":"loose"}))
			continue
		if int(wall["index"]) >= 0:
			var hit: Vector2 = a.lerp(b,float(wall["t"]))-v.normalized()*0.008
			var lodged: Dictionary = _loc("lodged",room,hit)
			lodged["anchor"] = "surface:%d" % int(wall["index"])
			_plates[id] = lodged
			events.append(_event("return_blocked" if returning else "plate_moved",id,hit,{"old":p["tag"],"new":"lodged"}))
			continue
		p["xy"] = xy(b)
		var limit: Vector2 = vec(_rooms[room]["size"])
		if b.y < -3.2 or b.x < -0.5 or b.x > limit.x+0.5 or b.y > limit.y+0.8:
			_plates[id] = _loc("collector",room,vec(_rooms[room]["collector"])+Vector2(0,0.12))
			events.append(_event("plate_moved",id,vec(_plates[id]["xy"]),{"old":p["tag"],"new":"collector"}))
	_actor_history = actors.duplicate()
	return events

func enter_room(room: String) -> void:
	if _active_room != room:
		_active_room = room
		_actor_history.clear()

func step(room: String,hero: Vector2,hero_box: Rect2,solids: Array[Rect2],actors: Dictionary,expansion_clear: bool = true,moving: Array[Dictionary] = [],max_mass: int = 8) -> Array[Dictionary]:
	enter_room(room)
	tick += 1
	invulnerable_ticks = maxi(0,invulnerable_ticks-1)
	if tick % 6 == 0: heat = mini(MAX_HEAT,heat+1)
	var events: Array[Dictionary] = _float_pass(room,hero,hero_box,solids,actors,expansion_clear,moving,max_mass)
	for id: String in _plates:
		var p: Dictionary = _plates[id]
		if p.get("room") != room or p["tag"] not in ["loose","collector"]:
			continue
		if p["tag"] == "loose" and (p["claim"] == "player" or bool(p.get("auto_pickup",false))):
			var at: Vector2 = vec(p["xy"])
			var drop_speed: float = minf(float(p.get("fall",0.0))+20.0*STEP,10.0)
			var proposed: Vector2 = at-Vector2(0,drop_speed*STEP)
			var collision: Array[Rect2] = solids.duplicate()
			collision.append_array(support_rects(room))
			var wall: Dictionary = _first_wall(at,proposed,collision,0.075,moving)
			if int(wall["index"]) >= 0:
				p["xy"] = xy(at.lerp(proposed,float(wall["t"]))+Vector2(0,0.001))
				p["fall"] = 0.0
			else:
				p["xy"] = xy(proposed)
				p["fall"] = drop_speed
			if vec(p["xy"]).y < -3.2:
				var recover: Dictionary = _loc("collector",room,vec(_rooms[room]["collector"])+Vector2(0,0.12),p["claim"],int(p.get("ready",0)))
				recover["hard_ready"] = int(p.get("hard_ready",0))
				recover["auto_pickup"] = p.get("auto_pickup",false)
				_plates[id] = recover; p = recover
		if p["claim"] != "player" and not bool(p.get("auto_pickup",false)):
			continue
		if tick < int(p.get("ready",0)):
			continue
		var at: Vector2 = vec(p["xy"])
		if hero_box.grow(0.18).has_point(at) and _free_slot() >= 0 and expansion_clear and body_count()<max_mass and visible(hero_box.get_center(),at,solids):
			_plates[id] = _slotted("body",_free_slot())
			events.append(_event("plate_moved",id,at,{"old":p["tag"],"new":"body"}))
	return events

## Last hit requests rollback with ledger still valid. Root suppresses door/save on death tick.
func hit(room: String,hero: Vector2,from: Vector2,max_mass: int = 8) -> bool:
	if invulnerable_ticks > 0:
		return true
	var ids: Array[String] = _body_ids()
	if ids.size() <= 1:
		last_reason = "Огонь погас"
		return false
	var id: String = ids.back()
	var side: float = signf(hero.x-from.x)
	if side == 0.0: side = 1.0
	var p: Dictionary = _loc("loose",room,hero+Vector2(side*0.7,0.14),"player",tick+SOFT_ANNEAL)
	p["hard_ready"] = tick+HARD_ANNEAL
	_plates[id] = p
	retract_blade(max_mass,room,hero)
	invulnerable_ticks = 42
	_pending.append(_event("hurt",id,hero,{"from":from,"old":"body","new":"loose"}))
	return true

func _local_point(id: String,room: String) -> Variant:
	if not _plates.has(id):
		return null
	var p: Dictionary = _plates[id]
	if p["tag"] == "fixture" and _fixtures.has(p.get("anchor")) and _fixtures[p["anchor"]].has(room):
		return vec(_fixtures[p["anchor"]][room])
	return vec(p["xy"]) if p.get("room") == room else null

func _near(id: String,room: String,hero: Vector2,reach: float = REACH) -> bool:
	var p: Variant = _local_point(id,room)
	return p != null and hero.distance_to(p) <= reach

func gather(id: String,room: String,hero: Vector2,clear: bool = true,solids: Array[Rect2] = []) -> bool:
	if not _plates.has(id) or not clear or _free_slot() < 0 or not _near(id,room,hero):
		return _reject("Нет свободного места или пластина далеко")
	var p: Dictionary = _plates[id]
	if p["tag"] not in RECOVERABLE+["fixture"] or tick < int(p.get("ready",0)):
		return _reject("Материал ещё закреплён или не остыл")
	if not visible(hero+Vector2(0,0.6),_local_point(id,room),solids):
		return _reject("Пластина за преградой")
	_plates[id] = _slotted("body",_free_slot())
	_pending.append(_event("plate_moved",id,hero,{"old":p["tag"],"new":"body"}))
	return true

func swap(incoming: String,outgoing: String,room: String,hero: Vector2,clear: bool = true,solids: Array[Rect2] = []) -> bool:
	if incoming == outgoing or not _plates.has(incoming) or not _plates.has(outgoing) or not clear or not _near(incoming,room,hero):
		return _reject("Обмен недоступен")
	var src: Dictionary = _plates[incoming]
	var out: Dictionary = _plates[outgoing]
	if out["tag"] != "body" or src["tag"] not in RECOVERABLE+["fixture"] or tick < int(src.get("ready",0)):
		return _reject("Нужна свободная или предложенная пластина")
	var at: Vector2 = _local_point(incoming,room)
	if not visible(hero+Vector2(0,0.6),at,solids):
		return _reject("Обмен через преграду невозможен")
	var dropped: Dictionary = _loc("loose",room,at,"world")
	if src["tag"] == "fixture":
		dropped = _loc("fixture",src["room"],vec(src["xy"]),"world")
		dropped["anchor"] = src["anchor"]
	_plates[outgoing] = dropped
	_plates[incoming] = _slotted("body",int(out["slot"]))
	_pending.append(_event("plate_moved",incoming,at,{"old":src["tag"],"new":"body","target":outgoing}))
	return true

func fixture_plate(fixture: String) -> String:
	for id: String in _plates:
		if _plates[id]["tag"] == "fixture" and _plates[id].get("anchor") == fixture:
			return id
	return ""

func offer(room: String,hero: Vector2,fixture: String = "ruta.bellows") -> String:
	if body_count() <= 1 or not _fixtures.has(fixture) or not _fixtures[fixture].has(room) or not fixture_plate(fixture).is_empty():
		_reject("Огонь нуждается в защите или место уже занято")
		return ""
	if hero.distance_to(vec(_fixtures[fixture][room])) > REACH:
		return ""
	var id: String = _body_ids().back()
	# Canonical position is first authored physical fixture, not mirrored visit.
	var rid: String = _fixtures[fixture].keys()[0]
	var p: Dictionary = _loc("fixture",rid,vec(_fixtures[fixture][rid]),"world")
	p["anchor"] = fixture
	_plates[id] = p
	_pending.append(_event("plate_moved",id,hero,{"old":"body","new":"fixture","target":fixture}))
	if first_gift.is_empty() and fixture == "ruta.bellows":
		first_gift = id
	return id

func carry(id: String,room: String,carrier: String,at: Vector2) -> bool:
	if not _plates.has(id):
		return false
	var p: Dictionary = _plates[id]
	if p.get("room") != room or p["tag"] not in ["loose","collector"] or not _carrier_known(room,carrier) or vec(p["xy"]).distance_to(at) > REACH:
		return false
	var cargo: Dictionary = _loc("carried",room,at,p["claim"],int(p.get("ready",0)))
	cargo["carrier"] = carrier
	cargo["mode"] = "held"
	cargo["hard_ready"] = int(p.get("hard_ready",0))
	cargo["auto_pickup"] = bool(p.get("auto_pickup",false))
	_plates[id] = cargo
	return true

func release_carried(id: String,room: String,at: Vector2) -> bool:
	if not _plates.has(id) or _plates[id]["tag"] != "carried" or _plates[id].get("room") != room:
		return false
	var p: Dictionary = _plates[id]
	var r: Dictionary = _loc("loose",room,at,p["claim"],int(p.get("ready",0)))
	r["hard_ready"] = int(p.get("hard_ready",0))
	r["auto_pickup"] = bool(p.get("auto_pickup",false))
	_plates[id] = r
	return true

func carrier_drop(room: String,carrier: String,at: Vector2) -> void:
	for id: String in _plates:
		var p: Dictionary = _plates[id]
		if p.get("room") == room and p["tag"] == "carried" and p.get("carrier") == carrier:
			release_carried(id,room,at)

func _support(p: Dictionary) -> Rect2:
	var at: Vector2 = vec(p["xy"])
	return Rect2(at-Vector2(0.65,0.16),Vector2(1.3,0.17))

func support_rects(room: String) -> Array[Rect2]:
	var result: Array[Rect2] = []
	for p: Dictionary in _plates.values():
		if p["tag"] == "support" and p.get("room") == room:
			result.append(_support(p))
	return result

func _anchor_exists(room: String,anchor: String) -> bool:
	if not _rooms.has(room): return false
	if anchor.begins_with("surface:"):
		var i: String = anchor.trim_prefix("surface:")
		return i.is_valid_int() and i.to_int() >= 0 and i.to_int() < 1000
	for f: Dictionary in _rooms[room].get("features",[]):
		if f["id"] == anchor: return true
	return false

func _join(anchor: String) -> Array:
	if not anchor.begins_with("join:"): return []
	var parts: PackedStringArray = anchor.split(":")
	if parts.size()!=3 or not parts[2] in ["-1","1"] or not manifest.has(parts[1]): return []
	return [parts[1],int(parts[2])]

func _weldable(room: String,anchor: String,at: Vector2) -> bool:
	var joint: Array = _join(anchor)
	if not joint.is_empty():
		var parent: Dictionary = _plates[joint[0]]
		return parent["tag"]=="support" and parent.get("room")==room and at.distance_to(vec(parent["xy"])+Vector2(1.25*joint[1],0))<=0.02
	for f: Dictionary in _rooms.get(room,{}).get("features",[]):
		if f.get("id") != anchor or vec(f["at"]).distance_to(at) > 0.02: continue
		return f.get("kind") in FOUNDATIONS or (f.get("kind") in ["route_joint","ending_socket"] and
			f.get("action") in ["weld","weld_draw","transfer","conduct"])
	return false

func _socket_open(room: String,anchor: String) -> bool:
	for p: Dictionary in _plates.values():
		if p["tag"] in ["support","fixture"] and p.get("room") == room and p.get("anchor") == anchor:
			return false
	return true

func weld(id: String,room: String,anchor: String,at: Vector2) -> bool:
	if not _enabled("weld") or heat < PULSE_COST or not _near(id,room,at,1.35) or not _weldable(room,anchor,at) or not _socket_open(room,anchor):
		return _reject("Нет совместимой кромки, свободной пластины или тепла")
	var p: Dictionary = _plates[id]
	if p["tag"] not in ["loose","lodged"] or p["claim"] != "player" or tick < int(p.get("ready",0)):
		return _reject("Пластина должна быть свободной и отожжённой")
	var r: Dictionary = _loc("support",room,at)
	r["anchor"] = anchor
	var proposed: Rect2 = _support(r)
	for existing: Rect2 in support_rects(room):
		if proposed.intersection(existing).size.x > 0.12 and proposed.intersection(existing).size.y>0.05:
			return _reject("Эта ступень наложилась бы на существующую")
	_plates[id] = r
	heat -= PULSE_COST
	return true

func _detach_dependents(parent_id: String,room: String) -> void:
	var children: Array[String] = []
	for child: String in _plates:
		var p: Dictionary = _plates[child]
		if p["tag"]=="support" and p.get("room")==room and p["anchor"].begins_with("join:"+parent_id+":"):
			children.append(child)
	for child: String in children:
		var p: Dictionary = _plates[child]
		_plates[child] = _loc("loose",room,vec(p["xy"]))
		_pending.append(_event("joint_broken",child,vec(p["xy"]),{"target":parent_id}))
		_detach_dependents(child,room)

func release(id: String,room: String) -> bool:
	if not _plates.has(id): return false
	var p: Dictionary = _plates[id]
	if p["tag"] != "support" or p.get("room") != room or p["claim"] != "player":
		return false
	_plates[id] = _loc("loose",room,vec(p["xy"]))
	_detach_dependents(id,room)
	_pending.append(_event("plate_moved",id,vec(p["xy"]),{"old":"support","new":"loose"}))
	return true

func pulse(room: String,hero: Vector2,aim: Vector2,solids: Array[Rect2]) -> Dictionary:
	if heat < PULSE_COST:
		last_reason = "Огонь набирает жар"
		return {"ok":false}
	var center: Vector2 = hero+Vector2(0,0.65)
	var reach: float = 7.5 if _enabled("conduct") else 2.6
	var direction: Vector2 = aim.normalized()
	var selected: String = str(preview_target(room,hero,aim,solids).get("id",""))
	if not selected.is_empty():
		var p: Dictionary = _plates[selected]
		var at: Vector2 = vec(p["xy"])
		if tick < int(p.get("ready",0)):
			if tick < int(p.get("hard_ready",0)):
				return {"ok":false,"reason":"Трещина ещё красная"}
			p["ready"] = tick
			heat -= PULSE_COST
			return _event("annealed",selected,at,{"ok":true})
		var f: Dictionary = _nearest_anchor(room,at,["weld_anchor","weld","weld_draw"],1.05)
		if p["tag"] in ["loose","lodged"] and not f.is_empty() and weld(selected,room,str(f["id"]),vec(f["at"])):
			return _event("welded",selected,vec(f["at"]),{"ok":true,"target":f["id"],"link":f.get("link","")})
		if _enabled("conduct"):
			p["warm_until"] = tick+300
			heat -= PULSE_COST
			if p["tag"] == "carried":
				return _event("conducted",selected,at,{"ok":true,"target":p["carrier"],"amount":3.0,"from":center})
			return _event("conducted",selected,at,{"ok":true,"target":p.get("anchor","")})
	last_reason = "На видимой линии нет совместимой собственной пластины"
	return {"ok":false,"reason":last_reason}

func transfer(id: String,room: String,hero: Vector2,destination: Vector2,solids: Array[Rect2],clear: bool = true) -> bool:
	if not _enabled("transfer") or not clear or not _plates.has(id) or not _near(id,room,destination,1.6) or hero.distance_to(destination)>8.0:
		return _reject("Нужна видимая подготовленная пластина и свободное место")
	var p: Dictionary = _plates[id]
	if p["tag"] not in ["loose","lodged","support"] or p["claim"] != "player" or int(p.get("warm_until",0)) <= tick:
		return _reject("Сначала прогрей пластину")
	var at: Vector2 = vec(p["xy"])
	if float(_first_wall(hero+Vector2(0,0.62),at,solids,0.0)["t"]) < 0.92:
		return _reject("Путь огня перекрыт")
	for key: String in _plates:
		if _plates[key]["tag"] in SLOTTED:
			_plates[key] = _loc("loose",room,hero+Vector2(0,0.12))
	_plates[id] = _slotted("body",0)
	if p["tag"]=="support": _detach_dependents(id,room)
	_pending.append(_event("flame_transferred",id,destination,{"from":hero}))
	return true

func settle_room(room: String,collector: Vector2) -> void:
	retract_blade()
	for id: String in _plates:
		var p: Dictionary = _plates[id]
		if p.get("room") == room and p["tag"] in ["flight","return","carried"]:
			var n: Dictionary = _loc("collector",room,collector+Vector2(0,0.12),p["claim"],int(p.get("ready",0)))
			n["hard_ready"] = int(p.get("hard_ready",0))
			n["auto_pickup"] = bool(p.get("auto_pickup",false))
			_plates[id] = n
	_actor_history.clear()

func deflect(id: String,room: String,velocity: Vector2) -> bool:
	if not _plates.has(id) or not velocity.is_finite() or velocity.length_squared() < 0.1:
		return false
	var p: Dictionary = _plates[id]
	if p.get("room") != room or (p["tag"] != "flight" and not (p["tag"] == "carried" and p.get("mode") == "embedded")):
		return false
	var old: Vector2 = vec(p["xy"])
	var d: Vector2 = velocity.limit_length(30.0)
	var n: Dictionary = _loc("flight",room,old+d.normalized()*0.16)
	_pass += 1
	n["pass"] = _pass
	n["velocity"] = xy(d)
	n["ignore_carrier"] = str(p.get("carrier",""))
	n["ignore_until"] = tick+4
	_plates[id] = n
	return true

func preview_target(room: String,hero: Vector2,aim: Vector2,solids: Array[Rect2]) -> Dictionary:
	var center: Vector2 = hero+Vector2(0,0.65)
	var reach: float = 7.5 if _enabled("conduct") else 2.6
	var best: float = INF
	var result: Dictionary = {}
	for id: String in _plates:
		var p: Dictionary = _plates[id]
		if p.get("room") != room or p["claim"] != "player" or p["tag"] not in ["loose","lodged","collector","support","carried"]:
			continue
		var at: Vector2 = vec(p["xy"])
		var dist: float = center.distance_to(at)
		if dist > reach: continue
		var offset: float = 1.0-aim.normalized().dot((at-center).normalized()) if dist > 0.01 else 0.0
		if dist>1.3 and offset>0.6: continue
		if float(_first_wall(center,at,solids,0.0)["t"]) < 0.93: continue
		var score: float = dist*0.15+offset*2.0
		if score < best:
			best = score; result = _present(id,p)
	return result

func _carrier_known(room: String,carrier: String) -> bool:
	if not _rooms.has(room): return false
	var owner: Dictionary = _rooms[room]
	for a: Dictionary in owner.get("encounters",[]):
		if carrier == a["id"] or (a["enemy"] == "singers" and carrier == str(a["id"])+".echo"):
			return true
	return owner.get("boss") != null and (carrier==room+".boss" or (owner.get("boss")=="choir" and carrier==room+".boss.echo"))

func _whole(value: Variant,lo: int,hi: int) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value)==floorf(float(value)) and float(value)>=lo and float(value)<=hi

func _point(value: Variant) -> bool:
	return value is Array and value.size()==2 and (value[0] is int or value[0] is float) and (value[1] is int or value[1] is float) and vec(value).is_finite()

func _position_valid(room: String,value: Variant) -> bool:
	if not _rooms.has(room) or not _point(value): return false
	var p: Vector2 = vec(value)
	var size: Vector2 = vec(_rooms[room]["size"])
	return p.x >= -4 and p.y >= -6 and p.x <= size.x+4 and p.y <= size.y+4

func room_exists(room: String) -> bool:
	return _rooms.has(room)

func position_valid(room: String,raw: Variant) -> bool:
	return _position_valid(room,raw)

func snapshot() -> Dictionary:
	var learned: Array[String] = []
	for key: String in ABILITIES:
		if _enabled(key):
			learned.append(key)
	return {"tick":tick,"heat":heat,"abilities":learned,"first_gift":first_gift,"pass":_pass,
		"invulnerable_ticks":invulnerable_ticks,"room":_active_room,"plates":_plates.duplicate(true)}

## Reject unparseable, incomplete or inconsistent state before replacing any live data.
func validate_snapshot(s: Variant) -> bool:
	if not s is Dictionary: return false
	for key: String in ["tick","heat","abilities","first_gift","pass","invulnerable_ticks","room","plates"]:
		if not s.has(key): return false
	if not _whole(s["tick"],0,2147483647) or not _whole(s["heat"],0,100) or not _whole(s["pass"],0,2147483647) or not _whole(s["invulnerable_ticks"],0,42):
		return false
	if not s["room"] is String or not _rooms.has(s["room"]) or not s["abilities"] is Array or not s["plates"] is Dictionary: return false
	if not s["first_gift"] is String or (s["first_gift"] != "" and not manifest.has(s["first_gift"])): return false
	var a: Array = s["abilities"]
	var seen: Dictionary = {}
	for k: Variant in a:
		if not k is String or k not in ABILITIES or seen.has(k): return false
		seen[k] = true
	if ("draw" in a or "weld" in a) and "return_cut" not in a: return false
	if "conduct" in a and ("draw" not in a or "weld" not in a): return false
	if "transfer" in a and "conduct" not in a: return false
	var p: Dictionary = s["plates"]
	if p.size() != manifest.size(): return false
	var count: int = 0
	var blades: int = 0
	var slots: Dictionary = {}
	var sockets: Dictionary = {}
	for id: String in manifest:
		if not p.has(id) or not p[id] is Dictionary: return false
		var rec: Dictionary = p[id]
		if not rec.get("tag") is String or rec["tag"] not in TAGS or rec.get("claim") not in ["player","world"]:
			return false
		var tag: String = rec["tag"]
		if not _whole(rec.get("ready",0),0,2147483647) or not _whole(rec.get("hard_ready",0),0,2147483647) or not _whole(rec.get("warm_until",0),0,2147483647): return false
		if rec.has("auto_pickup") and not rec["auto_pickup"] is bool: return false
		if rec.has("fall") and (not (rec["fall"] is int or rec["fall"] is float) or not is_finite(float(rec["fall"])) or float(rec["fall"])>10.1 or float(rec["fall"])<0): return false
		if not _whole(rec.get("ignore_until",0),0,2147483647) or not rec.get("ignore_carrier","") is String: return false
		if tag in SLOTTED+["flight","return"] and rec["claim"] != "player": return false
		if tag in SLOTTED:
			if not _whole(rec.get("slot"),0,7) or slots.has(int(rec["slot"])): return false
			slots[int(rec["slot"])] = true
			count += int(tag == "body")
			blades += int(tag == "weapon")
			continue
		if not rec.get("room") is String or not _position_valid(rec["room"],rec.get("xy")): return false
		var rid: String = rec["room"]
		if tag in ["flight","return"]:
			if rid != s["room"] or not _whole(rec.get("pass"),1,int(s["pass"])): return false
			if tag == "flight":
				if not _point(rec.get("velocity")) or vec(rec["velocity"]).length() > 80.0: return false
			else:
				if not rec.get("hit") is Array: return false
				var hits: Dictionary = {}
				for h: Variant in rec["hit"]:
					if not h is String or hits.has(h) or (not _carrier_known(rid,h) and not _anchor_exists(rid,h)): return false
					hits[h] = true
		if tag == "carried" and (rid!=s["room"] or not rec.get("carrier") is String or not _carrier_known(rid,rec["carrier"]) or rec.get("mode") not in ["held","embedded"]): return false
		if tag in ["lodged","support","fixture"]:
			if not rec.get("anchor") is String: return false
			var anchor: String = rec["anchor"]
			if tag == "fixture":
				if not _fixtures.has(anchor) or not _fixtures[anchor].has(rid): return false
			elif tag=="support" and anchor.begins_with("join:"):
				var link: Array = _join(anchor)
				if link.is_empty() or not p.get(link[0]) is Dictionary: return false
				var parent: Dictionary = p[link[0]]
				if parent.get("tag")!="support" or parent.get("room")!=rid or not _point(parent.get("xy")): return false
				if vec(rec["xy"]).distance_to(vec(parent["xy"])+Vector2(1.25*link[1],0))>0.02: return false
				var chain: Dictionary = {id:true}
				while not link.is_empty():
					if chain.has(link[0]) or not p.get(link[0]) is Dictionary: return false
					chain[link[0]]=true
					link=_join(str(p[link[0]].get("anchor","")))
			elif tag=="support":
				if not _weldable(rid,anchor,vec(rec["xy"])): return false
			elif not _anchor_exists(rid,anchor): return false
			if tag in ["support","fixture"]:
				var key: String = anchor if tag=="fixture" else rid+"/"+anchor
				if sockets.has(key): return false
				sockets[key] = true
	return count>=1 and blades<=2 and (blades==0 or "draw" in a)

func restore(s: Dictionary) -> bool:
	if not validate_snapshot(s):
		return _reject("Повреждён учёт стекла")
	tick = int(s["tick"])
	heat = int(s["heat"])
	invulnerable_ticks = int(s["invulnerable_ticks"])
	_pass = int(s["pass"])
	first_gift = s["first_gift"]
	_active_room = s["room"]
	abilities.clear()
	for k: String in s["abilities"]:
		abilities[k] = true
	_plates = s["plates"].duplicate(true)
	_canonical_order()
	for rec: Dictionary in _plates.values():
		for key: String in ["slot","ready","hard_ready","warm_until","ignore_until","pass"]:
			if rec.has(key): rec[key] = int(rec[key])
		for key: String in ["xy","velocity"]:
			if rec.has(key): rec[key] = xy(vec(rec[key]))
	_actor_history.clear()
	_pending.clear()
	return true

var _pending: Array[Dictionary] = []

func drain_events() -> Array[Dictionary]:
	var events: Array[Dictionary] = _pending.duplicate()
	_pending.clear()
	return events

## A weld can pin a foe only when its embedded pane actually meets compatible geometry.
## The room runtime owns limb contact and the resulting short stagger; the ledger owns heat
## and the pane itself. Cannot turn an actor's plate into a second permanent support.
func pin_embedded(id: String,room: String,carrier: String,hero: Vector2,limb_touching: bool,solids: Array[Rect2] = []) -> bool:
	if not limb_touching or not _enabled("weld") or not _plates.has(id) or heat<PULSE_COST:
		return _reject("Для прихвата нужен стык конечности со стеклом")
	var p: Dictionary = _plates[id]
	if p.get("room")!=room or p["tag"]!="carried" or p.get("carrier")!=carrier or p.get("mode")!="embedded" or p["claim"]!="player" or tick<int(p.get("ready",0)):
		return false
	var center: Vector2 = hero+Vector2(0,0.65)
	var position: Vector2 = vec(p["xy"])
	if center.distance_to(position)>2.6 or not visible(center,position,solids):
		return false
	heat-=PULSE_COST
	p["ready"]=tick+36
	p["hard_ready"]=tick+36
	p["warm_until"]=tick+36
	_pending.append(_event("pinned",id,position,{"target":carrier,"amount":0.2}))
	return true
