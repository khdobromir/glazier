extends SceneTree
## Cross-module tests of the real GlazierSession and world. These fixtures deliberately
## skip earlier travel to isolate invariants; no claim of an independent campaign run.
const Session = preload("res://game/session.gd")
const Ledger = preload("res://game/core/ledger.gd")
const Player = preload("res://game/player/controller.gd")
var w: Dictionary
var failures: int = 0
var checks: int = 0
var base: String
var serial: int = 0

func expect(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FAIL: ",label)

func same_data(a: Variant,b: Variant) -> bool:
	# JSON decodes numbers as floating values; equal integral ticks/slot IDs and
	# original float coordinates must compare by meaning, not Variant type.
	if (a is float or a is int) and (b is float or b is int):
		return absf(float(a)-float(b))<0.000000001
	if a is Dictionary and b is Dictionary:
		if a.size()!=b.size(): return false
		for k: Variant in a:
			if not b.has(k) or not same_data(a[k],b[k]): return false
		return true
	if a is Array and b is Array:
		if a.size()!=b.size():return false
		for i: int in range(a.size()):
			if not same_data(a[i],b[i]): return false
		return true
	return a==b

func create() -> GlazierSession:
	serial+=1
	var s: GlazierSession = Session.new()
	s.setup(w,base+"/slot-"+str(serial)+".json")
	s.new_game()
	expect(s.save_error.is_empty(),"fresh actual session checkpoint")
	s.drain()
	return s

func raw_location(tag: String,room: String,xy: Vector2,claim: String="player") -> Dictionary:
	return {"tag":tag,"room":room,"xy":Ledger.xy(xy),"claim":claim,"ready":0}

func unlock(s: GlazierSession) -> void:
	for key: String in Ledger.ABILITIES: s.flags[key]=true
	s._sync_abilities()

func fixture_body(s: GlazierSession,body: int,room: String,xy: Vector2,near: bool=false) -> void:
	# Explicit synthetic initial state only. The canonical entire manifest stays intact.
	# Subsequent movement, door, damage, gather and recovery use the actual controller.
	s._enter(room,xy,false)
	var snap: Dictionary=s.ledger.snapshot()
	for index: int in range(body+1,9):
		var id: String="body.%02d"%index
		snap.plates[id]=raw_location("loose",room if near else "court.bench",xy+Vector2(0,0.12) if near else Vector2(1.7,0.12))
	expect(s.ledger.restore(snap),"valid minimal-body fixture")
	s.player.set_position(xy,body)
	s.drain()

func test_simultaneous_pickup_and_reserve() -> void:
	var s: GlazierSession=create()
	# The actual narrow shelf in court.hearth spans x=6..9, bottom y=1.27.
	# A 1.06m low body fits; a 1.48m tall one does not.
	fixture_body(s,1,"court.hearth",Vector2(7.5,0),true)
	s.tick({})
	expect(s.ledger.body_count()==3,"several simultaneous pickups stop exactly at the low-clearance cap")
	expect(s.player.box().size.y<1.27,"no enlarged body penetrates ceiling")
	var seen:int=0
	for p:Dictionary in s.ledger.view("court.hearth"):
		if p.id.begins_with("body.") and p.kind=="loose": seen+=1
	expect(seen==5,"blocked expansion preserves five real local panes")
	for n:int in range(35): s.tick({"move":-1.0})
	expect(s.player.pos.x<6.0,"normal movement exits low tunnel")
	expect(s.ledger.body_count()>=3,"minimum is not consumed to leave tunnel")
	# Enter a different fixture state, with no recallable glass in this room.
	s=create()
	fixture_body(s,1,"court.hearth",Vector2(1,0),false)
	for n:int in range(26): s.tick({"move":1.0})
	expect(s.ledger.body_count()>=2,"one-pane hero can collect actual finite authored stock by walking")
	expect(s.ledger.body_view().any(func(p:Dictionary):return p.id=="court.hearth.stock1"),"same finite stock ID gained")
	expect(s.ledger.validate_snapshot(s.ledger.snapshot()),"whole manifest conserved after stock pickup")

func test_blade_retraction_under_ceiling() -> void:
	var s:GlazierSession=create()
	unlock(s)
	fixture_body(s,4,"court.hearth",Vector2(7.5,0),false)
	# Fixture enters the width of the actual narrow shelf only after two panes
	# extend from the body. The next ordinary controller release must not reattach
	# enough glass to make the collision hull impossible.
	expect(s.ledger.begin_blade(2) and s.ledger.body_count()==2,"two reserved blade panes, same slots")
	s.player.set_position(Vector2(7.5,0),2)
	s.player.attack="extended";s.player._extension=true;s.player.attack_ticks=8
	s.tick({"attack_held":false})
	expect(s.ledger.body_count()==3 and s.ledger.body_view().size()==3,"release reattaches only one pane that physically fits")
	var local:Array[Dictionary]=s.ledger.view("court.hearth")
	expect(local.any(func(p:Dictionary):return p.id=="body.04" and p.kind=="loose"),"other reserved blade remains same recoverable local ID")
	expect(s.ledger.validate_snapshot(s.ledger.snapshot()),"blade retraction stays structurally valid")

func test_manual_donor_occlusion() -> void:
	# A deliberately minimal geometry fixture adds one very thin solid to the
	# otherwise real bench room. Both interactions use session.tick; no test-only
	# gather command bypasses the gameplay path.
	var custom:Dictionary=w.duplicate(true)
	var room:Dictionary={}
	for r:Dictionary in custom.rooms:
		if r.id=="court.bench":
			room=r;break
	room.solids.insert(int(room.floorCount),[11.8,0.45,0.025,2.4])
	room.floorCount=int(room.floorCount)+1
	serial+=1
	var s:GlazierSession=Session.new();s.setup(custom,base+"/slot-"+str(serial)+".json");s.new_game()
	s._enter("court.bench",Vector2(11.4,.45),false)
	var snap:Dictionary=s.ledger.snapshot()
	snap.plates["body.08"]=raw_location("loose","court.hearth",Vector2(1.7,.12))
	snap.plates["court.bench.stock1"]=raw_location("loose","court.bench",Vector2(12.1,.57),"world")
	expect(s.ledger.restore(snap),"valid donor occlusion fixture")
	s.player.set_position(Vector2(11.4,.45),7)
	s.tick({"interact_pressed":true,"aim":Vector2.RIGHT})
	expect(s.ledger.body_count()==7,"F cannot take close donor through a paper-thin wall")
	s.player.set_position(Vector2(12.45,.45),7)
	s.tick({"interact_pressed":true,"aim":Vector2.LEFT})
	expect(s.ledger.body_count()==8 and s.ledger.body_view().any(func(q:Dictionary):return q.id=="court.bench.stock1"),"same donor available from the correct side")

func test_door_and_lethal_same_tick() -> void:
	var s: GlazierSession=create()
	var baseline: Dictionary=s.safe.duplicate(true)
	# Actor is explicitly placed at a committed active stroke for the narrow race
	# test; the real encounter step must emit the hit, not a direct health call.
	fixture_body(s,1,"court.hopper",Vector2(17,0),false)
	var actor=s.chamber._actors.actors["court.hopper.enemy1"]
	actor.pos=Vector2(16.0,0)
	actor.facing=1.0
	actor.state("attack",1.0)
	expect(s.chamber.interactions(s.player.pos).any(func(o:Dictionary):return o.kind=="door" and o.dst=="court.ribbon"),"door available at collision origin")
	s.tick({"interact_pressed":true,"shot_pressed":true,"recall_pressed":true,"aim":Vector2.RIGHT})
	var events: Array=s.drain()
	expect(events.any(func(e:Dictionary):return e.kind=="died"),"actual hostile attack hits last plate in same tick as door input")
	expect(s.room_id=="court.hearth" and s.ledger.body_count()==8,"death preempts door, restores original complete body")
	expect(not events.any(func(e:Dictionary):return e.kind=="room_entered" and e.room=="court.ribbon"),"no post-death door event")
	expect(s.flags==baseline.flags and s.ledger.snapshot().plates==baseline.ledger.plates,"world and panes restored together")
	var loaded: Dictionary=s.load_available()
	expect(loaded.status=="ok" and loaded.resume.room=="court.hearth" and same_data(loaded.resume.ledger.plates,baseline.ledger.plates),"rollback durable immediately")

func test_door_settles_and_reloads() -> void:
	var s: GlazierSession=create()
	s._enter("court.hearth",Vector2(17,0),false); s.drain()
	s.tick({"interact_pressed":true,"shot_pressed":true,"aim":Vector2.RIGHT})
	expect(s.room_id=="court.bench","normal door interaction")
	expect(s.ledger.body_count()==7,"departing shot is not cloned into body")
	var pane: Dictionary=s.ledger.snapshot().plates["body.08"]
	expect(pane.tag=="collector" and pane.room=="court.hearth","unresolved shot settles at source collector")
	var ev:Array=s.drain()
	var launch:int=-1;var entered:int=-1
	for n:int in range(ev.size()):
		if ev[n].kind=="plate_moved" and ev[n].id=="body.08" and ev[n].get("new")=="flight":launch=n
		if ev[n].kind=="room_entered" and ev[n].room=="court.bench":entered=n
	expect(launch>=0 and entered>launch,"committed action event precedes room switch")
	var resumed: GlazierSession=Session.new()
	resumed.setup(w,s.store.path)
	var bundle:Dictionary=resumed.load_available()
	expect(bundle.status=="ok" and resumed.resume(bundle),"transition save loads in fresh session")
	expect(resumed.room_id=="court.bench" and same_data(resumed.ledger.snapshot().plates["body.08"],pane),"same exact source plate after restart")
	resumed.tick({})
	expect(not resumed.drain().any(func(e:Dictionary):return e.kind=="plate_moved" and e.id=="body.08"),"no stale transition events in destination")

func test_transfer_scope() -> void:
	var s:GlazierSession=create()
	unlock(s)
	# A valid locally warmed pane on the ordinary flat area, not at an ending socket.
	# This isolates post-transfer mass and old-body identity using actual input.
	s._enter("white.wick",Vector2(6.7,-0.6),false)
	var snap:Dictionary=s.ledger.snapshot()
	var target:Vector2=Vector2(9.2,-0.45)
	snap.plates["body.08"]=raw_location("loose","white.wick",target)
	snap.plates["body.08"]["warm_until"]=snap.tick+300
	expect(s.ledger.restore(snap),"warm pane fixture validated")
	s.player.set_position(Vector2(6.7,-0.6),7)
	s.tick({"transfer_pressed":true,"aim":Vector2.RIGHT})
	expect(s.ledger.body_count()==1 and absf(s.player.pos.x-target.x)<.2,"actual transfer leaves one destination protector")
	var state:Dictionary=s.ledger.snapshot()
	expect(state.plates["body.08"].tag=="body","only destination identity is body")
	for n:int in range(1,8):
		var p:Dictionary=state.plates["body.%02d"%n]
		expect(p.room=="white.wick" and p.tag=="loose" and absf(float(p.xy[0])-6.7)<.2,"source protection stays behind: "+str(n))
	expect(s.player.height==Player.LOW,"transfer updates physical size immediately")
	expect(not s.ledger.launch("white.wick",s.player.pos+Vector2(0,.8),Vector2.RIGHT),"one plate cannot be deliberately spent")
	expect(s.save() and s.load_available().status=="ok","low-mass transfer coherent save")

func damaged_but_hashed(path:String,edit:Callable) -> void:
	var raw:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path))
	var payload:Dictionary=JSON.parse_string(raw.payload)
	edit.call(payload)
	raw.payload=JSON.stringify(payload);raw.sha256=raw.payload.sha256_text()
	var f:FileAccess=FileAccess.open(path,FileAccess.WRITE)
	f.store_string(JSON.stringify(raw));f.close()

func test_root_validation() -> void:
	var s:GlazierSession=create()
	expect(s.save(),"independent backup created")
	damaged_but_hashed(s.store.path,func(q:Dictionary):
		q.resume.memory["court.hearth"]={"joints":{},"defeated":{"not-a-real-actor":true}})
	expect(s.load_available().status=="recovered","root room-memory validator rejects valid-hash malformed primary and falls back")
	expect(s.save(),"restore without rotating corrupt primary")
	damaged_but_hashed(s.store.path,func(q:Dictionary):
		q.safe.ledger.tick=q.resume.ledger.tick+50)
	expect(s.load_available().status=="recovered","individual valid snapshots cannot publish mixed temporal pair")
	expect(s.save(),"publish coherent pair")
	damaged_but_hashed(s.store.path,func(q:Dictionary):
		q.resume.flags["return_cut"]=true)
	expect(s.load_available().status=="recovered","ability flag without learned ledger rule falls back")
	expect(s.save(),"publish after inconsistent ability")
	damaged_but_hashed(s.store.path,func(q:Dictionary):
		q.resume.flags["no-such-route"]=true)
	expect(s.load_available().status=="recovered","unknown progression key cannot be silently loaded")
	expect(s.save(),"publish after unknown route")
	damaged_but_hashed(s.store.path,func(q:Dictionary):
		q.resume.ending="unknown-ending")
	expect(s.load_available().status=="recovered","unknown final outcome falls back")
	# The save callback uses weakref(self), preventing a session→store→callable→session cycle.
	var session_ref:WeakRef=weakref(s)
	var store_ref:WeakRef=weakref(s.store)
	var ledger_ref:WeakRef=weakref(s.ledger)
	s=null
	expect(session_ref.get_ref()==null and store_ref.get_ref()==null and ledger_ref.get_ref()==null,"session, writer and ledger release without RefCounted cycle")

func _initialize()->void:
	w=JSON.parse_string(FileAccess.get_file_as_string("res://design/world.json"))
	base="/tmp/glazier-session-audit-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()]
	expect(DirAccess.make_dir_recursive_absolute(base)==OK,"isolated cross-module save directory")
	test_simultaneous_pickup_and_reserve()
	test_blade_retraction_under_ceiling()
	test_manual_donor_occlusion()
	test_door_and_lethal_same_tick()
	test_door_settles_and_reloads()
	test_transfer_scope()
	test_root_validation()
	print("CORE_SESSION ",checks," checks, ",failures," failures. Minimal invariant fixtures; no campaign claim. ",base)
	quit(failures)
