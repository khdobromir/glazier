extends SceneTree
# Isolated arena fixtures: unlike campaign_runner this deliberately starts each
# arena at its checkpoint with 1 pane using a legal ownership fixture. From the
# first arena tick onward only GlazierSession.tick commands may affect gameplay.
const S=preload("res://game/session.gd")
const R=preload("res://game/world/runtime.gd")
var w:Dictionary
var output:Array=[]
var index:=0
var nonce:int=0
func _initialize()->void:
	w=R.load_world();nonce=Time.get_ticks_usec() ^ int(Time.get_unix_time_from_system()*1000000.0)
	var retreats=0;var forced_retries=0
	for room in w.rooms:
		if room.boss==null:continue
		if exhausted_retreat(room):retreats+=1
		if forced_retry(room):forced_retries+=1
		for style:String in ["return","melee"]:
			var result=trial(room,style)
			output.append(result)
			print(result)
	var succeeded=0
	for room in w.rooms:
		if room.boss==null:continue
		for q in output:
			if q.boss==room.boss and q.win:succeeded+=1;break
	print("One-pane arrival with finite stock: ",succeeded," / 6 distinct arenas won by ordinary inputs.")
	print("Exhausted stock, no local glass, normal input retreat: ",retreats," / 6")
	var all_valid=true
	for record in output:
		if record.arrival!=1 or record.max_mass>3 or not record.retry_ok:all_valid=false
		if record.style=="return" and (not record.win or record.phase2<1 or record.stock_taken.size()!=2):all_valid=false
	print("Deliberately accepted attack with no spare pane, exact rollback: ",forced_retries," / 6")
	quit(0 if succeeded==6 and retreats==6 and forced_retries==6 and all_valid else 1)

func fixture(room:Dictionary)->GlazierSession:
	index+=1
	var s=S.new()
	s.setup(w,"/tmp/glazier-boss-qa-%d-%d/save.json" % [nonce,index])
	s.new_game()
	# The prior-room panes are neither destroyed nor minted. This models a lawful
	# one-pane arrival even if the player left seven loose plates elsewhere.
	for j in 7:
		if not s.ledger.launch(s.room_id,s.player.pos+Vector2(0,.8),Vector2.RIGHT):
			push_error("fixture could not distribute 7 panes")
	s.flags["return_cut"]=true
	match room.boss:
		"gardener":s.flags["weld"]=true;s.flags["collector"]=true
		"ferryman":s.flags["draw"]=true;s.flags["collector"]=true
		"choir","restorer","last_form":
			for flag in ["collector","gardener","ferryman","weld","draw","conduct"]:s.flags[flag]=true
			if room.boss=="last_form":
				for flag in ["choir","transfer","bellows_open","homecoming"]:s.flags[flag]=true
	s._sync_abilities()
	s._enter(room.id,R._v(room.checkpoint),true)
	s.drain()
	return s

func trial(room:Dictionary,style:String)->Dictionary:
	var s=fixture(room)
	var initial_mass=s.ledger.body_count()
	var original=s.ledger.snapshot()
	
	var failures=0;var ticks=0;var hits=0;var shots=0;var returns=0;var phase2=0
	var min_mass=initial_mass;var max_mass=initial_mass
	var took_stock={}
	var local_stock={}
	for pane in room.stock:local_stock[pane.id]=true
	var acquire=true;var next_jump=false;var retries_verified=true;var st=0
	var hero_old:Vector2=s.player.pos
	for i in 5500:
		ticks=i+1
		var mass=s.ledger.body_count()
		max_mass=maxi(max_mass,mass);min_mass=mini(min_mass,mass)
		if mass<=1 and i>40:acquire=true
		var actors=s.chamber.view().actors
		if actors.is_empty():break
		var a:Dictionary=actors[0]
		for actor in actors:
			if actor.boss and not actor.echo:a=actor;break
		var center:Vector2=a.rect.get_center()
		var dx:float=center.x-s.player.pos.x
		var aim=(center-(s.player.pos+Vector2(0,.8))+Vector2(0,2.*pow(dx/24.,2))).normalized()
		var command={"aim":aim,"move":0.0,"recall_pressed":i%31==1 and style=="return"}
		if style=="return" and mass>1 and i%31==0 and absf(dx)<5.4 and a.pose in ["attack","recover"]:
			var active=false
			for p in s.ledger.view(room.id):
				if p.get("claim")=="player" and p.kind in ["flight","return","carried"] and p.get("xy",Vector2.ZERO).distance_to(s.player.pos)<5.:active=true;break
			command.shot_pressed=not active
			if command.shot_pressed:shots+=1
		var x_target:float=s.player.pos.x
		var raw=s.player.pos.x
		if acquire:
			var best=INF
			var target={}
			for p in s.ledger.view(room.id):
				if p.kind not in ["loose","collector"] or not local_stock.has(p.id):continue
				var distance=p.xy.distance_to(s.player.pos)
				if distance<best:best=distance;target=p
			if not target.is_empty():
				x_target=target.xy.x
				command.move=signf(x_target-raw) if absf(x_target-raw)>.09 else 0.
				command.interact_pressed=false
				command.drop=target.xy.y<s.player.pos.y-.13
				if s.player.grounded and target.xy.y>s.player.pos.y+.35:command.jump_pressed=true;command.jump_held=true
			else:acquire=false
			if s.ledger.body_count()>=3:acquire=false
		if not acquire:
			var distance=absf(dx)
			var direction=signf(dx)
			var tell:bool=a.pose=="tell"
			var attack:bool=a.pose=="attack"
			var recovering:bool=a.pose=="recover"
			var same_side:bool=(s.player.pos.x-center.x)*float(a.facing)>0
			if style=="return":
				if (tell and float(a.progress)>.58) or (attack and distance<1.6):
					command.move=direction
					command.jump_pressed=s.player.grounded and not next_jump
					command.dash_pressed=not s.player.grounded and s.player.dash_cooldown==0
				elif distance>3.1:command.move=direction
				elif distance<1.15:command.move=-direction
			else:
				if tell and same_side and float(a.progress)>.32 and distance<3.0:
					# Move to the other side while the attack direction is committed.
					command.move=direction
					command.jump_pressed=s.player.grounded and not next_jump
					command.dash_pressed=s.player.dash_cooldown==0 and (distance<1.95 or float(a.progress)>.68)
				elif attack and same_side and distance<1.75:
					command.move=-direction
					command.jump_pressed=s.player.grounded and not next_jump
				elif recovering or not same_side:
					if distance>1.0:command.move=direction
				elif distance>2.0:command.move=direction
				if recovering or not same_side:command.attack_pressed=distance<1.72 and s.player.attack=="idle"
			if style=="return" and distance<1.8:command.attack_pressed=s.player.attack=="idle"
			if s.player.grounded and not command.get("jump_pressed",false) and absf(s.player.pos.x-hero_old.x)<.001 and absf(float(command.move))>.5:
				st+=1
				if st>12:command.jump_pressed=not next_jump;command.dash_pressed=true;st=0
			else:st=0
			command.jump_held=command.get("jump_pressed",false) or (next_jump and not s.player.grounded and s.player.vel.y>0)
		next_jump=bool(command.get("jump_held",false))
		hero_old=s.player.pos
		s.tick(command)
		if s.room_id != room.id:
			printerr("fixture escaped its arena: ",room.id," -> ",s.room_id)
			break
		for event in s.drain():
			match event.kind:
				"enemy_hit":hits+=1
				"boss_phase":phase2+=1
				"plate_hit":
					if event.get("hit_kind")=="return":returns+=1
				"plate_moved":
					if local_stock.has(event.id) and event.get("new")=="body":took_stock[event.id]=true
				"died":
					failures+=1
					if not s.ledger.validate_snapshot(s.ledger.snapshot()) or s.ledger.snapshot()!=original:retries_verified=false
					if not s.player.pos.is_equal_approx(R._v(room.checkpoint)):retries_verified=false
					if s.ledger.body_count()!=1 or s.flags.has(room.boss):retries_verified=false
					if s.chamber.view().actors.is_empty() or s.chamber.view().actors[0].phase!=1:retries_verified=false
					# On death the exact finite stock IDs are restored; no duplicate.
					for p in room.stock:
						var count=0
						for live in s.ledger.view(room.id):
							if live.id==p.id:count+=1
						if count!=1:retries_verified=false
					acquire=true;next_jump=false
		if s.flags.get(room.boss,false):break
		if failures>=4 or not retries_verified:break
	var remain=s.chamber.view().actors
	return {"boss":room.boss,"style":style,"arrival":initial_mass,"max_mass":max_mass,"stock_taken":took_stock.keys(),
		"win":s.flags.get(room.boss,false),"ticks":ticks,"deaths":failures,"hits":hits,"returns":returns,
		"shots":shots,"phase2":phase2,"retry_ok":retries_verified,"local_hp":snappedf(float(remain[0].hp),.1) if not remain.is_empty() else 0.}

func exhausted_retreat(room:Dictionary)->bool:
	var s=fixture(room)
	var snap=s.ledger.snapshot()
	# Legitimate finite consumed stock placed in a different room for this
	# fixture. No deletion, new body slot, local pickup, or debug movement
	# after the test starts. All movement and opening a door are input ticks.
	for p in room.stock:
		snap.plates[p.id]={"tag":"loose","room":"court.hearth","xy":[4.5,.12],
			"claim":"player","ready":0}
	if not s.ledger.restore(snap):return false
	s.checkpoint();s.drain()
	var inbound={}
	for l in w.links:
		if l.b==room.id:
			inbound=l;break
	if inbound.is_empty():return false
	var target=R._v(inbound.atB)
	for tick in 240:
		var dx:float=target.x-s.player.pos.x
		var reached=absf(dx)<.1 and s.player.pos.distance_to(target)<.3
		var command={"move":signf(dx) if not reached else 0.,"interact_pressed":reached}
		s.tick(command)
		if s.room_id!=room.id:
			var ok=(s.room_id==inbound.a and s.ledger.body_count()==1 and s.ledger.validate_snapshot(s.ledger.snapshot()))
			print(room.boss," depleted retreat -> ",s.room_id,", ",ok)
			return ok
	print(room.boss," depleted retreat blocked near ",s.player.pos)
	return false

func forced_retry(room:Dictionary)->bool:
	var s=fixture(room)
	var snap=s.ledger.snapshot()
	for p in room.stock:
		snap.plates[p.id]={"tag":"loose","room":"court.hearth","xy":[4.5,.12],"claim":"player","ready":0}
	if not s.ledger.restore(snap):return false
	s.checkpoint();s.drain()
	var original=s.ledger.snapshot()
	var original_actors=s.chamber.view().actors
	for tick in 1600:
		var actor={}
		for a in s.chamber.view().actors:
			if a.boss and not a.echo:actor=a;break
		if actor.is_empty():return false
		var distance:float=actor.pos.x-s.player.pos.x
		var speed=signf(distance) if absf(distance)>.65 else 0.
		# Deliberately walk into the committed attack, rather than call hurt
		# or death directly. The first actual accepted hit should restore.
		s.tick({"move":speed,"aim":(actor.pos-s.player.pos).normalized()})
		for e in s.drain():
			if e.kind!="died":continue
			var restored=(s.ledger.snapshot()==original and s.ledger.body_count()==1
				and s.player.pos.is_equal_approx(R._v(room.checkpoint))
				and s.chamber.view().actors==original_actors and not s.flags.get(room.boss,false))
			print(room.boss," forced retry restored all original records: ",restored)
			return restored
	print(room.boss," forced retry couldn't provoke actual death")
	return false
