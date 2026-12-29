class_name GlazierSession
extends RefCounted
## The composition root for simulation: no rendering or input-device APIs.
## One fixed tick is called by the regular game and by command replay tests.

var world: Dictionary
var rooms: Dictionary = {}
var flags: Dictionary = {}
var visited: Array = []
var memory: Dictionary = {}
var room_id := ""
var room_data: Dictionary = {}
var player: GlazierPlayer
var ledger: GlazierLedger
var chamber: GlazierRoom
var store: GlazierSaveStore
var safe: Dictionary = {}
var ending := ""
var active := false
var events: Array[Dictionary] = []
var selected_slot := 7
var pending_swap := ""
var pending_offer := false
var offer_until := 0
var swap_until := 0
var active_ticks := 0
var save_error := ""

func setup(data: Dictionary, save_path: String) -> void:
	world = data
	for r: Dictionary in data.rooms:
		rooms[String(r.id)] = r
	ledger = GlazierLedger.new()
	ledger.new_game(world)
	player = GlazierPlayer.new()
	chamber = GlazierRoom.new()
	chamber.configure(world)
	store = GlazierSaveStore.new()
	store.configure(save_path, ledger)
	var owner: WeakRef = weakref(self)
	store.snapshot_validator = func(s: Dictionary) -> bool:
		var session: GlazierSession = owner.get_ref()
		return session != null and session._validate_snapshot(s)

func load_available() -> Dictionary:
	return store.load_bundle()

func new_game() -> void:
	ledger.new_game(world)
	flags.clear()
	visited.clear()
	memory.clear()
	safe.clear()
	ending = ""
	room_id = ""
	events.clear()
	pending_swap = ""
	pending_offer = false
	active_ticks = 0
	active = true
	_enter(String(world.start), _vec(rooms[world.start].spawn), false)
	checkpoint()

func resume(data: Dictionary) -> bool:
	if not data.has("resume") or not data.has("safe"):
		return false
	var snapshot: Dictionary = data.resume
	var saved_safe: Dictionary = data.safe
	if not _validate_snapshot(snapshot) or not _validate_snapshot(saved_safe):
		return false
	# Validate both ledgers before exposing either world.
	var original := ledger.snapshot()
	if not ledger.restore(saved_safe.ledger):
		return false
	if not ledger.restore(snapshot.ledger):
		ledger.restore(original)
		return false
	safe = saved_safe.duplicate(true)
	_apply(snapshot)
	active = true
	_notice("Продолжаем работу.")
	return true

func _validate_snapshot(s: Dictionary) -> bool:
	if not s.has("room") or not rooms.has(s.room): return false
	if not s.has("pos") or not s.pos is Array or s.pos.size() != 2: return false
	var p := _vec(s.pos)
	var bounds := _vec(rooms[s.room].size)
	if not p.is_finite() or p.x < -0.5 or p.x > bounds.x + 0.5 or p.y < -2.0 or p.y > bounds.y + 2.0: return false
	if not (s.has("ledger") and s.ledger is Dictionary and s.has("flags") and s.flags is Dictionary and s.has("memory") and s.memory is Dictionary and s.has("visited") and s.visited is Array): return false
	for id: Variant in s.memory:
		if not id is String or not rooms.has(id) or not chamber.validate_memory(id,s.memory[id]): return false
	for id: Variant in s.visited:
		if not id is String or not rooms.has(id): return false
	for a: Dictionary in world.abilities:
		if (a.id in s.ledger.get("abilities",[])) != bool(s.flags.get(a.id,false)): return false
	var body_mass := 0
	for pane: Dictionary in s.ledger.get("plates",{}).values():
		if pane.get("tag","")=="body": body_mass += 1
	var fixed: Array[Rect2] = []
	var room: Dictionary = rooms[s.room]
	for i: int in range(int(room.floorCount)):
		var a: Array = room.solids[i]
		fixed.append(Rect2(float(a[0]),float(a[1]),float(a[2]),float(a[3])))
	if not player.can_stand(p,body_mass,fixed): return false
	return true

func _apply(s: Dictionary) -> void:
	room_id = ""
	flags = s.flags.duplicate(true)
	memory = s.memory.duplicate(true)
	visited = s.visited.duplicate(true)
	ending = String(s.get("ending", ""))
	active_ticks = int(s.get("active_ticks", 0))
	_sync_abilities()
	_enter(String(s.room), _vec(s.pos), false)
	pending_swap = ""
	pending_offer = false

func snapshot() -> Dictionary:
	var saved_memory := memory.duplicate(true)
	if not room_id.is_empty(): saved_memory[room_id] = chamber.snapshot()
	return {"ledger": ledger.snapshot(), "room": room_id, "pos": [player.pos.x, player.pos.y],
		"flags":flags.duplicate(true), "visited":visited.duplicate(), "memory":saved_memory,
		"ending":ending, "active_ticks":active_ticks}

func save() -> bool:
	if not active or room_id.is_empty() or ledger.body_count() < 1: return false
	if safe.is_empty(): safe = snapshot()
	var ok := store.save_bundle(snapshot(), safe)
	if not ok:
		save_error = store.last_error
		_notice("Не удалось сохранить: " + save_error)
	else:
		save_error = ""
		_emit("saved", {"room":room_id})
	return ok

func checkpoint() -> void:
	if ledger.body_count() < 1: return
	safe = snapshot()
	if save(): _emit("checkpoint", {"position":player.pos})

func recover() -> bool:
	if safe.is_empty() or not ledger.restore(safe.ledger): return false
	_apply(safe)
	active = true
	_notice("Огонь возвращён к последней безопасной печи.")
	_emit("checkpoint", {"position":player.pos})
	save()
	return true

func _enter(id: String, at: Vector2, settle: bool = true) -> void:
	if settle and not room_id.is_empty():
		ledger.retract_blade(_mass_limit(),room_id,player.pos)
		ledger.settle_room(room_id, _vec(room_data.collector))
		memory[room_id] = chamber.snapshot()
	room_id = id
	ledger.enter_room(id)
	room_data = rooms[id]
	chamber.enter(room_data, flags, memory.get(id, {}))
	player.reset(at)
	player.set_position(at,ledger.body_count())
	if not visited.has(id): visited.append(id)
	pending_swap = ""
	pending_offer = false
	_emit("room_entered", {"room":id, "region":room_data.region, "position":at})
	if settle:
		# Boss attempts start with a valid snapshot outside the engagement.
		if room_data.boss != null and not flags.get(String(room_data.boss), false):
			checkpoint()
		else: save()

func _sync_abilities() -> void:
	for a: Dictionary in world.abilities:
		ledger.abilities[String(a.id)] = bool(flags.get(a.id, false))

func _vec(v: Variant) -> Vector2:
	if v is Vector2: return v
	if v is Array and v.size() >= 2: return Vector2(float(v[0]), float(v[1]))
	return Vector2.ZERO

func _emit(kind: String, detail: Dictionary = {}) -> void:
	var e := detail.duplicate(true)
	e["kind"] = kind
	events.append(e)

func _notice(message: String) -> void:
	_emit("notice", {"text": message})

func drain() -> Array[Dictionary]:
	var result := events
	events = []
	return result

func _ability(flag: String) -> void:
	if flags.get(flag, false): return
	flags[flag] = true
	_sync_abilities()
	for a: Dictionary in world.abilities:
		if String(a.id) == flag:
			_notice(String(a.name) + " · " + String(a.discovery))
			_emit("ability", {"id":flag,"position":player.pos})
			break
	checkpoint()

func _impact(from: Vector2) -> bool:
	if ledger.invulnerable_ticks > 0 or player.dodge_ticks > 0: return true
	var before := ledger.body_count()
	var alive := ledger.hit(room_id, player.pos, from, _mass_limit())
	if not alive:
		_emit("died", {"position":player.pos})
		recover()
		return false
	if ledger.body_count() < before:
		player.hurt(from, ledger.body_count())
	return true

func _anchor_features(action: String = "") -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for f: Dictionary in room_data.features:
		var kind := String(f.kind)
		var associated := String(f.get("action",""))
		var allowed: bool = (kind in ["weld_anchor","draw_hook","heat_seam","flame_socket"]) or (kind == "route_joint" and not flags.get(String(f.id),false)) or (kind == "ending_socket" and flags.get("last_form",false) and ending.is_empty())
		if not allowed: continue
		if action == "" or associated == action or (associated=="weld_draw" and action in ["weld","draw"]) or (action == "weld" and kind == "weld_anchor") or (action == "draw" and kind == "draw_hook") or (action == "conduct" and kind == "heat_seam") or (action == "transfer" and kind == "flame_socket"):
			result.append(f)
	return result

func _anchor_boxes() -> Array[Rect2]:
	var result: Array[Rect2] = []
	for f: Dictionary in _anchor_features():
		if f.kind == "draw_hook" or (f.kind == "route_joint" and f.action in ["return_cut","draw"]): continue
		var at := _vec(f.at)
		result.append(Rect2(at-Vector2(0.13,0.13),Vector2(0.26,0.26)))
	return result

func _aim_feature(action: String, aim: Vector2, reach: float) -> Dictionary:
	var best := {}
	var best_score := -1000.0
	var origin := player.pos + Vector2(0,0.75)
	for f: Dictionary in _anchor_features(action):
		var d := _vec(f.at)-origin
		var distance := d.length()
		if distance > reach: continue
		var angle := 1.0 if distance < 0.25 else aim.dot(d.normalized())
		if distance > 1.1 and angle < 0.55: continue
		var score := angle * 2.0 - distance * 0.1
		if score > best_score:
			best_score = score
			best = f
	return best

func _near_plate(at: Vector2, reach: float, kinds: Array) -> Dictionary:
	var best := {}
	var distance := reach
	for p: Dictionary in ledger.view(room_id):
		if not String(p.kind) in kinds: continue
		var d := _vec(p.xy).distance_to(at)
		if d < distance:
			distance = d
			best = p
	return best

func _joint(action: String, at: Vector2) -> void:
	_consume(chamber.use_joint(action, at, 1.35))

func _finish(variant: String) -> void:
	if not flags.get("last_form",false) or not ending.is_empty(): return
	ending = variant
	for choice: Dictionary in world.ending.variants:
		if choice.id == variant:
			_notice(String(choice.text))
			_emit("ending", {"variant":variant,"text":String(choice.text),"after":String(choice.after),"position":player.pos})
	checkpoint()

func _blocking_rects() -> Array[Rect2]:
	var r := chamber.solids().duplicate()
	r.append_array(chamber.one_ways())
	r.append_array(ledger.support_rects(room_id))
	for platform: Dictionary in chamber.moving_platforms():
		if platform.get("rect") is Rect2: r.append(platform.rect)
	return r

func _mass_limit() -> int:
	return 8 if player.can_stand(player.pos,8,_blocking_rects()) else 3

func _heat(aim: Vector2) -> void:
	var obstacles := _blocking_rects()
	var candidate := ledger.preview_target(room_id,player.pos,aim,obstacles)
	if candidate.get("kind","")=="carried":
		var carrier:=String(candidate.get("carrier",""))
		if chamber.pin_candidate(carrier) and ledger.pin_embedded(String(candidate.id),room_id,carrier,player.pos,true,obstacles):
			_consume(chamber.damage(carrier,0.2,player.pos,"weld"))
			_emit("welded",{"position":_vec(candidate.xy),"id":candidate.id})
			return
	var f := _aim_feature("weld",aim,2.7)
	if not f.is_empty() and ledger.abilities.get("weld",false):
		var at := _vec(f.at)
		var pane := _near_plate(at,0.9,["lodged","loose"])
		if not pane.is_empty() and ledger.visible(player.pos+Vector2(0,0.65),at,obstacles) and ledger.weld(String(pane.id),room_id,String(f.id),at):
			_emit("welded",{"position":at,"id":pane.id})
			_joint("weld",at)
			if f.kind == "ending_socket": _finish(String(f.variant))
			return
	var response := ledger.pulse(room_id,player.pos,aim,obstacles)
	if not bool(response.get("ok",false)):
		_notice(String(response.get("reason",ledger.last_reason)))
		return
	_consume([response])

func _transfer(aim: Vector2) -> void:
	if not ledger.abilities.get("transfer",false): return
	var target := _aim_feature("transfer",aim,8.0)
	var pane := {}
	if not target.is_empty(): pane = _near_plate(_vec(target.at),1.1,["lodged","loose","support"])
	if pane.is_empty():
		var origin := player.pos+Vector2(0,0.7)
		var best := -1000.0
		for p: Dictionary in ledger.view(room_id):
			if not p.kind in ["lodged","loose","support"]: continue
			var d := _vec(p.xy)-origin
			if d.length() < 0.6 or d.length() > 8.0 or d.normalized().dot(aim) < 0.7: continue
			var score := d.normalized().dot(aim)*2.0-d.length()*0.03
			if score > best: best=score; pane=p
	if pane.is_empty(): _notice("Нет подготовленной пластины на линии."); return
	var destination := _vec(pane.xy)
	var solid := _blocking_rects()
	if pane.get("kind","")=="support" and pane.get("rect") is Rect2: solid.erase(pane.rect)
	# The destination may be recovered from a support; all other physical glass remains solid.
	var feet := destination
	for offset: float in [0.0,0.16,0.35,0.6,0.9,-0.16]:
		var try_feet := destination + Vector2(0,offset)
		if player.can_stand(try_feet,1,solid): feet=try_feet; break
	var clear := player.can_stand(feet,1,solid)
	if ledger.transfer(String(pane.id),room_id,player.pos,feet,_blocking_rects(),clear):
		player.set_position(feet,1)
		_joint("transfer",destination)
		if not target.is_empty() and target.kind == "ending_socket" and destination.distance_to(_vec(target.at))<=1.1: _finish(String(target.variant))
	else: _notice("Пламя не может собраться у этой кромки.")

func _selected_body() -> String:
	var body := ledger.body_view()
	for p: Dictionary in body:
		if int(p.get("slot",-1)) == selected_slot: return String(p.id)
	if not body.is_empty(): return String(body.back().id)
	return ""

func _pickups() -> void:
	if ledger.body_count() >= 8: return
	var p := _near_plate(player.pos+Vector2(0,0.45),0.72,["loose","collector","stock"])
	if p.is_empty() or String(p.get("claim","")) == "world": return
	var clear := player.can_stand(player.pos,ledger.body_count()+1,_blocking_rects())
	ledger.gather(String(p.id),room_id,player.pos,clear,_blocking_rects())

func interaction_options() -> Array[Dictionary]:
	var options := chamber.interactions(player.pos,flags)
	var pane := _near_plate(player.pos+Vector2(0,0.5),1.45,["loose","collector","stock","lodged"])
	if not pane.is_empty():
		var at := _vec(pane.xy)
		options.append({"kind":"plate","id":pane.id,"plate":pane,"position":at,
			"name":"Пластина · "+String(pane.get("mark","")),"distance":player.pos.distance_to(at),"locked":false})
	options.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return float(a.get("distance",100.0)) < float(b.get("distance",100.0)))
	return options

func _interact_plate(pane: Dictionary) -> void:
	if ledger.body_count()<8:
		if ledger.gather(String(pane.id),room_id,player.pos,player.can_stand(player.pos,ledger.body_count()+1,_blocking_rects()),_blocking_rects()):
			pending_swap = ""
	elif pending_swap == String(pane.id):
		if ledger.swap(String(pane.id),_selected_body(),room_id,player.pos,true,_blocking_rects()):
			_notice("Пластина заменена. Прежняя осталась здесь.")
			checkpoint()
		pending_swap = ""
	else:
		pending_swap = String(pane.id)
		swap_until=active_ticks+180
		_notice("F ещё раз: заменить выбранную пластину " + str(selected_slot+1) + " · " + String(pane.get("mark","")))

func _interact() -> void:
	var options := interaction_options()
	if not options.is_empty():
		var i: Dictionary = options.front()
		var kind := String(i.kind)
		if bool(i.get("locked",false)):
			_notice("Путь закрыт. " + String(i.get("action","")) + " " + str(i.get("missing",[])))
			return
		match kind:
			"furnace":
				checkpoint()
				_notice("Безопасный снимок у печи.")
				return
			"plate":
				_interact_plate(i.plate)
				return
			"door":
				if bool(i.get("locked",false)):
					_notice(String(i.get("text","Стеклянный шов ещё закрыт.")))
					return
				var dst := String(i.get("dst",""))
				if rooms.has(dst):
					var at := _vec(i.get("at_dst",i.get("spawn",rooms[dst].spawn)))
					_enter(dst,at,true)
					return
			"learn","lever","witness":
				_ability(String(i.flag))
				if not String(i.get("text","")).is_empty(): _notice(String(i.text))
				return
			"epilogue":
				if ending.is_empty():
					_notice("Сначала заверши заказ в Последней форме.")
					return
				flags["credits"] = true
				checkpoint()
				_emit("credits", {"lines":world.ending.credits})
				return
			"npc":
				_notice(chamber.line(String(i.npc),flags,ending))
				return
			"gift_fixture":
				if not pending_offer:
					pending_offer = true
					offer_until=active_ticks+180
					_notice("F ещё раз: оставить одну свою пластину для меха.")
				else:
					pending_offer = false
					var gift := ledger.offer(room_id,player.pos,String(i.get("fixture","ruta.bellows")))
					if not gift.is_empty():
						flags["offered"] = true
						_emit("signature",{"id":gift,"position":player.pos})
						_notice("Рута: Теперь воздух идёт в обе стороны.")
						checkpoint()
				return
			"gift_view":
				var gift := ledger.fixture_plate(String(i.get("fixture","ruta.bellows")))
				if gift.is_empty(): _notice(String(i.get("before" if ledger.first_gift.is_empty() else "empty","Мех работает.")))
				else:
					_emit("signature",{"id":gift,"position":player.pos})
					_notice(String(i.get("original" if ledger.first_gift==gift else "other","Этот звон тебе знаком.")) + " F ещё раз — забрать / обменять.")
					if pending_swap == gift:
						var clear := player.can_stand(player.pos,ledger.body_count()+1,_blocking_rects())
						var ok := ledger.gather(gift,room_id,player.pos,clear,_blocking_rects()) if ledger.body_count()<8 else ledger.swap(gift,_selected_body(),room_id,player.pos,true,_blocking_rects())
						if ok: checkpoint()
						pending_swap = ""
					else: pending_swap=gift; swap_until=active_ticks+180
				return
			"ending_socket":
				_notice("Заверши заказ стеклом: " + ("Спайка (Q)" if i.action=="weld" else "Перенос пламени (G)") + ".")
				return
			"inscription","landmark":
				_notice(String(i.get("text","")))
				return
	pending_swap = ""
	pending_offer = false

func _consume(items: Array) -> bool:
	for item: Dictionary in items:
		var kind := String(item.get("kind",""))
		match kind:
			"hero_hit":
				if not _impact(_vec(item.get("from",item.get("position",Vector2.ZERO)))): return false
			"plate_hit":
				var target := String(item.get("target",""))
				var responses := chamber.damage(target,float(item.get("amount",1.0)),_vec(item.get("from",player.pos)),String(item.get("hit_kind","shot")))
				for reply: Dictionary in responses:
					if reply.kind=="reflect":
						var v := (_vec(item.get("from",player.pos))-_vec(item.get("position",player.pos))).normalized()*12.0
						ledger.deflect(String(item.get("id","")),room_id,v)
				if not _consume(responses): return false
			"cut":
				_joint("return_cut",_vec(item.get("position",Vector2.ZERO)))
			"welded":
				_joint("weld",_vec(item.get("position",Vector2.ZERO)))
			"conducted":
				_joint("conduct",_vec(item.get("position",Vector2.ZERO)))
				if item.has("amount") and chamber.actor_boxes().has(item.get("target","")):
					_consume(chamber.damage(String(item.target),float(item.amount),_vec(item.get("from",player.pos)),"conduct"))
			"deflect":
				ledger.deflect(String(item.get("id","")),room_id,_vec(item.get("velocity",Vector2.ZERO)))

			"boss_defeated":
				_ability(String(item.get("target",item.get("id",""))))
			"joint_opened","joint_latched":
				var flag := String(item.get("flag",item.get("subject",item.get("id",""))))
				if not flag.is_empty():
					flags[flag]=true
					_notice(String(item.get("text","Шов открыт.")))
					checkpoint()
			"carrier_take":
				ledger.carry(String(item.get("id","")),room_id,String(item.get("subject","")),_vec(item.get("position",Vector2.ZERO)))
			"carrier_drop":
				ledger.carrier_drop(room_id,String(item.get("subject","")),_vec(item.get("position",Vector2.ZERO)))
		events.append(item)
	return true

func tick(command: Dictionary) -> void:
	if not active: return
	active_ticks += 1
	if pending_offer and active_ticks>offer_until: pending_offer=false
	if not pending_swap.is_empty() and active_ticks>swap_until: pending_swap=""
	if command.has("slot"): selected_slot=clampi(int(command.slot),0,7)
	var solids := chamber.solids()
	var one_ways := chamber.one_ways().duplicate()
	one_ways.append_array(ledger.support_rects(room_id))
	var current_room := room_id
	var actor_events := chamber.step(player.pos,player.box(),ledger.view(room_id),1.0/60.0)
	if not _consume(actor_events): return
	player.step(command,solids,one_ways,ledger.body_count(),ledger.abilities,chamber.moving_platforms())
	if player.jumped: _emit("jump",{"position":player.pos})
	if player.landed: _emit("land",{"position":player.pos})
	if player.pos.y < -3.0:
		_emit("died",{"position":player.pos})
		recover()
		return
	var aim := _vec(command.get("aim",Vector2(player.facing,0))).normalized()
	if aim.length_squared()<0.1: aim=Vector2(player.facing,0)
	if player.blade_request == 0: ledger.retract_blade(_mass_limit(),room_id,player.pos)
	elif player.blade_request > 0:
		if not ledger.begin_blade(player.blade_request): player.cancel_extension()
		else:
			var anchors := {}
			for f: Dictionary in _anchor_features("draw"): anchors[String(f.id)] = _vec(f.at)
			var hook_id := player.hook_for(anchors,solids)
			if not hook_id.is_empty():
				if player.begin_hook(anchors[hook_id]):
					_joint("draw",anchors[hook_id])
	if not player.blocked_platform.is_empty(): chamber.stop_platform(player.blocked_platform,player.blocked_platform_delta)
	if player.attack_hit:
		var targets := player.melee_hits(chamber.actor_boxes(),solids)
		_emit("strike",{"position":player.pos})
		for actor: String in targets:
			_consume(chamber.damage(actor,2.0 if player.attack=="extended" else 1.0,player.pos,"melee"))
	if command.get("shot_pressed",false):
		ledger.launch(room_id,player.pos+Vector2(0,0.8),aim)
	if command.get("recall_pressed",false): ledger.recall(room_id)
	if command.get("heat_pressed",false): _heat(aim)
	if command.get("transfer_pressed",false): _transfer(aim)
	var hits := chamber.actor_boxes()
	var projectile_solids := solids.duplicate()
	projectile_solids.append_array(chamber.one_ways())
	projectile_solids.append_array(_anchor_boxes())
	var expansion_clear := player.can_stand(player.pos,mini(8,ledger.body_count()+1),_blocking_rects())
	if not _consume(ledger.step(room_id,player.pos,player.box(),projectile_solids,hits,expansion_clear,chamber.moving_platforms(),_mass_limit())): return
	_pickups()
	_consume(ledger.drain_events())
	if command.get("interact_pressed",false): _interact()
	if current_room!=room_id: return
	if command.get("release_pressed",false):
		var p := _near_plate(player.pos+aim*1.1,1.65,["support"])
		if not p.is_empty():
			var rect:Rect2=p.get("rect",Rect2())
			if absf(player.pos.y-rect.end.y)<0.14 and player.pos.x>=rect.position.x and player.pos.x<=rect.end.x:
				_notice("Сойди на другую опору, прежде чем разбирать эту.")
			else: ledger.release(String(p.id),room_id)
	if current_room == room_id:
		_consume(ledger.drain_events())
		player.invulnerable_ticks = ledger.invulnerable_ticks

func view_state() -> Dictionary:
	var s: Dictionary = chamber.view()
	s["player"]={"pos":player.pos,"vel":player.vel,"facing":player.facing,"grounded":player.grounded,
		"pose":player.pose,"pose_time":player.pose_time,"mass":ledger.body_count(),"body":ledger.body_view(),
		"attack_aim":player.attack_aim,"attack_ticks":player.attack_ticks,"attack_hit":player.attack_hit,"attack_reach":player.attack_reach,"height":player.height,"hook_active":player.hook_active,"hook_target":player.hook_target,
		"heat":ledger.heat,"attack":player.attack,"aim":player.attack_aim if player.attack!="idle" else player.aim,"invulnerable_ticks":ledger.invulnerable_ticks}
	s["plates"]=ledger.view(room_id)
	s["flags"]=flags
	s["room"]=room_data
	s["room_id"]=room_id
	s["abilities"]=ledger.abilities
	s["selected_slot"]=selected_slot
	s["ending"]=ending
	s["options"]=interaction_options()
	s["active_ticks"]=active_ticks
	return s
