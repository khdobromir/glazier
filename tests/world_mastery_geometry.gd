extends SceneTree
# Data-level integration checks on all five optional routes. Does not claim
# a button-for-button campaign pass; the separate campaign_mastery harness
# is responsible for normal input execution of the two joints and reward.
const R=preload("res://game/world/runtime.gd")
const P=preload("res://game/player/controller.gd")
var failures:Array=[]
var checks:=0
func expect(ok:bool,what:String)->void:
	checks+=1
	if not ok:failures.append(what)
func gate_at(r:RefCounted,link:Dictionary,point:Vector2,flags:Dictionary)->Dictionary:
	for option in r.interactions(point,flags):
		if option.kind=="door" and option.id==link.id:return option
	return {}
func _initialize()->void:
	var w=R.load_world();var r=R.new();r.configure(w)
	var rooms={}
	var flags={}
	for a in w.abilities+ w.bosses:flags[a.id]=true
	for f in ["lift","homecoming","credits","bellows_open"]:flags[f]=true
	for rd in w.rooms:rooms[rd.id]=rd
	var results=0
	for rd in w.rooms:
		if not rd.get("optional",false):continue
		results+=1
		var incoming={};var exit={}
		for l in w.links:
			if l.b==rd.id:incoming=l
			if l.a==rd.id:exit=l
		expect(not incoming.is_empty() and not exit.is_empty(),rd.id+" missing explicit links")
		if incoming.is_empty() or exit.is_empty():continue
		var mark=rd.grants[0]
		var point=R._v(mark.at)
		expect(incoming.secret and exit.secret,rd.id+" revealed as primary route")
		expect(incoming.challenge.action!=exit.challenge.action,rd.id+" merely repeats its first action")
		expect(mark.flag in exit.requires,rd.id+" alternate shortcut can bypass evidence")
		r.enter(rooms[exit.b],flags)
		var peek=gate_at(r,exit,R._v(exit.atB),flags)
		expect(peek.get("locked",false) and mark.flag in peek.get("missing",[]),rd.id+" early reverse shortcut accessible")
		r.enter(rooms[incoming.a],flags)
		var entry=gate_at(r,incoming,R._v(incoming.atA),flags)
		expect(entry.get("locked",false) and entry.get("action")==incoming.challenge.action,rd.id+" free entry without actual tool")
		r.enter(rd,flags)
		var retreat=gate_at(r,incoming,R._v(incoming.atB),flags)
		expect(not retreat.get("locked",true),rd.id+" cannot retreat with no spare pane")
		var blocking:Array[Rect2]=r.solids().duplicate();blocking.append_array(r.one_ways())
		var probe=P.new()
		expect(probe.can_stand(point,8,blocking),rd.id+" evidence cannot be read with full body")
		for stock in rd.stock:
			expect(probe.can_stand(R._v(stock.at),8,blocking),stock.id+" no pickup clearance")
		var found=false
		for option in r.interactions(point,flags):
			if option.kind=="witness" and option.flag==mark.flag:found=true
		expect(found,rd.id+" missing actual evidence interaction")
		var complete=flags.duplicate();complete[mark.flag]=true
		var locked=gate_at(r,exit,R._v(exit.atA),complete)
		expect(locked.get("locked",false) and locked.get("action")==exit.challenge.action,rd.id+" witness alone opened shortcut")
		var p=R._v(exit.atA)
		if exit.challenge.action=="weld_draw":
			expect(r.use_joint("draw",p).is_empty(),rd.id+" ignored combination")
			r.use_joint("weld",p)
			r.use_joint("draw",p)
		else:r.use_joint(exit.challenge.action,p)
		var unlocked=gate_at(r,exit,p,complete)
		expect(not unlocked.get("locked",true),rd.id+" actual two-stage latch remains stuck")
		var snapshot=r.snapshot()
		expect(r.validate_memory(rd.id,snapshot),rd.id+" cannot persist its latch")
		r.enter(rd,complete,snapshot)
		expect(not gate_at(r,exit,p,complete).get("locked",true),rd.id+" forgotten optional latch on revisit")
		for l in [incoming,exit]:
			if l.challenge.action!="transfer":continue
			r.enter(rooms[l.a],complete)
			var clear:Array[Rect2]=r.solids().duplicate();clear.append_array(r.one_ways())
			expect(probe.can_stand(R._v(l.atA),1,clear),str(l.id)+" destination has no flame clearance")
	for failure in failures:printerr(failure)
	print("Mastery room geometry, prerequisite and latch checks: ",checks,", chambers ",results,", failures ",failures.size())
	quit(0 if results==5 and failures.is_empty() else 1)
