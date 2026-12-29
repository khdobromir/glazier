extends RefCounted
const Actor = preload("res://game/world/combat_actor.gd")
var actors: Dictionary = {}
var shots: Array[Dictionary] = []
var fixed: Array[Rect2] = []
var floors: Array[Rect2] = []
var supports: Array[Dictionary] = []
var defeated: Dictionary = {}
var room_id := ""
var boss_type := ""
var width := 20.0
var clock := 0.0
var seq := 0
var bank: Dictionary = {}
var reversed := false
var tide_clock := 0.0
var deflected := {}
var arena_open := false
var material_route: Array[Dictionary] = []
var _copies: Dictionary = {}

func enter(room:Dictionary, defs:Dictionary, flags:Dictionary, saved:Dictionary, solid_rects:Array[Rect2], ledges:Array[Rect2]) -> void:
	actors.clear();shots.clear();supports.clear();material_route.clear();_copies.clear();deflected.clear();arena_open=false; reversed=false
	clock=0.;tide_clock=0.;seq=0;room_id=str(room.id);width=float(room.size[0]);boss_type=str(room.boss) if room.boss!=null else ""
	fixed=solid_rects;floors=solid_rects.duplicate();floors.append_array(ledges);bank=defs
	defeated=saved.get("defeated",{}).duplicate(true)
	for encounter in room.encounters:
		_spawn(str(encounter.id),str(encounter.enemy),_v(encounter.at),false)
	if boss_type!="" and not flags.get(boss_type,false):
		# An incomplete fight always resets as a whole; the regular retry snapshot
		# outside the arena must not deserialize a defeated boss without its flag.
		defeated.erase(room_id+".boss");defeated.erase(room_id+".boss.echo")
		_spawn(room_id+".boss",boss_type,Vector2(width*.64,_ground(width*.64,2)),true)
	elif boss_type!="":
		arena_open=true

func _spawn(key:String,t:String,p:Vector2,b:bool) -> void:
	if not bank.has(t): return
	if not defeated.has(key):
		var a=Actor.new();a.setup(key,t,bank[t].combat,p,b);actors[key]=a
		if t=="moth" or t=="weaver":
			a.pos.y+=1.35;a.home=a.pos
	if t in ["singers","choir"] and not defeated.has(key+".echo"):
		var ep=Vector2(clampf(p.x-3.3,1.4,width-1.4),p.y)
		ep.y=_ground(ep.x,p.y+1.6)
		var a=Actor.new();a.setup(key+".echo",t,bank[t].combat,ep,b,true);a.cycles=1
		# Paired normal enemies are separate bodies. Boss has one shared pool.
		a.state("idle",.87);actors[a.id]=a

func _v(p:Variant) -> Vector2:
	if p is Vector2:return p
	if (p is Array or p is PackedFloat32Array) and p.size()>=2:return Vector2(float(p[0]),float(p[1]))
	return Vector2.ZERO

func _ground(x:float, ceiling:float=1.0) -> float:
	var top=-20.0
	for r in floors:
		if x>=r.position.x and x<=r.end.x and r.end.y<=ceiling+.001:
			top=maxf(top,r.end.y)
	return top

func _walk(a, dx:float) -> void:
	var x=clampf(a.pos.x+dx,.65,width-.65)
	if a.type in ["moth","weaver"]:
		a.pos.x=x;a.pos.y=move_toward(a.pos.y,a.home.y+.18*sin(a.total*2.7),absf(dx)+.035);return
	var y=_ground(x,a.pos.y+.72)
	if y>-3.0 and y>=a.pos.y-1.1:
		a.pos=Vector2(x,y)
	elif not a.boss and absf(dx)>.01:
		a.facing=-a.facing

func _e(k:String,a,p:Vector2,extra:Dictionary={}) -> Dictionary:
	var e={"kind":k,"subject":a.id,"type":a.type,"position":p,"xy":p};e.merge(extra,true);return e

func _shot(a,p:Vector2,v:Vector2,k:String,radius:float=.15,gravity:float=0.,life:float=2.2) -> void:
	seq+=1
	shots.append({"id":room_id+".hazard"+str(seq),"source":a.id,"type":k,"pos":p,"vel":v,
		"rect":Rect2(p-Vector2.ONE*radius,Vector2.ONE*radius*2),"radius":radius,"g":gravity,"life":life,"spent":false})

func _nearest_plate(p:Vector2, plates:Array, within:float, warm_only:bool=false) -> Dictionary:
	var best={}; var dist=within*within
	for q in plates:
		if q is not Dictionary:continue
		if str(q.get("kind","")) not in (["lodged","loose","support"] if warm_only else ["loose","collector"]):continue
		if q.has("room") and str(q.room)!=room_id:continue
		if q.get("claim","player")=="world":continue
		# A deliberately secured support is never stolen. A hot lodged plate
		# may attract a moth without changing anybody's ownership.
		if warm_only and not q.get("warm",q.get("heated",false)):continue
		var point=_v(q.get("xy",q.get("pos",Vector2.ZERO)));var ds=p.distance_squared_to(point)
		if ds<dist:
			best={"id":str(q.id),"xy":point};dist=ds
	return best

func _open(a, hero:Vector2, plates:Array, events:Array[Dictionary]) -> void:
	a.cycles+=1;a.origin=a.pos
	a.facing=1. if hero.x>=a.pos.x else -1.
	a.target=hero;a.witness=""
	if a.type in ["sweeper","welder","restorer"]:
		var glass=_nearest_plate(a.pos,plates,4.3)
		if not glass.is_empty():a.target=glass.xy;a.witness=glass.id
	if a.type=="moth":
		var hot=_nearest_plate(a.pos,plates,8,true)
		if not hot.is_empty():a.target=hot.xy
	if a.type=="anchorite":
		a.target.x=clampf(a.pos.x+a.facing*4.8,.7,width-.7)
	if a.boss:a.cuts_taken=0
	if a.type=="ferryman" and a.phase==2:a.target.x=clampf(hero.x+a.facing*.6,1,width-1)
	a.state("tell",float(a.stats.tell)*(1. if a.phase==1 else .9))
	events.append(_e("telegraph",a,a.pos,{"target":a.target,"phase":a.phase}))

func _platform(a,x:float,y:float,length:float,duration:float) -> void:
	var sid=a.id+".limb"
	for p in supports:
		if p.id==sid:return
	supports.append({"id":sid,"source":a.id,"rect":Rect2(x-length/2.,y-.15,length,.15),
		"one_way":true,"delta":Vector2.ZERO,"remaining":duration})

func _attack_start(a, events:Array[Dictionary]) -> void:
	a.state("attack",float(a.stats.active))
	var p:Vector2=a.pos+Vector2(0,float(a.stats.height)*.67)
	var facing:float=a.facing;var direction=(a.target+Vector2(0,.52)-p).normalized()
	match a.type:
		"spitter":_shot(a,p,Vector2(facing*4.6,3.5),"droplet",.21,-6.8,2.)
		"lens":_shot(a,p,direction*5.4,"ray",.13,0,2.1)
		"bellman":_shot(a,a.pos+Vector2(facing*.6,.2),Vector2(facing*4.4,0),"wave",.2)
		"singers":
			if a.cycles%2==0:_shot(a,p,direction*4.1,"chime",.18)
		"snail":_platform(a,a.pos.x+facing*1.1,a.pos.y+.6,1.65,3.)
		"sweeper","welder","restorer":
			if a.witness!="":
				events.append(_e("carrier_take",a,a.target,{"id":a.witness,"target":a.id}))
			if a.type=="restorer" or (a.type=="welder" and a.witness!=""):
				_platform(a,a.pos.x+facing*1.8,a.pos.y+1.15,2.1,4.2)
			if a.type=="restorer" and a.phase==2:_shot(a,p,Vector2(facing*3.2,2.2),"shard",.19,-3.4)
		"collector":
			if a.phase==2 and a.cycles%2==0:
				for xoff in [-2.4,-.9,.6,2.1]:
					_shot(a,Vector2(clampf(a.target.x+xoff-1.3,.7,width-.7),a.target.y+3.4),
						Vector2(1.7,-3.9),"shard",.17,0,1.2)
		"gardener":
			if a.phase==2:
				# Only our authored regrown limbs are clipped here, never a plate
				# in the ledger. Root can turn an explicitly hit player seam loose.
				for i in range(supports.size()-1,-1,-1):
					if supports[i].source==a.id:supports.remove_at(i)
				_platform(a,a.pos.x-facing*1.85,a.pos.y+1.15,2.4,3.6)
		"ferryman":
			if a.phase==2:
				reversed=not reversed
				events.append(_e("flow_reversed",a,a.pos))
			_shot(a,a.pos+Vector2(facing,.24),Vector2(facing*(4.4 if reversed else 3.2),0),"wave",.22)
		"choir":
			if a.phase==2 or (a.cycles%2==0)==a.echo:
				if a.echo:_shot(a,p,direction*4.4,"chime",.18)
				else:_shot(a,a.pos+Vector2(facing,.23),Vector2(facing*3.7,0),"wave",.21)
		"last_form":
			if a.phase==2:
				_shot(a,Vector2(a.target.x, a.target.y+3.6),Vector2(0,-3.7),"press",.38,0,1.3)
				# The extra walkable path is built from the actual local panes in _cast_die().

func _arc(a,t:float,height:float,span:float,air:bool=false) -> void:
	var tx=clampf(a.origin.x+clampf(a.target.x-a.origin.x,-span,span),.7,width-.7)
	var ty=_ground(tx,maxf(a.origin.y+1.35,a.target.y+.4))
	if ty < -2.0:tx=a.origin.x;ty=a.origin.y
	if air:ty=maxf(ty,a.target.y+.18)
	a.pos=a.origin.lerp(Vector2(tx,ty),t)+Vector2(0,sin(t*PI)*height)

func _front(a,reach:float,height:float,offset:float=.1) -> Rect2:
	var endx=a.pos.x+a.facing*reach
	return Rect2(minf(a.pos.x,endx)-.12,a.pos.y+offset,absf(endx-a.pos.x)+.24,height)

func _attack_tick(a,hero:Vector2,box:Rect2,plates:Array,dt:float,out:Array[Dictionary]) -> void:
	var t=clampf(a.age/a.duration,0,1)
	var shape=Rect2()
	match a.type:
		"hopper":_arc(a,t,1.8,4.0);shape=a.rect().grow(.09)
		"moth":_arc(a,t,.15,4.8,true);shape=a.rect()
		"weaver":
			_arc(a,t,-.65,2.4,true);shape=a.rect().grow(.13)
		"bearer","strider","anchorite","duelist":
			var speed={"bearer":2.55,"strider":5.7,"anchorite":7.0,"duelist":7.4}
			_walk(a,a.facing*float(speed[a.type])*dt)
			shape=_front(a,.95 if a.type=="duelist" else .72,.7)
		"mantis","gardener":
			if t<.44:_walk(a,a.facing*3.15*dt)
			shape=_front(a,(2.25 if a.boss else 1.7),.65,.33 if t<.7 else .1)
		"sweeper","snail","welder","restorer":
			if (a.type=="restorer" or a.type=="welder") and a.witness!="":shape=Rect2()
			else:shape=_front(a,1.45 if not a.boss else 2.15,.68)
		"collector":
			if a.phase==1 or a.cycles%2==1:
				_walk(a,a.facing*2.7*dt);shape=_front(a,1.85,.85)
		"ferryman":
			if t>.45:shape=_front(a,1.9,.45,1.0)
		"last_form":
			if a.phase==1 or a.cycles%2==1:
				_walk(a,a.facing*2.05*dt);shape=_front(a,2.1,1.1)
		"siphon":
			var jet=_front(a,2.9,.8,.25)
			for q in plates:
				if q is not Dictionary or str(q.get("kind",""))!="flight":continue
				var key=str(q.id)+":"+str(a.cycles)+":"+a.id
				if not deflected.has(key) and jet.has_point(_v(q.get("xy",Vector2.ZERO))):
					deflected[key]=true
					out.append(_e("deflect",a,_v(q.xy),{"id":str(q.id),"velocity":Vector2(a.facing*3.4,2.35)}))
			shape=jet
	if not shape.has_area() and a.type in ["lens","bellman","singers","spitter","choir"]:
		# A close body stays punishable during its visible active contact, but the
		# body's status alone isn't a permanent walking damage collider.
		shape=a.rect().grow(-.09)
	a.contact_box=shape
	if shape.has_area() and not a.hit_spent and shape.intersects(box):
		a.hit_spent=true;out.append(_e("hero_hit",a,a.pos,{"from":a.pos,"amount":1}))

func _step_shots(hero_box:Rect2,dt:float,out:Array[Dictionary]) -> void:
	for i in range(shots.size()-1,-1,-1):
		var q=shots[i];var old:Vector2=q.pos;var vel:Vector2=q.vel
		vel.y+=float(q.g)*dt;q.vel=vel;q.pos=old+vel*dt
		if q.type=="wave":
			var level=_ground(q.pos.x,old.y+.72)
			if level < -2.0:shots.remove_at(i);continue
			q.pos.y=level+float(q.radius)
		var radius=float(q.radius);q.rect=Rect2(q.pos-Vector2.ONE*radius,Vector2.ONE*radius*2)
		q.life-=dt
		# Swept AABB against the hero and solid faces. A ray never hurts through
		# the nearer wall; moving a slow projectile into the hero only scores once.
		var t_hit=_segment(old,q.pos,hero_box.grow(radius))
		var t_wall=2.
		if q.type!="wave":
			for block in fixed:t_wall=minf(t_wall,_segment(old,q.pos,block.grow(radius*.7)))
		if t_hit<=1 and t_hit<t_wall:
			out.append({"kind":"hero_hit","subject":q.source,"position":q.pos,"xy":q.pos,"from":old,"amount":1})
			shots.remove_at(i)
		elif t_wall<=1 or q.life<=0 or q.pos.x<0 or q.pos.x>width or q.pos.y < -2.1:
			shots.remove_at(i)

func _segment(a:Vector2,b:Vector2,r:Rect2) -> float:
	var d=b-a;var lo=0.0;var hi=1.0
	for k in [0,1]:
		var origin=float(a[k]);var delta=float(d[k]);var left=float(r.position[k]);var right=float(r.end[k])
		if absf(delta)<.00001:
			if origin<left or origin>right:return 2.
		else:
			var t0=(left-origin)/delta;var t1=(right-origin)/delta
			lo=maxf(lo,minf(t0,t1));hi=minf(hi,maxf(t0,t1))
			if lo>hi:return 2.
	return lo

func _cast_die(plates:Array) -> void:
	material_route.clear()
	var form=actors.get(room_id+".boss",null)
	if boss_type!="last_form" or form==null or form.phase!=2 or form.hp<=0:return
	var fresh={}
	for q in plates:
		if q is not Dictionary or str(q.get("kind","")) not in ["loose","lodged","support"]:continue
		if q.get("claim","player")=="world" or str(q.get("room",room_id))!=room_id:continue
		var point=_v(q.get("xy",Vector2.ZERO))
		var id=str(q.id)
		if not _copies.has(id):
			# The die extrudes a shelf *beside* the real pane, never changes
			# its owner or mints another collectable plate.
			var level=_ground(point.x,point.y+.55)
			if level < -2.:continue
			_copies[id]=Rect2(clampf(point.x-1.,.4,width-2.6),level+.83,1.9,.18)
		fresh[id]=true
		material_route.append({"id":room_id+".die."+id,"source":form.id,"rect":_copies[id],
			"delta":Vector2.ZERO,"one_way":true,"plate":id})
	for k in _copies.keys():
		if not fresh.has(k):_copies.erase(k)

func step(hero:Vector2,box:Rect2,plates:Array,dt:float) -> Array[Dictionary]:
	var out:Array[Dictionary]=[];clock+=dt;_cast_die(plates)
	tide_clock+=(-dt if reversed else dt)
	for i in range(supports.size()-1,-1,-1):
		supports[i].remaining-=dt
		if supports[i].remaining<=0:supports.remove_at(i)
	for a in actors.values():
		if a.hp<=0:continue
		a.total+=dt;a.age+=dt;a.vulnerable=maxf(0,a.vulnerable-dt)
		var dx=hero.x-a.pos.x;var distance=absf(dx)
		if a.pose in ["idle","walk"]:
			var interested=distance<float(a.stats.interest) and absf(hero.y-a.pos.y)<5.2
			if not interested:
				a.pose="idle";continue
			if absf(dx)>.09:a.facing=signf(dx)
			if a.age>=a.duration and (distance<float(a.stats.reach) or (a.boss and a.age>3.1)):
				_open(a,hero,plates,out)
			else:
				a.pose="walk"
				if distance>float(a.stats.reach)*.65:_walk(a,a.facing*float(a.stats.stride)*dt)
		elif a.pose=="tell":
			if a.age>=a.duration:_attack_start(a,out)
		elif a.pose=="attack":
			_attack_tick(a,hero,box,plates,dt,out)
			if a.age>=a.duration:
				if a.type=="siphon":deflected.clear()
				a.completed_attacks+=1
				a.state("recover",float(a.stats.recover))
				if a.boss:
					# After following through, withdraw to the next working position.
					# A player who never moves cannot repeatedly cut inside the torso.
					a.step_out=-a.facing*(2.4 if a.cycles%2==0 else 1.45)
				if a.type=="gardener" and a.phase==1:_platform(a,a.pos.x-a.facing,a.pos.y+.7,1.65,1.6)
		elif a.pose in ["recover","hurt"]:
			if a.boss and absf(a.step_out)>.03 and a.age<a.duration*.56:
				var retreat=clampf(float(a.step_out),-dt*4.4,dt*4.4)
				_walk(a,retreat);a.step_out-=retreat
			if a.type in ["weaver","moth"]:
				a.pos.y=move_toward(a.pos.y,a.home.y,dt*1.6)
			if a.age>=a.duration:a.state("idle",.24 if a.boss else .35)
	_step_shots(box,dt,out);return out

func damage(key:String,amount:float,source:Vector2,kind:String) -> Array[Dictionary]:
	var out:Array[Dictionary]=[]
	var a=actors.get(key)
	if a==null or a.hp<=0 or amount<=0:return out
	var controller=actors.get(room_id+".boss",a) if a.boss else a
	var front=(source.x-a.pos.x)*a.facing>.01
	var rear=not front
	var weakened=kind in ["heat","conduct","conducted","weld","welded"]
	if weakened:
		a.vulnerable=1.8
		if a.type in ["mantis","gardener","snail","welder","restorer"]:
			a.state("recover",1.24);_platform(a,a.pos.x,a.pos.y+float(a.stats.height)*.58,1.75,1.6)
		if a.type=="restorer":supports.clear()
	if a.type in ["singers","choir"] and not weakened and a.vulnerable<=0:
		# Alternating shield is shared by the two actual targets. Killing the
		# partner removes it rather than creating an invulnerable orphan.
		var base=key.trim_suffix(".echo")
		var partner=actors.get(base if a.echo else base+".echo")
		var shielded=((int(floor(clock/1.35))%2==0)==a.echo)
		if partner!=null and partner.hp>0 and shielded and kind!="return" and not weakened:
			out.append(_e("blocked",a,a.pos,{"target":key}));return out
	if a.vulnerable<=0 and front and a.pose!="recover" and kind!="return":
		if a.type in ["bearer","collector"] or (a.type=="lens" and kind in ["shot","launch"]):
			out.append(_e("reflect" if kind in ["shot","launch"] else "blocked",a,a.pos,{"target":key}));return out
	# Large bodies have a loaded frame, not permanent vulnerability. The rim
	# closes after two contacts in a cycle (three for a heated joint).
	# The early return is harmless if the shot is still embedded, not deleted.
	if a.boss:
		var cycle_open:bool=a.pose in ["attack","recover"] or weakened or a.vulnerable>0
		if a.type in ["collector","gardener","duelist"] and rear and a.pose=="tell":cycle_open=true
		var spatial:bool=true
		if a.type=="gardener" or a.type=="restorer" or a.type=="last_form":
			if kind=="melee" and not weakened and a.vulnerable<=0:
				spatial=a.pose=="recover" and absf(source.x-a.pos.x)>.48
		if a.type=="choir" and kind=="melee":
			spatial=a.pose=="recover" or a.vulnerable>0
		if not cycle_open or not spatial or a.cuts_taken>=(3 if weakened or a.vulnerable>0 else 2):
			out.append(_e("blocked",a,a.pos,{"target":key}));return out
		a.cuts_taken+=1
	var multiplier=1.0
	if a.type in ["bearer","collector","duelist"] and rear:multiplier=1.45
	if a.type=="weaver" and kind=="return":multiplier=1.8;a.state("recover",1.1)
	if a.type=="moth" and kind=="return":a.state("recover",.75)
	if a.type=="hopper" and kind=="shot" and a.pose=="tell":a.target.x=lerpf(a.origin.x,a.target.x,.5)
	if a.type=="strider" and kind in ["return","shot"] and a.pose=="attack":a.state("recover",.78)
	if a.type in ["choir","restorer","last_form"] and a.vulnerable>0:multiplier=1.55
	var actual=maxf(.1,amount*multiplier)
	controller.hp=maxf(0,controller.hp-actual)
	if a.boss:
		for voice in actors.values():
			if voice.boss:voice.hp=controller.hp
	out.append(_e("enemy_hit",a,a.pos,{"target":key,"amount":actual}))
	if controller.hp<=0:
		if a.boss:
			for voice in actors.values():
				if voice.boss:
					voice.state("defeated",1);defeated[voice.id]=true
					out.append(_e("carrier_drop",voice,voice.pos))
			shots.clear();supports.clear();arena_open=true
			out.append(_e("boss_defeated",controller,controller.pos,{"target":controller.type,"flag":controller.type}))
		else:
			a.state("defeated",1);defeated[a.id]=true
			out.append(_e("carrier_drop",a,a.pos));out.append(_e("enemy_defeated",a,a.pos,{"target":key}))
	elif a.boss and controller.phase==1 and controller.hp<=controller.maximum*.5:
		for voice in actors.values():
			if voice.boss:
				voice.phase=2;voice.phase_start_attack=voice.completed_attacks;voice.cuts_taken=0
				voice.state("tell",float(voice.stats.tell));voice.target=source
				voice.origin=voice.pos;voice.facing=signf(source.x-voice.pos.x) if absf(source.x-voice.pos.x)>.01 else voice.facing
		out.append(_e("boss_phase",controller,controller.pos,{"phase":2,"target":controller.type}))
	elif not a.boss and a.pose not in ["recover","hurt","attack","tell"]:
		# Don't let repeated taps cancel every warning and active frame.
		a.state("hurt",.18)
	return out

func boxes() -> Dictionary:
	var b={}
	for a in actors.values():
		if a.hp>0:b[a.id]=a.rect()
	return b

func actor_views() -> Array:
	var result=[]
	for a in actors.values():
		if a.hp>0:
			var v:Dictionary=a.view()
			var paired=(a.type in ["singers","choir"])
			var base:String=a.id.trim_suffix(".echo")
			var partner=actors.get(base if a.echo else base+".echo") if paired else null
			var shielded=paired and partner!=null and partner.hp>0 and ((int(floor(clock/1.35))%2==0)==a.echo)
			if a.boss:
				shielded=shielded or (a.pose not in ["attack","recover"] or a.cuts_taken>=2)
				v.seam=not shielded or a.vulnerable>0
			v.shielded=shielded and a.vulnerable<=0
			result.append(v)
	return result
