extends "res://tests/campaign_runner.gd"
## Optional route QA. The ordinary full campaign is completed first, then a
## read-only BFS picks a sequence of connected room IDs. Every traversed room,
## local route gate, encounter, and grant is still executed through session.tick.
## No graph-only reachability assertion is counted as a traversed room.
var extra_ids:Array[String]=[]
const EXIT_BY_ROOM={
	"court.streetpress":"court.cutting",
	"garden.growth":"garden.nursery",
	"tide.breakwater":"tide.counter",
	"choir.archive":"choir.loft",
	"white.lantern":"white.return",
}

func high_step(at:Vector2)->bool:
	var origin:=s.room_id
	var before:=deaths
	for attempt in range(3):
		if not steer(at,.16,true,1000):return false
		for i:int in range(60):
			if s.player.grounded and absf(s.player.pos.y-at.y)<.06:return true
			if s.room_id!=origin or deaths>before:return false
			var dx:float=at.x-s.player.pos.x
			if not tick({"move":signf(dx) if absf(dx)>.10 else 0.0,"jump_held":previous_jump and s.player.vel.y>0}):return false
	return false

func go(dst:String)->bool:
	if s.room_id=="tide.counter" and dst=="court.basket":
		# Two real jumps: intermediate shelf, then the upper mount. The
		# direct exit is 2.0 m above the lower floor (beyond jump apex).
		if not high_step(Vector2(8.22,1.28)):return fail("counterweight step approach failed")
	if s.room_id=="choir.narthex" and dst=="choir.lung" and s.flags.get("choir.narthex.to.choir.lung.joint",false):
		if not high_step(Vector2(8.92,1.24)):return fail("revisit confluence lower step failed")
	if s.room_id=="choir.loft" and dst=="choir.vestry" and s.player.pos.y<1.6:
		# From the right-hand return gate, the upper portal is not reachable
		# directly from the lower ground. Use the actual left-hand first shelf.
		if not high_step(Vector2(5.9,1.4)):return fail("loft return lower shelf approach")
	return super.go(dst)

func grant(key:String)->bool:
	var intermediate:Dictionary={
		"court_press_mark":Vector2(6.7,1.33),
		"garden_graft_mark":Vector2(15.15,1.55),
		"choir_register_mark":Vector2(6.65,1.47),
		"white_lantern_mark":Vector2(11.25,1.46),
	}
	if intermediate.has(key) and not s.flags.get(key,false):
		if not high_step(intermediate[key]):
			return fail("optional witness intermediate shelf "+key)
	return super.grant(key)

func acquired(id:String)->bool:
	for plate:Dictionary in s.ledger.body_view():
		if String(plate.id)==id:return true
	return false

func reward(room_id:String)->bool:
	var id:String=room_id+".stock2"
	if acquired(id):note("reward plate physically acquired "+id);return true
	# These two upper rewards are isolated from the preceding high witness;
	# take the adjacent lower shelf before attempting the second jump.
	var staging={
		"court.streetpress":Vector2(15.1,1.58),
		"choir.archive":Vector2(19.3,1.7),
	}
	if staging.has(room_id):
		if not high_step(staging[room_id]):return fail("reward shelf approach "+room_id)
	for entry:Dictionary in s.room_data.stock:
		if String(entry.id)!=id:continue
		if not high_step(V(entry.at)):return fail("unique reward unreachable "+id)
		if acquired(id):note("reward plate physically acquired "+id);return true
		if not interact_named(id):return fail("reward not physically selectable "+id)
		if not acquired(id):
			if not tick():return false
			if not interact_named(id):return fail("reward exchange confirmation failed "+id)
		if not acquired(id):return fail("unique reward did not enter body "+id)
		note("reward plate physically acquired "+id)
		return true
	return fail("missing intended reward "+id)

func route_to(dst:String)->bool:
	_phase="optional itinerary"
	var origin:String=s.room_id
	if origin==dst:return true
	var q:Array=[origin]
	var seen:Dictionary={origin:""}
	while not q.is_empty():
		var here:String=q.pop_front()
		if here==dst:break
		for e:Dictionary in world.links:
			var dir:String=""
			if String(e.a)==here:dir=String(e.b)
			elif String(e.b)==here:dir=String(e.a)
			if dir.is_empty() or seen.has(dir):continue
			var allowed:bool=true
			for required:Variant in e.requires:
				if not s.flags.get(String(required),false):allowed=false;break
			if not allowed:continue
			seen[dir]=here;q.append(dir)
	if not seen.has(dst):return fail("no currently unlocked route to optional room "+dst)
	var path:Array=[]
	var leaf:String=dst
	while leaf!=origin:
		path.push_front(leaf)
		leaf=String(seen[leaf])
	for step:String in path:
		if not go(step):return false
	return true

func run():
	super.run()
	if hard_stop or not s.flags.get("credits",false):return
	for arg:String in OS.get_cmdline_user_args():
		if arg.begins_with("--mastery="):
			for id:String in arg.trim_prefix("--mastery=").split(",",false):extra_ids.append(id)
	if extra_ids.is_empty():
		fail("provide --mastery=room.id1,room.id2 in authored puzzle order")
		return
	if "court.streetpress" in extra_ids and not s.flags.get("lift",false):
		if not route_to("tide.counter"):return
		if not grant("lift"):return
	for id:String in extra_ids:
		if not route_to(id):return
		if s.room_data.get("boss",null)!=null:
			if not fight():return
		for g:Dictionary in s.room_data.grants:
			if g.kind=="boss":continue
			if g.kind=="epilogue":continue
			var unlocked:bool=true
			for f:Variant in g.requires:
				if not s.flags.get(String(f),false):unlocked=false;break
			if unlocked and not grant(String(g.flag)):return
		note("optional authored room reached "+id)
		if "--mastery-rewards" in OS.get_cmdline_user_args() and EXIT_BY_ROOM.has(id):
			if not reward(id):return
		if EXIT_BY_ROOM.has(id):
			var exit:String=EXIT_BY_ROOM[id]
			if not go(exit):return
			note("optional return latch individually witnessed from "+id+" to "+exit)
	# Take the already opened lower circuit from the old loft (after archive),
	# rather than treating an elevated shortcut as the only possible homeward route.
	if s.room_id=="choir.loft":
		if not high_step(Vector2(5.9,1.4)):fail("old loft lower return portal approach");return
		if not go("choir.lung"):return
		if not itinerary("choir",["under","stops","bell","hatch"]):return
		if not itinerary("white",["ash","wick","tongs","return","court.bellows","court.hearth"]):return
	if not route_to(world.start):return
	note("returned from optional routes to hearth")
	if not close_to(V(s.room_data.checkpoint),.16):fail("optional return hearth checkpoint unreachable");return
	if not tick({"interact_pressed":true}):return
	if s.safe.room!=world.start:fail("optional postcredits return checkpoint was not saved");return
	visited_postcredits=true
