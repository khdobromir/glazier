extends SceneTree
# Isolated encounter and brittle-action contracts, not game-input traversal.
const R=preload("res://game/world/runtime.gd")
var problems=[];var count:=0
func insist(ok:bool,what:String)->void:
	count+=1
	if not ok:problems.append(what)
func has_event(es:Array,name:String)->bool:
	for e in es:
		if e.kind==name:return true
	return false
func _initialize()->void:
	var w=R.load_world();var r=R.new();r.configure(w);var rooms={}
	for rd in w.rooms:rooms[rd.id]=rd
	r.enter(rooms["court.hopper"],{});var actor=r.view().actors[0]
	var hero:Vector2=actor.pos-Vector2(1.0,0)
	var pane={"id":"body.01","kind":"loose","xy":actor.pos+Vector2(-.8,0),"room":r.room.id,"claim":"player"}
	var taken=0
	for i in 150:
		for e in r.step(hero,Rect2(hero,Vector2(.6,1.48)),[pane],1./60):
			if e.kind=="carrier_take" and e.id==pane.id:taken+=1
	insist(taken>0,"sweeper never collected the actual player's pane")
	var escaped=r.damage(actor.id,99,hero,"return")
	insist(has_event(escaped,"carrier_drop"),"carrier destruction does not drop")
	r.enter(rooms["court.hopper"],{})
	var owner_plate=pane.duplicate();owner_plate.claim="world";var stolen=false
	for i in 150:stolen=stolen or has_event(r.step(hero,Rect2(),[owner_plate],1./60),"carrier_take")
	insist(not stolen,"resident glass can be stolen without consent by sweeping")
	r.enter(rooms["court.balance"],{})
	actor=r.view().actors[0];hero=actor.pos+Vector2(actor.facing*.7,0)
	insist(has_event(r.damage(actor.id,1,hero,"shot"),"reflect"),"shield fails front shot")
	insist(has_event(r.damage(actor.id,1,hero,"return"),"enemy_hit"),"shield blocks return cut")
	r.enter(rooms["garden.iris"],{})
	actor=r.view().actors[0];hero=actor.pos-Vector2(1.05,0)
	insist(not r.pin_candidate(actor.id),"idle mantis pin without lowered joint")
	var pin=false
	for i in 135:
		r.step(hero,Rect2(hero,Vector2(.6,1.48)),[],1./60)
		if r.pin_candidate(actor.id):
			var result=r.damage(actor.id,.2,hero,"weld");r.step(hero,Rect2(),[],1./60)
			pin=has_event(result,"enemy_hit") and not r.moving_platforms().is_empty()
			break
	insist(pin,"a grounded working mantis claw cannot become a step")
	r.enter(rooms["tide.siphon"],{})
	actor=r.view().actors[0];hero=actor.pos+Vector2(.45,0)
	var flight={"id":"body.02","kind":"flight","room":r.room.id,"xy":actor.pos+Vector2(.5,.4)}
	var bent=0
	for i in 100:
		for e in r.step(hero,Rect2(),[flight],1./60):
			if e.kind=="deflect" and e.id==flight.id:bent+=1
	insist(bent==1,"siphon must deflect once per committed stroke")
	r.enter(rooms["tide.lockhouse"],{})
	actor=r.view().actors[0];hero=actor.pos+Vector2(1.,0);var reversed=false
	r.damage(actor.id,9.,hero,"conduct")
	for i in 165:
		reversed=reversed or has_event(r.step(hero,Rect2(),[],1./60),"flow_reversed")
	insist(reversed,"ferryman phase 2 does not reverse physical flow")
	r.enter(rooms["choir.loft"],{});var av=r.view().actors
	insist(av.size()==2 and bool(av[0].shielded)!=bool(av[1].shielded),"singers lack distinct visible shield")
	var raw=r.snapshot();insist(not r.validate_memory(r.room.id,{"defeated":{"impossible":true}}),"invalid encounter ID accepted")
	insist(r.validate_memory(r.room.id,raw),"fresh snapshot rejected")
	for f in problems:printerr(f)
	print("Production material/enemy tactical tests: ", count, "; failed ", problems.size())
	quit(0 if problems.is_empty() else 1)
