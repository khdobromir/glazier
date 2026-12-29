extends SceneTree
# Isolated arena comparison, not a campaign playthrough or human balance result.
# Start each independent run at its authored retry point; combat proceeds solely
# by movement/attack/shot/return edges and the real player, ledger and enemy tick.
const R=preload("res://game/world/runtime.gd")
const P=preload("res://game/player/controller.gd")
const L=preload("res://game/core/ledger.gd")
var w:Dictionary
func _initialize() -> void:
	w=R.load_world();var arenas=0;var return_hits=0;var cautious=0;var responsive=0
	for room in w.rooms:
		if room.boss==null:continue
		arenas+=1
		var b=fight(room,false);var advanced=fight(room,true)
		return_hits+=int(advanced.return_hits);cautious+=int(b.clear);responsive+=int(advanced.clear)
		print(room.boss," stationary: ",b,"; mobile shot/return: ",advanced)
	print("Input-only isolated arena comparison; arenas=",arenas,", returned contacts=",return_hits,", stationary clears=",cautious)
	# This is a differential/anti-cheese check, NOT a certification that every
	# minimum-mass arena can be beaten by this fixed, intentionally simple bot.
	quit(0 if arenas==6 and return_hits>0 and cautious==0 and responsive==6 else 1)

func fight(room:Dictionary,mobile:bool) -> Dictionary:
	var runtime=R.new();runtime.configure(w);runtime.enter(room,{})
	var p=P.new();p.reset(R._v(room.checkpoint))
	var ledger=L.new();ledger.new_game(w);ledger.abilities["return_cut"]=true
	var committed=false;var dead=false;var cleared=false;var returned=0;var hits=0;var ticks=0
	var hurt_count=0
	for tick in 1190:
		ticks=tick+1
		var av=runtime.view().actors
		if av.is_empty():break
		var actor=av[0]
		for a in av:
			if not a.echo:actor=a;break
		var center:Vector2=actor.rect.get_center()
		var aim=(center-(p.pos+Vector2(0,.72))).normalized()
		var dx:float=center.x-p.pos.x
		var motion=0.
		var jump=false;var dash=false
		if not mobile:
			# Walk up once; then repeat only the ordinary close attack, including
			# if the target has moved away.
			if not committed:
				motion=signf(dx)
				if absf(dx)<1.02:committed=true
		else:
			if actor.pose=="tell" and float(actor.progress)>.58:
				motion=signf(dx);jump=p.grounded;dash=not p.grounded and p.dash_cooldown==0
			elif absf(dx)>3.25:motion=signf(dx)
			elif absf(dx)<1.1:motion=-signf(dx)
		var aev=runtime.step(p.pos,p.box(),ledger.view(room.id),1./60)
		for e in aev:
			if e.kind=="hero_hit" and p.dodge_ticks<=0 and ledger.invulnerable_ticks<=0:
				if not ledger.hit(room.id,p.pos+Vector2(0,.7),e.from):dead=true;break
				p.hurt(e.from,ledger.body_count());hurt_count+=1
		if dead:break
		var command={"move":motion,"jump_pressed":jump,"jump_held":jump or (mobile and p.vel.y>0),
			"dash_pressed":dash,"aim":aim,"attack_pressed":tick%16==0,"attack_held":false}
		p.step(command,runtime.solids(),runtime.one_ways(),ledger.body_count(),ledger.abilities,runtime.moving_platforms())
		if p.attack_hit:
			for aid in p.melee_hits(runtime.actor_boxes(),runtime.solids()):
				var res=runtime.damage(aid,1.,p.pos,"melee")
				for e in res:
					if e.kind=="enemy_hit":hits+=1
					if e.kind=="boss_defeated":cleared=true
		if mobile and tick%28==2 and ledger.body_count()>2:
			ledger.launch(room.id,p.pos+Vector2(0,.77),aim)
		if mobile and tick%28==17:ledger.recall(room.id)
		for e in ledger.step(room.id,p.pos+Vector2(0,.69),p.box(),runtime.solids(),runtime.actor_boxes()):
			if e.kind!="plate_hit":continue
			if e.hit_kind=="return":returned+=1
			for c in runtime.damage(e.target,e.amount,e.from,e.hit_kind):
				match c.kind:
					"reflect":ledger.deflect(e.id,room.id,Vector2(-aim.x*9,2.1))
					"enemy_hit":hits+=1
					"boss_defeated":cleared=true
					"carrier_drop":ledger.carrier_drop(room.id,c.subject,c.position)
		if mobile and p.pos.y < -2.:dead=true
		if dead or cleared:break
	var remain=runtime.view().actors
	return {"clear":cleared,"dead":dead,"ticks":ticks,"contact_hits":hits,"return_hits":returned,"hurt":hurt_count,
		"remaining_hp":snappedf(float(remain[0].hp),.1) if not remain.is_empty() else 0.}
