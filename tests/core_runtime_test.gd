extends SceneTree
# Shipping runtime acceptance tests use the same public APIs as session.gd. Independent
# oracle validates the exported observations, not a second implementation's generated state.
const Ledger = preload("res://game/core/ledger.gd")
const Store = preload("res://game/core/save_store.gd")
var w: Dictionary
var l: RefCounted
var failures: int = 0
var checks: int = 0
var capture: Dictionary = {}
var out_path: String = ""

func expect(test: bool,name: String) -> void:
	checks += 1
	if not test:
		failures += 1
		printerr("FAIL: ",name)

func setup() -> void:
	l = Ledger.new()
	l.new_game(w)

func unlock_all() -> void:
	for flag: String in Ledger.ABILITIES: l.abilities[flag] = true

func stamp(op: String,extra: Dictionary = {}) -> void:
	var record: Dictionary = {"op":op,"after":l.snapshot()}
	record.merge(extra,true)
	capture.steps.append(record)

func test_replacements() -> void:
	setup()
	capture = {"manifest":l.manifest,"initial":l.snapshot(),"steps":[]}
	var rng = RandomNumberGenerator.new()
	rng.seed = 40273
	for i: int in range(1000):
		var panes: Array[Dictionary] = l.view("court.hearth")
		var body: Array[Dictionary] = l.body_view()
		var src: Dictionary = panes[rng.randi_range(0,panes.size()-1)]
		var dst: Dictionary = body[rng.randi_range(0,body.size()-1)]
		var success: bool = l.swap(src.id,dst.id,"court.hearth",src.xy)
		expect(success,"full-body replacement %d" % i)
		expect(l.validate_snapshot(l.snapshot()),"ledger after swap %d" % i)
		stamp("swap",{"incoming":src.id,"outgoing":dst.id})
	expect(l.body_count()==8 and l.manifest.size()>8,"total material")
	var corrupted: Dictionary = l.snapshot()
	var body: Array[Dictionary] = l.body_view()
	corrupted.plates[body[1].id].slot=corrupted.plates[body[0].id].slot
	var before: Dictionary = l.snapshot()
	expect(not l.restore(corrupted) and l.snapshot()==before,"malformed slot rollback")
	if not out_path.is_empty():
		var f = FileAccess.open(out_path,FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify(capture)); f.close()
		else: expect(false,"write production capture")

func test_fixture() -> void:
	setup()
	l.enter_room("court.bench")
	var gift: String = l.offer("court.bench",Vector2(9,0.45))
	expect(gift.begins_with("body."),"early gift identity")
	expect(l.first_gift==gift and l.body_count()==7,"same gift ID")
	l.settle_room("court.bench",Vector2(1.7,0))
	l.enter_room("court.bellows")
	var mirror: Array[Dictionary] = l.view("court.bellows")
	expect(mirror.any(func(p):return p.id==gift and p.mark==l.manifest[gift].mark and p.voice==l.manifest[gift].voice),"mirrored actual plate identity")
	expect(l.recall("court.bellows")==0,"ordinary recall cannot take gift")
	var saved: Dictionary = l.snapshot()
	setup()
	expect(l.restore(saved) and l.first_gift==gift,"gift persisted after reconstruction")
	expect(l.gather(gift,"court.bellows",Vector2(9,0.55)),"explicit late reclaim")
	expect(l.fixture_plate("ruta.bellows")=="" and l.body_count()==8 and l.first_gift==gift,"gift history retained, fixture now empty")

func test_sweep() -> void:
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://experiments/core/sweep-vectors.json"))
	for c: Dictionary in raw.cases:
		var a: Vector2 = Ledger.vec(c.from)
		var b: Vector2 = Ledger.vec(c.to)-Ledger.vec(c.box_delta)
		var rect: Rect2 = Rect2(Vector2(c.box[0],c.box[1]),Vector2(c.box[2]-c.box[0],c.box[3]-c.box[1]))
		# Current shard collision square uses equal extents.
		var t: float = Ledger.sweep(a,b,rect,float(c.half[0]))
		expect(t<0 if c.enter==null else absf(t-float(c.enter))<0.00001,"swept "+str(c.name))

func step_n(room: String, hero: Vector2,wall: Array[Rect2],actors: Dictionary,n: int) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	for i: int in range(n):
		events.append_array(l.step(room,hero,Rect2(hero-Vector2(0.35,0),Vector2(.7,1.5)),wall,actors))
	return events

func test_projectile() -> void:
	setup(); unlock_all()
	var room := "court.hopper"
	l.enter_room(room)
	var wall: Array[Rect2] = [Rect2(6.0,-0.5,0.02,3),Rect2(0,-2,18,2)]
	expect(l.launch(room,Vector2(2,1.2),Vector2.RIGHT),"launch")
	step_n(room,Vector2(2,0),wall,{},20)
	var snap: Dictionary = l.snapshot()
	expect(snap.plates["body.08"].tag=="lodged" and snap.plates["body.08"].xy[0]<6.0,"thin wall stops outgoing")
	expect(l.recall(room)==1,"start local return")
	var enemy: Dictionary = {"court.hopper.enemy1":Rect2(4,0,0.7,2)}
	var events: Array[Dictionary] = step_n(room,Vector2(2,0),wall,enemy,30)
	var hits = events.filter(func(e):return e.kind=="plate_hit")
	expect(hits.size()==1 and hits[0].target=="court.hopper.enemy1","one return hit per pass")
	expect(l.body_count()==8 and l.snapshot().plates["body.08"].tag=="body","actual contact restores same protective plate")
	expect(l.launch(room,Vector2(2,1.2),Vector2.RIGHT),"relaunch")
	step_n(room,Vector2(2,0),wall,{},20)
	expect(l.recall(room)==1,"return toward blocked hero")
	events=step_n(room,Vector2(8,0),wall,{"court.hopper.enemy1":Rect2(7,0,0.7,2)},30)
	expect(events.filter(func(e):return e.kind=="plate_hit").is_empty(),"no hit beyond solid")
	expect(events.filter(func(e):return e.kind=="return_blocked").size()==1,"near face rejection")
	expect(l.body_count()==7 and l.snapshot().plates["body.08"].xy[0]<6.0,"blocked pane remains on original side")
	l.settle_room(room,Vector2(1.7,0)); l.enter_room("court.hearth")
	expect(l.recall("court.hearth")==0,"remote lodged pane not reclaimed")
	expect(l.validate_snapshot(l.snapshot()),"valid post-transition ledger")

func test_heat_transfer_and_damage() -> void:
	setup(); unlock_all()
	var room := "garden.nursery"
	l.enter_room(room)
	var wall: Array[Rect2] = [Rect2(9,1.5,.1,1.3)]
	expect(l.launch(room,Vector2(6,2.1),Vector2.RIGHT),"shot toward weld socket")
	step_n(room,Vector2(6,0.9),wall,{},15)
	expect(l.weld("body.08",room,"garden.nursery.weld_anchor1",Vector2(9,2.1)),"physical weld")
	expect(l.support_rects(room).size()==1 and l.recall(room)==0,"ordinary return excludes support")
	expect(l.heat<100,"weld costs heat")
	var clear: Array[Rect2] = []
	var warm: Dictionary = l.pulse(room,Vector2(6,1.5),Vector2.RIGHT,clear)
	expect(warm.get("kind")=="conducted","conduct held plate")
	var before: Dictionary = l.snapshot()
	expect(not l.transfer("body.08",room,Vector2(6,0.9),Vector2(9,2.1),wall,false) and before==l.snapshot(),"blocked transfer transactional")
	expect(l.transfer("body.08",room,Vector2(6,0.9),Vector2(9,2.1),clear,true),"transfer flame to warmed plate")
	expect(l.body_count()==1 and l.support_rects(room).is_empty(),"transfer consumes destination only")
	expect(l.validate_snapshot(l.snapshot()),"seven former slots remain unique")
	expect(not l.launch(room,Vector2(9,2),Vector2.RIGHT),"last protector cannot shoot")
	expect(not l.begin_blade(2),"last protector cannot reserve blade")
	expect(not l.hit(room,Vector2(9,2),Vector2(10,2)),"last involuntary hit requests death")
	expect(l.body_count()==1,"death hasn't published zero-body state")
	setup(); unlock_all(); l.enter_room(room)
	expect(l.hit(room,Vector2(3,0),Vector2(4,0)) and l.body_count()==7,"one hit")
	expect(l.hit(room,Vector2(3,0),Vector2(4,0)) and l.body_count()==7,"invulnerability")
	expect(l.recall(room)==0,"cannot immediately recall cracked plate")
	warm=l.pulse(room,Vector2(3,0),Vector2.LEFT,clear)
	expect(not warm.get("ok",false),"cannot immediately anneal")
	var cooled_heat: int = l.heat
	step_n(room,Vector2(15,0),clear,{},100)
	expect(l.heat>=cooled_heat,"heat regen only")
	expect(l.recall(room)==1,"annealed pane again recallable")

func test_chains_movers_and_cut() -> void:
	setup(); unlock_all()
	var room := "garden.nursery"
	l.enter_room(room)
	var wall: Array[Rect2] = [Rect2(9,1.3,0.1,1.6)]
	l.launch(room,Vector2(6,2.1),Vector2.RIGHT)
	step_n(room,Vector2(6,0.9),wall,{},15)
	expect(l.weld("body.08",room,"garden.nursery.weld_anchor1",Vector2(9,2.1)),"chain root")
	var clear: Array[Rect2] = []
	l.launch(room,Vector2(12,2.12),Vector2.LEFT)
	step_n(room,Vector2(12,0.9),clear,{},15)
	expect(l.weld("body.07",room,"join:body.08:1",Vector2(10.25,2.1)),"contiguous short bridge")
	expect(l.support_rects(room).size()==2 and l.validate_snapshot(l.snapshot()),"two unique joined supports")
	expect(l.recall(room)==0,"joined bridge survives ordinary recall")
	var corrupt: Dictionary=l.snapshot()
	corrupt.plates["body.08"].anchor="join:body.07:-1"
	expect(not l.validate_snapshot(corrupt),"cyclic bridge rejected")
	expect(l.release("body.08",room) and l.support_rects(room).is_empty() and l.snapshot().plates["body.07"].tag=="loose","dependent pane safely detaches")
	setup(); l.enter_room(room)
	l.launch(room,Vector2(3.0,1.4),Vector2.RIGHT)
	var movers: Array[Dictionary] = [{"rect":Rect2(2,0,0.2,2),"delta":Vector2(-4,0),"id":"moving.test"}]
	l.step(room,Vector2(8,0),Rect2(7.7,0,0.6,1.5),clear,{},true,movers)
	expect(l.snapshot().plates["body.08"].tag=="lodged","moving AABB sweeps shard before final pose")
	setup(); unlock_all();room="court.cutting"; l.enter_room(room)
	wall=[Rect2(20.8,-1,0.04,3)]
	l.launch(room,Vector2(17,1.3),Vector2.RIGHT)
	step_n(room,Vector2(17,0),wall,{},18)
	l.recall(room)
	var events: Array[Dictionary] = step_n(room,Vector2(16,0),wall,{},30)
	expect(events.any(func(e):return e.kind=="cut" and e.target=="court.cutting.to.court.balance.joint"),"raised return cuts tall real route suspension")

func test_pin() -> void:
	setup(); l.abilities={"return_cut":true,"weld":true}
	var room: String="court.hopper"
	l.enter_room(room)
	var clear: Array[Rect2]=[]
	var actor: String="court.hopper.enemy1"
	var boxes: Dictionary={actor:Rect2(4,0,0.7,1.8)}
	l.launch(room,Vector2(2,0.7),Vector2.RIGHT)
	step_n(room,Vector2(2,0),clear,boxes,8)
	expect(l.snapshot().plates["body.08"].tag=="carried","embedded shot identity")
	var before: Dictionary=l.snapshot()
	expect(not l.pin_embedded("body.08",room,actor,Vector2(2,0),false,clear) and l.snapshot()==before,
		"cannot pin limb away from glass")
	expect(l.pin_embedded("body.08",room,actor,Vector2(2,0),true,clear),"weld pin before remote conduct")
	expect(l.heat==75,"pin consumes heat")
	expect(l.recall(room)==0,"pin blocks premature recall")
	l.carrier_drop(room,actor,Vector2(4,0))
	expect(l.snapshot().plates["body.08"].tag=="loose" and l.validate_snapshot(l.snapshot()),"dead pinned carrier releases same pane")

func save_state() -> Dictionary:
	return {"ledger":l.snapshot(),"room":"court.hearth","pos":[2.0,0.0],"flags":{},"visited":["court.hearth"],"memory":{}}

func replace_raw(path: String,text: String) -> void:
	var f: FileAccess = FileAccess.open(path,FileAccess.WRITE)
	if not f: expect(false,"write malformed save fixture"); return
	f.store_string(text)
	f.close()

func test_saves() -> void:
	setup()
	var s: Dictionary=save_state()
	var root: String = "/tmp/glazier-core-"+str(OS.get_process_id())+"-"+str(Time.get_ticks_usec())
	expect(DirAccess.make_dir_recursive_absolute(root)==OK,"isolated save directory")
	var store: RefCounted = Store.new()
	var path: String=root+"/slot.json"
	store.configure(path,l)
	expect(store.load_bundle().status=="empty","empty slot")
	for interruption: String in ["written","backup-temp","backup-installed","primary-installed","dir-flushed"]:
		expect(store.save_bundle(s,s),"publish valid baseline: "+store.last_error)
		var previous: int=int(store.load_bundle().generation)
		expect(not store.save_bundle(s,s,interruption),"interrupted acknowledgement "+interruption)
		var loaded: Dictionary=store.load_bundle()
		var after_rename: bool=interruption in ["primary-installed","dir-flushed"]
		expect(loaded.status=="ok" and loaded.generation==previous+(1 if after_rename else 0),"recover correct generation "+interruption)
	# Real abnormal exits in fresh processes. No helper can report success or perform
	# graceful shutdown after the designated write boundary.
	for phase: String in ["during-write","written","backup-temp","backup-installed","primary-installed","dir-flushed"]:
		expect(store.save_bundle(s,s),"publish subprocess-crash baseline")
		var previous: int=int(store.load_bundle().generation)
		var output: Array = []
		var code: int = OS.execute(OS.get_executable_path(),["--headless","--path",ProjectSettings.globalize_path("res://"),
			"--script","res://tests/core_crash_probe.gd","--",path,phase],output,true)
		var log: String = str(output)
		expect(code!=0 and code!=90 and code!=91 and code!=92 and code!=93 and ("GLAZIER-CUT:"+phase) in log,
			"abrupt child exit "+phase+" ("+str(code)+") "+log.left(240))
		var loaded: Dictionary = store.load_bundle()
		var after_rename: bool=phase in ["primary-installed","dir-flushed"]
		expect(loaded.status=="ok" and loaded.generation==previous+(1 if after_rename else 0),
			"reload after killed process "+phase)
	expect(store.save_bundle(s,s),"last complete generation")
	replace_raw(path,"{")
	var recovered: Dictionary=store.load_bundle()
	expect(recovered.status=="recovered","torn primary uses valid backup")
	expect(store.save_bundle(recovered.resume,recovered.safe),"recovery publishes without rotating corrupt primary")
	# Valid hash but invalid nested ownership should fall back to backup too.
	var bad: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path))
	var payload: Dictionary=JSON.parse_string(bad.payload)
	payload.resume.ledger.plates["body.02"].slot=payload.resume.ledger.plates["body.01"].slot
	bad.payload=JSON.stringify(payload)
	bad.sha256=bad.payload.sha256_text()
	replace_raw(path,JSON.stringify(bad))
	expect(store.load_bundle().status=="recovered","structurally invalid primary triggers backup")
	replace_raw(path,'{"version":99}')
	expect(store.load_bundle().status=="incompatible" and not store.save_bundle(s,s),"future primary preserved")
	expect(FileAccess.get_file_as_string(path)=='{"version":99}',"future primary byte intact")
	replace_raw(path,"{")
	replace_raw(path+".bak","{")
	expect(store.load_bundle().status=="damaged" and not store.save_bundle(s,s),"both damaged protected")
	# Actual write failure: directory masquerades as target's staging file.
	var failure_path: String=root+"/blocked.json"
	store.configure(failure_path,l)
	DirAccess.make_dir_recursive_absolute(failure_path+".tmp")
	expect(not store.save_bundle(s,s) and not FileAccess.file_exists(failure_path),"real staging write failure does not publish")
	# Deliberately leave only isolated test output; no user slot ever touched.
	print("Save recovery test directory: ",root)

func _initialize() -> void:
	w=JSON.parse_string(FileAccess.get_file_as_string("res://design/world.json"))
	var args:=OS.get_cmdline_user_args()
	if not args.is_empty(): out_path=args[0]
	test_replacements()
	test_fixture()
	test_sweep()
	test_projectile()
	test_heat_transfer_and_damage()
	test_chains_movers_and_cut()
	test_pin()
	test_saves()
	print("Production core checks: ",checks,"; failures: ",failures)
	quit(0 if failures==0 else 1)
