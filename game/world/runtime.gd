class_name GlazierRoom
extends RefCounted
## Room-local simulation. No access to input, inventory counts, scene nodes,
## audio or save files. The caller commits authoritative ownership/flags.
const Encounters = preload("res://game/world/encounters.gd")
var room: Dictionary = {}
var flags: Dictionary = {}
var world: Dictionary = {}
var joints: Dictionary = {}
var _partial: Dictionary = {}
var _actors = Encounters.new()
var _definitions: Dictionary = {}
var _rooms: Dictionary = {}
var _names: Dictionary = {}
var _doors: Dictionary = {}
var _npcs: Dictionary = {}
var _fixed: Array[Rect2] = []
var _ledges: Array[Rect2] = []
var _movers: Array[Dictionary] = []
var _previous: Dictionary = {}
var _boss_open := false

static func load_world(path:String="res://design/world.json") -> Dictionary:
	var f=FileAccess.open(path,FileAccess.READ)
	if f==null:return {}
	var parsed=JSON.parse_string(f.get_as_text())
	if parsed is not Dictionary or parsed.get("schema",0)!=1:return {}
	if parsed.get("rooms",[]) is not Array or parsed.get("links",[]) is not Array:return {}
	return parsed

func configure(manifest:Dictionary) -> void:
	world=manifest;_definitions.clear();_rooms.clear();_names.clear();_doors.clear();_npcs.clear()
	for k in ["enemies","bosses"]:
		for item in world.get(k,[]):_definitions[item.id]=item
	for r in world.get("rooms",[]):
		_rooms[r.id]=r;_doors[r.id]=[]
	for l in world.get("links",[]):
		if _doors.has(l.a) and _doors.has(l.b):
			_doors[l.a].append(l);_doors[l.b].append(l)
	for ability in world.get("abilities",[]):_names[ability.id]=ability.name
	for npc in world.get("npcs",[]):_npcs[npc.id]=npc

static func _v(p:Variant) -> Vector2:
	if p is Vector2:return p
	if p is Array and p.size()>=2:return Vector2(float(p[0]),float(p[1]))
	return Vector2.ZERO

func enter(data:Dictionary, progress:Dictionary, persistent:Dictionary={}) -> void:
	if world.is_empty():configure(load_world())
	room=data;flags=progress;joints=persistent.get("joints",{}).duplicate(true);_partial=persistent.get("partial",{}).duplicate(true)
	_fixed.clear();_ledges.clear();_movers.clear();_previous.clear()
	var i=0
	for p in room.get("solids",[]):
		var r=Rect2(float(p[0]),float(p[1]),float(p[2]),float(p[3]))
		if i<int(room.floorCount):_fixed.append(r)
		else:_ledges.append(r)
		i+=1
	_actors.enter(room,_definitions,flags,persistent,_fixed,_ledges)
	_boss_open=_actors.arena_open
	_build_movers()

func solids() -> Array[Rect2]:return _fixed
func one_ways() -> Array[Rect2]:return _ledges.duplicate()
func moving_platforms() -> Array[Dictionary]:return _movers
func actor_boxes() -> Dictionary:return _actors.boxes()

func _build_movers() -> void:
	_movers.clear()
	for f in room.features:
		if f.kind!="moving_platform":continue
		var time:float=_actors.tide_clock if room.region=="tide" else _actors.clock
		var position=_v(f.from).lerp(_v(f.to),.5-.5*cos(TAU*time/float(f.periodSeconds)))
		var id=str(f.id)
		var dy:Vector2=position-_previous.get(id,position);_previous[id]=position
		_movers.append({"id":id,"rect":Rect2(position-Vector2(0,.18),Vector2(float(f.width),.18)),
			"delta":dy,"one_way":true})
	for p in _actors.supports:_movers.append(p)
	for p in _actors.material_route:_movers.append(p)
	# If standing on an arena limb, use the same reported rectangle for art
	# and collision. No duplicate art-only collision plane exists.

func stop_platform(id:String, movement:Vector2) -> void:
	for p in _movers:
		if p.id==id:
			var start=p.rect.position-Vector2(p.delta)
			p.rect.position=start+movement;p.delta=movement
			_previous[id]=p.rect.position+Vector2(0,.18); return

func step(hero_pos:Vector2,hero_box:Rect2,plate_view:Array,dt:float) -> Array[Dictionary]:
	# A compound step survives loading, but detached material is not a floating
	# progression token. Validate the existing committed support against its
	# position so deliberate dismantling before pulling actually removes it.
	if not _partial.is_empty():
		for f in room.features:
			if not _partial.get(f.id,false):continue
			var anchored=false
			for p in plate_view:
				if p is Dictionary and p.get("kind")=="support" and str(p.get("room",room.id))==room.id and _v(p.get("xy",Vector2.ZERO)).distance_to(_v(f.at))<=1.35:
					anchored=true;break
			if not anchored:_partial.erase(f.id)
	var events:Array[Dictionary]=_actors.step(hero_pos,hero_box,plate_view,dt)
	_build_movers()
	return events

func damage(actor_id:String,amount:float,source:Vector2,kind:String) -> Array[Dictionary]:
	var ev:Array[Dictionary]=_actors.damage(actor_id,amount,source,kind)
	_boss_open=_actors.arena_open
	return ev

func snapshot() -> Dictionary:
	# Boss attempts do not persist a half-finished attack or projectiles. Death
	# restores the full safe generation (including defeated regular actors).
	return {"joints":joints.duplicate(),"partial":_partial.duplicate(),"defeated":_actors.defeated.duplicate()}

func view() -> Dictionary:
	return {"actors":_actors.actor_views(),"projectiles":_actors.shots.duplicate(true),
		"platforms":_movers.duplicate(true),"joints":joints.duplicate(),"boss":_actors.boss_type,
		"arena_open":_boss_open,"flow_reversed":_actors.reversed}

func set_flags(progress:Dictionary) -> void:flags=progress

func _missing(requirements:Array, progress:Dictionary) -> Array:
	var absent=[]
	for f in requirements:
		if not progress.get(f,false):absent.append(f)
	return absent

func _kind_action(s:String) -> String:
	return {"cut":"return_cut","return":"return_cut","welded":"weld","hook":"draw","pulled":"draw",
		"conducted":"conduct","heat":"conduct","flame_transferred":"transfer"}.get(s,s)

func use_joint(action:String,point:Vector2,reach:float=1.35) -> Array[Dictionary]:
	var result:Array[Dictionary]=[]
	var verb=_kind_action(action);var best={};var nearest=clampf(reach,.05,2.1)
	for f in room.get("features",[]):
		if f.kind!="route_joint" or joints.get(f.id,false):continue
		var mode=str(f.action)
		if mode!=verb and not (mode=="weld_draw" and verb in ["weld","draw"]):continue
		var ds=_v(f.at).distance_to(point)
		if ds<=nearest:best=f;nearest=ds
	if best.is_empty():return result
	if best.action=="weld_draw":
		if verb=="weld":
			_partial[best.id]=true
			result.append({"kind":"partial_joint","subject":best.id,"target":best.link,"xy":_v(best.at),
				"position":_v(best.at),"text":"Ступень держит. Теперь до кольца можно дотянуться."})
			return result
		if not _partial.get(best.id,false):return result
	joints[best.id]=true;_partial.erase(best.id)
	result.append({"kind":"joint_opened","flag":best.id,"id":best.id,"subject":best.id,"target":best.link,"xy":_v(best.at),
		"position":_v(best.at),"text":best.text})
	return result

func joints_cut_by(a:Vector2,b:Vector2) -> Array[Dictionary]:
	# Physical wire intersection with the current room's return path, never a
	# blanket unlock. Call with the unobstructed committed segment only.
	var result:Array[Dictionary]=[]
	for f in room.features:
		if f.kind!="route_joint" or f.action!="return_cut" or joints.get(f.id,false):continue
		var p=_v(f.at);var c=Geometry2D.segment_intersects_segment(a,b,p+Vector2(0,.08),p+Vector2(0,1.9))
		if c!=null:result.append_array(use_joint("return_cut",p,.3))
	return result

func interactions(hero:Vector2, progress:Dictionary={}, reach:float=1.65) -> Array[Dictionary]:
	var current=progress if not progress.is_empty() else flags
	var out:Array[Dictionary]=[]
	for g in room.get("grants",[]):
		if g.kind=="boss" or current.get(g.flag,false):continue
		var p=_v(g.at)
		if p.distance_to(hero)>reach:continue
		var absent=_missing(g.requires,current)
		if not absent.is_empty():continue
		var v=g.duplicate();v.position=p;v.distance=p.distance_to(hero)
		v.locked=not absent.is_empty();v.missing=absent;out.append(v)
	for f in room.get("features",[]):
		if f.kind not in ["npc","gift_fixture","gift_view","ending_socket","inscription","landmark"]:continue
		var p=_v(f.at)
		if p.distance_to(hero)>reach:continue
		var v=f.duplicate();v.position=p;v.distance=p.distance_to(hero)
		v.locked=f.kind=="ending_socket" and not (_boss_open or current.get("last_form",false))
		out.append(v)
	if room.get("checkpoint")!=null:
		var p=_v(room.checkpoint)
		if p.distance_to(hero)<=reach:
			out.append({"kind":"furnace","id":str(room.id)+".furnace","name":"Безопасная печь",
				"at":[p.x,p.y],"position":p,"distance":hero.distance_to(p),"locked":false,
				"text":"Сохранить у печи."})
	for l in _doors.get(room.get("id",""),[]):
		var is_a=room.id==l.a
		var p=_v(l.atA if is_a else l.atB)
		if p.distance_to(hero)>reach:continue
		var missing=_missing(l.requires,current)
		var need_action=""
		if is_a and l.has("challenge") and not joints.get(l.challenge.flag,false):need_action=str(l.challenge.action)
		var dst=str(l.b if is_a else l.a)
		out.append({"kind":"door","id":l.id,"link":l.id,"dst":dst,"name":str(_rooms[dst].name),
			"at":[p.x,p.y],"position":p,"spawn":_v(l.atB if is_a else l.atA),"distance":hero.distance_to(p),
			"locked":not missing.is_empty() or need_action!="","missing":missing,"action":need_action,
			"secret":l.secret,"requires":l.requires,"text":_door_hint(missing,need_action)})
	out.sort_custom(func(a,b):return float(a.distance)<float(b.distance))
	return out

func line(npc_id:String,progress:Dictionary,ending:String="") -> String:
	var npc=_npcs.get(npc_id,null)
	if npc==null:return ""
	var choices=npc.lines
	if ending!="":
		for q in choices:
			if q.when==ending:return str(q.text)
	for i in range(choices.size()-1,-1,-1):
		var q=choices[i]
		if progress.get(q.when,false):return str(q.text)
	return str(choices[0].text) if not choices.is_empty() else ""

func validate_memory(room_id:String, data:Variant) -> bool:
	if not _rooms.has(room_id) or data is not Dictionary:return false
	for field in data:
		if field not in ["joints","defeated","partial"] or data[field] is not Dictionary:return false
	var raw:Dictionary=_rooms[room_id]
	var joint_ids={}
	var compounds={}
	var actor_ids={}
	for f in raw.features:
		if f.kind=="route_joint":
			joint_ids[f.id]=true
			if f.action=="weld_draw":compounds[f.id]=true
	for e in raw.encounters:
		actor_ids[e.id]=true
		if e.enemy=="singers":actor_ids[str(e.id)+".echo"]=true
	if raw.boss!=null:
		actor_ids[room_id+".boss"]=true
		if raw.boss=="choir":actor_ids[room_id+".boss.echo"]=true
	for k in data.get("joints",{}):
		if not joint_ids.has(k) or data.joints[k] is not bool:return false
	for k in data.get("partial",{}):
		if not compounds.has(k) or data.partial[k] is not bool or data.get("joints",{}).get(k,false):return false
	for k in data.get("defeated",{}):
		if not actor_ids.has(k) or data.defeated[k] is not bool:return false
	return true

func _door_hint(missing:Array,need:String) -> String:
	if not missing.is_empty():
		for f in missing:
			if _names.has(f):return "Здесь пригодится: "+str(_names[f])+"."
		if "homecoming" in missing:return "Воздух тянет обратно к первой печи. Сначала загляни туда."
		if "lift" in missing:return "Цепь натянута с другой стороны. Ищи противовес в галереях."
		if "bellows_open" in missing:return "Защёлка на обратной щеке меха."
		if "gardener" in missing or "ferryman" in missing:return "Притвор держат две жилы: из сада и из шлюза."
		return "Затвор ещё держит нагрузку."
	return {"return_cut":"Брось стекло за подвес и рассеки его на возврате.",
		"weld":"Посади свою пластину в светлую кромку и прогрей стык.",
		"draw":"На дальней губке кольцо: удержи выпад в его сторону.",
		"conduct":"Попади в шов своей пластиной и передай ей тепло.",
		"transfer":"Подготовь стекло у гнезда, затем перенеси к нему пламя.",
		"weld_draw":"Привари кромке ступень и зацепись за кольцо."}.get(need,"Путь свободен.")

func pin_candidate(actor_id:String) -> bool:
	# A cold closed silhouette is not a seam. The limb must actually be
	# lowered onto a glass surface and still in its committed working stroke.
	var a=_actors.actors.get(actor_id)
	if a==null or a.hp<=0 or a.type not in ["mantis","gardener","snail","welder","restorer"]:return false
	if a.pose not in ["attack","recover"]:return false
	var probe:Vector2=a.pos+Vector2(a.facing*float(a.stats.width)*.42,0)
	for s in _actors.floors:
		if probe.x>=s.position.x and probe.x<=s.end.x and absf(probe.y-s.end.y)<.2:return true
	return false
