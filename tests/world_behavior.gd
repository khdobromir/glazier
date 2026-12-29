extends SceneTree
## Scene-local behavioral regression tests, no debug keys in the game and no claim
## of player-input/routing/performance validation. Alternate locomotion and damage
## callbacks are stimulated directly to cover edge cases in a short deterministic run.
const R=preload("res://game/world/runtime.gd")
var failures:Array[String]=[]
var checks:=0
func check(ok:bool,what:String) -> void:
	checks+=1
	if not ok:failures.append(what)
func has_event(events:Array,kind:String) -> bool:
	for e in events:
		if e.kind==kind:return true
	return false
func _initialize() -> void:
	var w=R.load_world();var r=R.new();r.configure(w)
	var rooms={}
	for rd in w.rooms:rooms[rd.id]=rd
	# All archetypes must show a readable warning and a recovery, on their
	# production room geometry. Boss actors are not generic HP-only encounters.
	var covered={}
	for rd in w.rooms:
		r.enter(rd,{})
		if r.actor_boxes().is_empty():continue
		for a in r.view().actors:
			if covered.has(a.type):continue
			if a.echo:continue
			r.enter(rd,{})
			# Stationary player supplied to only this test world; simulation runs
			# every 1/60 s and never relocates an actor or bypasses its timer.
			var hero=a.pos+Vector2(-1.22,0); var bb=Rect2(hero-Vector2(.31,0),Vector2(.62,1.48))
			var saw={};var warns=0
			for i in 310:
				var events=r.step(hero,bb,[],1./60)
				for e in events:
					if e.subject==a.id and e.kind=="telegraph":warns+=1
				for z in r.view().actors:
					if z.id==a.id:saw[z.pose]=true
			check(warns>0 and saw.has("tell") and saw.has("attack") and saw.has("recover"),a.type+": missing attack states/warning")
			covered[a.type]=true
			if a.boss:
				check(not has_event(r.damage(a.id,a.max_hp*.55,hero,"conduct"),"boss_defeated"),a.type+": half hit killed")
				var phase=0
				for z in r.view().actors:
					if z.id==a.id:phase=z.phase
				check(phase==2,a.type+": no phase shift")
				check(has_event(r.damage(a.id,100.,hero,"conduct"),"boss_defeated"),a.type+": final resolve missing")
				check(not has_event(r.damage(a.id,100.,hero,"conduct"),"boss_defeated"),a.type+": duplicated resolve")
	check(covered.size()==22,"not all enemy and boss archetypes instantiated")
	r.enter(rooms["court.hearth"],{"credits":true,"homecoming":true,"bellows_open":true})
	var hearth=r.interactions(Vector2(2.5,0))
	check(not hearth.is_empty() and hearth[0].kind=="furnace" and not hearth[0].locked,"hearth doors overshadow checkpoint at its exact point")
	r.enter(rooms["court.hearth"],{})
	check(r.interactions(Vector2(8,0),{}).is_empty(),"final home witness accessible on fresh start")
	r.enter(rooms["court.cutting"],{"return_cut":true})
	var local=r.room
	var wire={}
	for f in local.features:
		if f.kind=="route_joint" and f.action=="return_cut":wire=f;break
	var wp=R._v(wire.at)
	check(not has_event(r.joints_cut_by(wp+Vector2(-1,3),wp+Vector2(1,3)),"joint_opened"),"near miss cut wire")
	check(has_event(r.joints_cut_by(wp+Vector2(-1,.9),wp+Vector2(1,.9)),"joint_opened"),"return through real wire did not cut")
	check(not has_event(r.joints_cut_by(wp+Vector2(-1,.9),wp+Vector2(1,.9)),"joint_opened"),"duplicated cut")
	var saved=r.snapshot();check(r.validate_memory(local.id,saved),"own valid save rejected")
	r.enter(local,{"return_cut":true},saved)
	check(r.joints.has(wire.id),"joint missing following re-entry")
	check(not r.validate_memory(local.id,{"joints":{"forged":true}}),"unknown saved joint accepted")
	r.enter(rooms["choir.narthex"],{"weld":true,"draw":true})
	var joint={}
	for f in r.room.features:
		if f.kind=="route_joint" and f.action=="weld_draw":joint=f
	wp=R._v(joint.at)
	check(not has_event(r.use_joint("draw",wp),"joint_opened"),"compound gate ignored order")
	check(has_event(r.use_joint("weld",wp),"partial_joint"),"compound: step missing")
	var mid=r.snapshot()
	check(r.validate_memory(r.room.id,mid),"unfinished compound support snapshot rejected")
	r.enter(rooms["choir.narthex"],{"weld":true,"draw":true},mid)
	r.step(Vector2.ZERO,Rect2(),[],1./60)
	check(not has_event(r.use_joint("draw",wp),"joint_opened"),"compound: dismantled tread still opened route")
	r.enter(rooms["choir.narthex"],{"weld":true,"draw":true},mid)
	r.step(Vector2.ZERO,Rect2(),[{"id":"body.01","kind":"support","room":r.room.id,"xy":wp}],1./60)
	check(has_event(r.use_joint("draw",wp),"joint_opened"),"compound: saved committed weld then draw didn't latch")
	r.enter(rooms["tide.trough"],{})
	var p0:Rect2=r.moving_platforms()[0].rect;var body=Rect2(0,0,.62,1.48)
	for i in 70:r.step(Vector2.ZERO,body,[],1./60)
	check(p0!=r.moving_platforms()[0].rect,"authored trough stationary")
	r.enter(rooms["white.die"],{})
	var boss=r.view().actors[0]
	r.damage(boss.id,10.,boss.pos,"heat")
	r.step(Vector2(3,0),body,[],1./60)
	check(r.moving_platforms().is_empty(),"final press invented a second route without player's glass")
	var placed=[{"id":"body.01","kind":"loose","room":r.room.id,"xy":Vector2(9,0),"claim":"player"}]
	r.step(Vector2(3,0),body,placed,1./60)
	check(not r.moving_platforms().is_empty() and r.moving_platforms()[0].plate=="body.01","material-derived press route absent")
	r.step(Vector2(3,0),body,[],1./60)
	check(r.moving_platforms().is_empty(),"returned plate left a phantom second route")
	for failure in failures:printerr(failure)
	print("Production combat/room checks: ",checks,"; distinct types: ",covered.size(),"; failures: ",failures.size())
	quit(1 if not failures.is_empty() else 0)
