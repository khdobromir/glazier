class_name GlazierCampaignTest
extends SceneTree
## Continuous, input-only run over the production GlazierSession. Planning
## clones only the movement controller; live position, ledger and flags are read-only.
## No grants, damage calls, teleports, recovery cheats or bypasses of route locks.
const Session := preload("res://game/session.gd")
const Move := preload("res://game/player/controller.gd")
const BEAM := 18
const SLICE := 8
const MOVE_STATE := ["pos","vel","facing","grounded","height","_coyote","_jump_buffer","_drop_ticks","_air_dash","dash_ticks","dash_cooldown","dodge_ticks","dashing","_dash_direction","_hurt_ticks","hook_active","_hook_ticks","hook_target","attack","attack_ticks","attack_aim","attack_reach","_extension","_retract_pending"]
var s: GlazierSession
var world: Dictionary
var failures: Array = []
var trace: Array = []
var milestones: Array = []
var inputs: Array = []
var hard_stop := false
var frames := 0
var deaths := 0
var previous_jump := false
var attack_hold := false
var limit := 105000
var verbose := false
var evidence := ""
var replay_path := ""
var branch := "garden"
var ending_variant := "window"
var savedir := ""
var gifted := ""
var save_reload := true
var no_gift := false
var secret := false
var visited_postcredits := false
var _phase := ""
var _recent: Array = []
var _counts := {}
var route: Array = []
func V(q: Variant) -> Vector2:
	if q is Vector2: return q
	return Vector2(float(q[0]),float(q[1]))
func plain(q:Variant)->Variant:
	if q is Vector2:return [q.x,q.y]
	if q is Rect2:return [q.position.x,q.position.y,q.size.x,q.size.y]
	if q is Dictionary:
		var r:Dictionary={}
		for k in q:r[str(k)]=plain(q[k])
		return r
	if q is Array:
		var r:Array=[]
		for p in q:r.append(plain(p))
		return r
	return q
func note(message:String)->void:
	var record:Dictionary={"stage":_phase,"message":message,"frame":frames,"room":s.room_id,"pos":plain(s.player.pos),"mass":s.ledger.body_count()}
	milestones.append(record)
	print("RUN ",message," @ ",s.room_id," ",s.player.pos," body ",s.ledger.body_count()," tick ",frames)
func fail(reason:String)->bool:
	hard_stop=true
	var state: Dictionary=s.view_state()
	var report: Dictionary={"reason":reason,"stage":_phase,"frame":frames,"room":s.room_id,"pos":s.player.pos,
		"mass":s.ledger.body_count(),"heat":s.ledger.heat,"velocity":s.player.vel,"options":state.options,"actors":state.actors,"plates":state.plates,
		"flags":s.flags.duplicate(true),"last_reason":s.ledger.last_reason,"recent_events":_recent.slice(maxi(0,_recent.size()-35))}
	failures.append(plain(report))
	printerr("BLOCKED ",reason," at ",s.room_id," ",s.player.pos," #",frames," mass ",s.ledger.body_count()," ",s.ledger.last_reason)
	return false
func tick(c:Dictionary={}) -> bool:
	if hard_stop:return false
	if frames>=limit:return fail("runner frame budget exhausted")
	# Controls passed through precisely as an ordinary physics command. The held jump
	# derives from an edge exactly once; callers cannot issue a repeated fake edge.
	var hold:bool=bool(c.get("jump_held",false))
	c.jump_pressed=hold and not previous_jump
	previous_jump=hold
	var hold_attack:bool=bool(c.get("attack_held",c.get("attack_pressed",false)))
	if hold_attack and not attack_hold:c.attack_pressed=true
	elif attack_hold:c.attack_pressed=false
	attack_hold=hold_attack
	c.attack_held=hold_attack
	var log:Dictionary=plain(c)
	if inputs.size()>0 and inputs.back().get("cmd",{})==log and not inputs.back().get("save_resume",false):inputs.back().ticks+=1
	else:inputs.append({"ticks":1,"cmd":log})
	frames+=1
	s.tick(c)
	for event in s.drain():
		var kind:String=String(event.get("kind",""))
		_counts[kind]=int(_counts.get(kind,0))+1
		var copy:Dictionary=plain(event);copy["frame"]=frames;copy["room"]=s.room_id
		_recent.push_back(copy)
		if _recent.size()>160:_recent.pop_front()
		if kind in ["room_entered","boss_phase","boss_defeated","joint_opened","partial_joint","ability","ending","credits","signature","died","flame_transferred","welded","cut","conducted","return_blocked"]:
			trace.append(copy)
			if kind not in ["return_blocked"]:print("EV ",kind," ",copy.get("target",copy.get("id",""))," ",s.room_id," t=",frames)
		if kind=="died":
			deaths+=1
			# One retry is valid play; return to route planner only at the same room.
			if verbose:print("DEATH ",s.room_id," ",s.player.pos)
		if kind=="signature" and gifted.is_empty():gifted=String(event.id)
		if verbose and kind=="notice":print("Notice ",event.text)
	if not s.save_error.is_empty():return fail("save failed: "+s.save_error)
	if not s.player.pos.is_finite() or not s.player.vel.is_finite():return fail("non-finite player state")
	if s.ledger.body_count()<1:return fail("invalid live body mass")
	return not hard_stop
func wait_ticks(n:int, command:Dictionary={}) -> bool:
	for i in range(n):
		if not tick(command.duplicate()):return false
	return true
func move_copy(p:GlazierPlayer)->Array:
	var a:Array=[]
	for k:String in MOVE_STATE:a.append(p.get(k))
	return a
func move_restore(p:GlazierPlayer,a:Array)->void:
	for i in range(MOVE_STATE.size()):p.set(MOVE_STATE[i],a[i])
func nav_input(code:int,last:int,j:int)->Dictionary:
	# Codes: no jump 0..2; held jump 3..5; intentional drop 6..8; dash 9..11.
	var movement:float=float((code%3+1)%3-1)
	var holding:bool=code>=3 and code<=5
	return {"move":movement,"jump_pressed":holding and (last<3 or last>5) and j==0,
		"jump_held":holding,"drop":code>=6 and code<9,
		"dash_pressed":code>=9 and j==0}
func nav_cost(a:Array,t:Vector2,last:int,r:float)->float:
	var x:Vector2=a[0];var vel:Vector2=a[1];var d:=t-x
	if x.y< -.97 and floor_at(x.x)<-3.0:return INF
	if x.y< -2.05 or x.x<.19 or x.x>float(s.room_data.size[0])-.19:return INF
	var vert_weight:float=lerpf(1.40,.25,smoothstep(.7,4.0,absf(d.x)))
	return absf(d.x)+absf(d.y)*vert_weight+.11*maxf(0.,-x.y)+.018*absf(vel.y)+(.055 if not a[3] else 0)+.00003*last
func key(a:Array,last:int)->String:
	var at:Vector2=a[0];var v:Vector2=a[1]
	return "%d,%d,%d,%d,%d,%d,%d" % [roundi(at.x*10),roundi(at.y*13),roundi(v.x*2),roundi(v.y*3),int(a[3]),int(int(a[9])>0),last]
func arrived(at:Vector2,t:Vector2,r:float)->bool:
	return absf(at.x-t.x)<r and absf(at.y-t.y)<maxf(.32,r*.75)
func plan(target:Vector2,radius:float)->Array:
	var p:GlazierPlayer=Move.new()
	var solids:Array[Rect2]=s.chamber.solids().duplicate()
	var one:Array[Rect2]=s.chamber.one_ways().duplicate()
	one.append_array(s.ledger.support_rects(s.room_id))
	for m:Dictionary in s.chamber.moving_platforms():one.append(m.rect)
	var first:Array=move_copy(s.player)
	var beam:Array=[{"a":first,"path":[],"last":3 if previous_jump else 0,"cost":nav_cost(first,target,0,radius)}]
	var options:Array=[]
	for _k:int in range(25):
		var next:Array=[]
		var seen:Dictionary={}
		for candidate:Dictionary in beam:
			var last:int=candidate.last
			for code:int in range(12):
				if code>=6 and code<9 and (not candidate.a[3] or (candidate.a[0] as Vector2).y<=target.y+.20):continue
				move_restore(p,candidate.a)
				var completed:bool=false
				for j in range(SLICE):
					p.step(nav_input(code,last,j),solids,one,s.ledger.body_count(),s.ledger.abilities)
					if arrived(p.pos,target,radius) and p.grounded:
						completed=true
						break
				var path:Array=candidate.path.duplicate();path.append(code)
				if completed:return path
				var a:Array=move_copy(p)
				var cost:float=nav_cost(a,target,code,radius)
				if is_inf(cost):continue
				if seen.has(key(a,code)):continue
				seen[key(a,code)]=true
				next.append({"a":a,"path":path,"last":code,"cost":cost})
		if next.is_empty():break
		next.sort_custom(func(a,b):return float(a.cost)<float(b.cost))
		beam=next.slice(0,mini(BEAM,next.size()))
		if options.is_empty() or float(options[0].cost)>float(beam[0].cost):options=beam
	return options[0].path if not options.is_empty() else []
func floor_at(x:float,prefer:float=999.) -> float:
	var top:float=-10
	for r:Rect2 in s.chamber.solids():
		if x>=r.position.x-.01 and x<=r.end.x+.01 and r.end.y<=prefer+.01:top=maxf(top,r.end.y)
	return top
func navigation_target(target:Vector2)->Vector2:
	var where:Vector2=s.player.pos
	var spans:Array=Array(s.chamber.solids())
	spans.sort_custom(func(a,b):return a.position.x<b.position.x)
	var moving:float=signf(target.x-where.x)
	if moving==0:return target
	for i:int in range(spans.size()-1):
		var a:Rect2=spans[i];var b:Rect2=spans[i+1]
		var lo:float=a.end.x;var hi:float=b.position.x
		if hi-lo<.15:continue
		var elevated_bridge:bool=false
		for shelf:Rect2 in s.chamber.one_ways():
			if shelf.position.x<=lo+.10 and shelf.end.x>=hi-.10 and where.y>=shelf.end.y-.22 and where.x>=shelf.position.x-.27 and where.x<=shelf.end.x+.27:
				elevated_bridge=true;break
		if elevated_bridge:continue
		if moving>0 and where.x<hi+.20 and target.x>hi+.22:
			if where.x<lo-.8 or (where.x<lo-.15 and where.y<a.end.y+1.50 and not s.player.grounded and where.x<lo-.42):return Vector2(lo-.48,a.end.y)
			return Vector2(hi+.58,b.end.y)
		if moving<0 and where.x>lo-.20 and target.x<lo-.22:
			if where.x>hi+.8 or (where.x>hi+.15 and where.y<b.end.y+1.50 and not s.player.grounded and where.x>hi+.42):return Vector2(hi+.48,b.end.y)
			return Vector2(lo-.58,a.end.y)
	return target
func gap_ahead(target:Vector2)->Dictionary:
	var where:Vector2=s.player.pos
	var spans:Array=Array(s.chamber.solids())
	spans.sort_custom(func(a,b):return a.position.x<b.position.x)
	var moving:float=signf(target.x-where.x)
	if moving==0:return {}
	for i:int in range(spans.size()-1):
		var a:Rect2=spans[i];var b:Rect2=spans[i+1]
		var lo:float=a.end.x;var hi:float=b.position.x
		if hi-lo<.15:continue
		var elevated_bridge:bool=false
		for shelf:Rect2 in s.chamber.one_ways():
			if shelf.position.x<=lo+.10 and shelf.end.x>=hi-.10 and where.y>=shelf.end.y-.22 and where.x>=shelf.position.x-.27 and where.x<=shelf.end.x+.27:
				elevated_bridge=true;break
		if elevated_bridge:continue
		if moving>0 and where.x>=lo-.80 and where.x<=lo+.03 and target.x>hi+.22:
			return {"direction":1.0,"land":hi+.57,"ground":b.end.y}
		if moving<0 and where.x<=hi+.80 and where.x>=hi-.03 and target.x<lo-.22:
			return {"direction":-1.0,"land":lo-.57,"ground":a.end.y}
	return {}
func steer(target:Vector2, r:float, combat:bool=true, max_ticks:int=1900)->bool:
	if hard_stop:return false
	var start_room:String=s.room_id
	var initial_deaths:int=deaths
	var last_distance:float=INF
	var stall:int=0
	var plan_path:Array=[]
	var used:int=0
	var last_plan:int=-999
	var planned_point:Vector2=Vector2.INF
	var crossing:Dictionary={}
	for i:int in range(max_ticks):
		if arrived(s.player.pos,target,r):return true
		if s.room_id!=start_room or deaths!=initial_deaths:return false
		if not crossing.is_empty():
			var d:float=crossing.direction;var land:float=crossing.land
			if (s.player.pos.x-land)*d>=-.16 and s.player.grounded:
				crossing={};plan_path=[];used=0;last_plan=-999;stall=0;last_distance=INF
			else:
				var mv:float=d if (s.player.pos.x-land)*d<.14 else 0
				var holding:bool=true
				if s.player.grounded and previous_jump:holding=false
				if not tick({"move":mv,"aim":Vector2(d,0),"jump_held":holding}):return false
				continue
		if s.player.grounded:
			crossing=gap_ahead(target)
			if not crossing.is_empty():
				if not tick({"move":crossing.direction if not previous_jump else 0.0,"jump_held":not previous_jump,"aim":Vector2(crossing.direction,0)}):return false
				continue
		var distance:=s.player.pos.distance_to(target)
		if distance<last_distance-.07:stall=0;last_distance=distance
		else:stall+=1
		var local_target:Vector2=navigation_target(target)
		var horizontal:float=local_target.x-s.player.pos.x
		var aim:=Vector2(signf(horizontal),0)
		var dy:float=local_target.y-s.player.pos.y
		var move:float=signf(horizontal) if absf(horizontal)>r*.53 else 0.0
		var walk:Vector2=s.player.pos+Vector2(move*.45,0)
		var next_ground:float=floor_at(walk.x,s.player.pos.y+1.50)
		var ahead_ground:float=floor_at(s.player.pos.x+move*.9,s.player.pos.y+1.5)
		var danger:bool=local_target!=target or floor_at(s.player.pos.x)<-3.0
		var need_jump:bool=(absf(move)>.1 and (next_ground>s.player.pos.y+.075 or ahead_ground<vmin(s.player.pos.y-.96, target.y-.45))) or (absf(horizontal)<3.0 and dy>r*.62)
		var hold:bool=(previous_jump and not s.player.grounded and s.player.vel.y>0.0) or (s.player.grounded and need_jump and not previous_jump)
		var drop:bool=(dy< -maxf(.45,r*.8) and absf(horizontal)<1.9 and not hold)
		var c:Dictionary={"move":move,"aim":aim,"jump_held":hold,"drop":drop}
		# If simple locomotion stalls, search the actual controller for a bounded
		# sequence, then replay it through session tick. The clone is never published.
		if stall>28 or danger or not plan_path.is_empty():
			if plan_path.is_empty() or planned_point!=local_target or i-last_plan>=64:
				plan_path=plan(local_target,r if local_target==target else .19);used=0;last_plan=i;planned_point=local_target
				if verbose and not plan_path.is_empty():print("planner from ",s.player.pos," to ",target," path ",plan_path)
			if not plan_path.is_empty():
				var code:int=int(plan_path.front())
				var nav:Dictionary=nav_input(code,0,used)
				c.move=nav.move;c.jump_held=nav.jump_held;c.drop=nav.drop;c.dash_pressed=nav.dash_pressed
				used+=1
				if used>=SLICE:plan_path.pop_front();used=0
			if stall>600:return false
		if combat and not danger and plan_path.is_empty():harass(c,false)
		if not tick(c):return false
	return false
func vmin(a:float,b:float)->float:return minf(a,b)
func harass(c:Dictionary,boss_only:bool)->void:
	var actor:Dictionary={};var best:float=INF
	var center:Vector2=s.player.pos+Vector2(0,.8)
	for a:Dictionary in s.chamber.view().actors:
		if boss_only and not a.boss:continue
		var dt:float=center.distance_to(a.rect.get_center())
		if dt<best:best=dt;actor=a
	if actor.is_empty():return
	var delta:Vector2=actor.rect.get_center()-center
	# Predict the projectile's modest gravity for targets farther than two metres.
	var flight:float=absf(delta.x)/24.0
	var direction:Vector2=(delta+Vector2(0,2.0*flight*flight)).normalized()
	if best<8.0:
		c.aim=direction
		if s.player.attack=="idle" and best<2.6:c.attack_held=true
		elif s.ledger.abilities.get("draw",false) and best<3.1 and s.player.attack in ["short","charge","extended"]:c.attack_held=true
		if boss_only and best<6.0 and s.ledger.body_count()>3 and s.ledger.abilities.get("return_cut",false):
			var active_pane:bool=false
			for p:Dictionary in s.ledger.view(s.room_id):
				if p.kind in ["flight","return","carried"] and p.get("claim")=="player":active_pane=true;break
			if not active_pane and frames%23==0 and actor.pose in ["attack","recover"]:c.shot_pressed=true
		if frames%23==1:c.recall_pressed=true
		if actor.pose=="attack" and best<2.35 and s.player.grounded and not previous_jump:
			c.jump_held=true
		if previous_jump and not s.player.grounded and s.player.vel.y>0.0:c.jump_held=true
func fight()->bool:
	var boss:String=str(s.room_data.boss)
	if boss=="<null>" or boss=="":return true
	if s.flags.get(boss,false):return true
	_phase="boss:"+boss
	note("engage "+boss)
	if s.ledger.body_count()<=5 and not refill():return false
	_phase="boss:"+boss
	var start_deaths:int=deaths
	var room:String=s.room_id
	var old_hp:float=INF
	var hunger:int=0
	for i in range(4300):
		if s.flags.get(boss,false):
			note("defeated "+boss)
			if not refill():return false
			_phase="boss:"+boss;note("recovered accessible glass after encounter")
			return true
		if deaths-start_deaths>4 or s.room_id!=room:return fail("boss retry exhausted "+boss)
		var enemies:Array=s.chamber.view().actors
		var target:Dictionary={}
		var d:float=INF
		for a:Dictionary in enemies:
			if not a.boss:continue
			var distance:float=a.pos.distance_to(s.player.pos)
			if distance<d:d=distance;target=a
		if target.is_empty():return fail("boss gone without flag "+boss)
		if target.hp<old_hp-.02:old_hp=target.hp;hunger=0
		else:hunger+=1
		var delta:Vector2=target.rect.get_center()-(s.player.pos+Vector2(0,.8))
		var toward:float=signf(delta.x)
		var safe_dist:float=1.52
		if target.pose in ["idle","walk","tell","attack"]:safe_dist=3.12 if boss!="restorer" else 3.02
		if target.pose=="recover" and s.ledger.abilities.get("draw",false) and s.ledger.body_count()>2:safe_dist=2.12
		var move:float=toward if absf(delta.x)>safe_dist+.22 else (-toward if absf(delta.x)<safe_dist-.24 else 0.0)
		if target.pose=="attack":move=-toward if absf(delta.x)<3.05 else 0.0
		if target.pose=="tell" and target.progress>.57 and absf(delta.x)<2.9 and s.player.dash_cooldown==0:
			move=-toward
		# Leave corners by crossing the body during visible recovery.
		if (s.player.pos.x<1.10 and move<0) or (s.player.pos.x>float(s.room_data.size[0])-1.1 and move>0):move=toward
		var cmd:Dictionary={"move":move,"aim":delta.normalized(),"jump_held":previous_jump and not s.player.grounded and s.player.vel.y>0}
		if (floor_at(s.player.pos.x+move*.44,s.player.pos.y+1.4)>s.player.pos.y+.06 or (target.pose=="attack" and absf(delta.x)<3.0)) and s.player.grounded and not previous_jump:cmd.jump_held=true
		harass(cmd,true)
		if target.pose in ["idle","walk","tell"] and s.player.attack=="idle":cmd.attack_held=false;cmd.erase("attack_pressed")
		if target.pose=="tell" and target.progress>.69 and absf(delta.x)<2.65 and s.player.dash_cooldown==0 and move==-toward:cmd.dash_pressed=true
		# Heat embedded glass when visible, especially the restoration frame.
		if s.ledger.abilities.get("conduct",false) and s.ledger.heat>=25 and frames%15==0:
			for glass:Dictionary in s.ledger.view(s.room_id):
				if glass.kind=="carried" and glass.get("carrier")==target.id and s.player.pos.distance_to(V(glass.xy))<6:
					cmd.heat_pressed=true;cmd.aim=aim_at(V(glass.xy),.65);break
		if frames%18==0:cmd.recall_pressed=true
		if not tick(cmd):return false
		if hunger>1250:return fail("boss stopped taking damage: "+boss)
	return fail("boss encounter timed out "+boss)
func close_to(at:Vector2,radius:float=.50)->bool:
	return steer(at,radius,true)
func interact_named(key:String)->bool:
	for z:int in range(10):
		var opt:Dictionary={}
		var current:Array=s.interaction_options()
		for i:Dictionary in current:
			if String(i.get("id",""))==key:opt=i;break
		if opt.is_empty():return false
		var p:Vector2=V(opt.position)
		if current.is_empty():return false
		var near:Dictionary=current.front()
		if String(near.get("id",""))==key:return tick({"interact_pressed":true})
		# A dropped pane can quite legitimately be the closer interaction. Use
		# ordinary F if there is an empty slot, or shift feet toward the door.
		if near.kind=="plate" and s.ledger.body_count()<8:
			var before:int=s.ledger.body_count()
			if not tick({"interact_pressed":true}):return false
			if not tick():return false
			if s.ledger.body_count()>before:continue
		var at:=s.player.pos
		var direction:float=signf(p.x-at.x)
		if absf(p.x-at.x)>.04:
			if not tick({"move":direction}):return false
		elif p.y-at.y>.04 and s.player.grounded:
			if not tick({"jump_held":not previous_jump}):return false
		else:
			if not steer(p,.08,false,500):return false
		# Let the final quarter-body movement settle while updating all clocks.
		for j in range(3):
			if not tick():return false
	return false
func grant(key:String)->bool:
	if s.flags.get(key,false):return true
	_phase="grant:"+key
	for g:Dictionary in s.room_data.grants:
		if String(g.flag)!=key:continue
		if not close_to(V(g.at),.37):return fail("could not reach grant "+key)
		if not interact_named(String(g.id)):return fail("grant not selectable "+key)
		if not s.flags.get(key,false):return fail("grant did not commit "+key)
		note("learned "+key)
		return true
	return fail("missing room grant "+key)
func aim_at(at:Vector2,offset:float=.80)->Vector2:
	return (at-s.player.pos-Vector2(0,offset)).normalized()
func get_pose(x:float,prefer:float)->Vector2:
	x=clampf(x,.55,float(s.room_data.size[0])-.55)
	var ground:=floor_at(x,prefer)
	if ground<-3:
		for dx:float in [.65,-.65,1.3,-1.3,1.95,-1.95]:
			var test:=floor_at(x+dx,prefer)
			if test>-3:return Vector2(x+dx,test)
	return Vector2(x,ground)
func find_pane(at:Vector2,radius:float=1.0,types:Array=["lodged","loose","support"])->Dictionary:
	var best:Dictionary={};var d:float=radius
	for p:Dictionary in s.ledger.view(s.room_id):
		if not p.kind in types or p.get("claim","")!="player":continue
		if V(p.xy).distance_to(at)<d:best=p;d=V(p.xy).distance_to(at)
	return best
func replen():
	# An ordinary recall can recover airborne or lodged local glass, not a weld.
	if s.ledger.body_count()<=2 and s.ledger.abilities.get("return_cut",false):
		tick({"recall_pressed":true})
		wait_ticks(32)
func get_distance(at:Vector2,side:float,distance:float=2.3)->bool:
	if at.y>=floor_at(at.x)+.74:
		for shelf:Rect2 in s.chamber.one_ways():
			if shelf.position.x<=at.x+.16 and shelf.end.x>=at.x-.16 and absf(shelf.end.y-at.y)<.22:
				var x:float=clampf(at.x+side*distance,shelf.position.x+.29,shelf.end.x-.29)
				if absf(x-at.x)>.62:
					if steer(Vector2(x,shelf.end.y),.16,true,1200):return true
	return steer(get_pose(at.x+side*distance,at.y+.8),.22,true,1600)
func enough_heat()->bool:
	for z:int in range(610):
		if s.ledger.heat>=25:return true
		if not tick():return false
	return false
func fire_at(p:Vector2)->bool:
	var origin:=s.player.pos+Vector2(0,.8)
	var d:=p-origin;var time:=d.length()/24.0
	if not tick({"aim":(d+Vector2(0,2.0*time*time)).normalized(),"shot_pressed":true}):return false
	return wait_ticks(clampi(ceili(time*60)+14,16,70))
func pull(point:Vector2,id:String,flag:bool)->bool:
	for side:float in [-1,1,-1,1]:
		if flag and s.flags.get(id,false):return true
		if hard_stop:return false
		if not get_distance(point,side,2.7):continue
		if not wait_ticks(15):return false
		if s.ledger.body_count()<2:replen()
		var dir:=aim_at(point,s.player.height*.62)
		for j:int in range(31):
			if s.flags.get(id,false):break
			if not tick({"aim":dir,"attack_held":true}):return false
		if not wait_ticks(25):return false
		if flag and s.flags.get(id,false):return true
	return s.flags.get(id,false)
func cut(point:Vector2,id:String)->bool:
	var width:float=float(s.room_data.size[0])
	for j in range(5):
		if hard_stop:return false
		if s.flags.get(id,false):return true
		var side:float=-1 if point.x>width*.5 else 1
		var x:float=clampf(point.x-side*(.65+.20*j),.40,width-.38)
		var floor:float=floor_at(x)
		var target:=Vector2(x,maxf(floor+.13,point.y-.08))
		if not get_distance(point,side,2.7+.3*j):continue
		if not wait_ticks(14):return false
		replen()
		if not fire_at(target):return false
		if not tick({"recall_pressed":true}):return false
		if not wait_ticks(43):return false
	return s.flags.get(id,false)
func seam(verb:String,point:Vector2,id:String,target_flag:bool=true)->bool:
	var original_room:=s.room_id
	for n:int in range(5):
		if hard_stop:return false
		if target_flag and s.flags.get(id,false):return true
		if not target_flag and not s.ending.is_empty():return true
		var side:float=(-1 if point.x>float(s.room_data.size[0])*.5 else 1) if n%2==0 else (1 if point.x>float(s.room_data.size[0])*.5 else -1)
		if not get_distance(point,side,1.90+float(n%3)*.28):
			if s.room_id!=original_room:return false
			continue
		if not wait_ticks(16):return false
		if original_room!=s.room_id:return false
		if verb=="conduct":
			if not enough_heat():return false
			if not tick({"heat_pressed":true,"aim":aim_at(point,.65)}):return false
			if s.flags.get(id,false):return true
		replen()
		var p:Dictionary=find_pane(point,.92)
		if p.is_empty():
			if s.ledger.body_count()<2:continue
			if not fire_at(point+Vector2(0,.07)):return false
			p=find_pane(point,.94)
		if p.is_empty():
			tick({"recall_pressed":true});wait_ticks(32);continue
		if verb=="weld" or verb=="weld_draw":
			if not enough_heat():return false
			if not tick({"heat_pressed":true,"aim":aim_at(point,.75)}):return false
			if target_flag and s.flags.get(id,false):return true
			if not target_flag and not s.ending.is_empty():return true
			if verb=="weld_draw" and find_pane(point,.3,["support"]).size()>0:return pull(point,id,true)
		if verb=="transfer":
			if not enough_heat():return false
			if not tick({"heat_pressed":true,"aim":aim_at(V(p.xy),.65)}):return false
			p=find_pane(point,.96)
			if p.is_empty():continue
			if not enough_heat():return false
			if not tick():return false
			if not tick({"heat_pressed":true,"aim":aim_at(V(p.xy),.65)}):return false
			p=find_pane(point,1.1)
			if p.is_empty():continue
			if not tick({"transfer_pressed":true,"aim":aim_at(V(p.xy),.70)}):return false
			if not wait_ticks(15):return false
			if not tick({"recall_pressed":true}):return false
			if not wait_ticks(30):return false
			if target_flag and s.flags.get(id,false):return true
			if not target_flag and not s.ending.is_empty():return true
		if verb=="conduct":
			if not enough_heat():return false
			if not tick({"heat_pressed":true,"aim":aim_at(V(p.xy),.65)}):return false
			if s.flags.get(id,false):return true
	return s.flags.get(id,false) if target_flag else not s.ending.is_empty()
func choice(verb:String,point:Vector2,id:String,target_flag:bool=true)->bool:
	_phase="joint:"+id
	note("use "+verb)
	var ok:=false
	match verb:
		"return_cut":ok=cut(point,id)
		"draw":ok=pull(point,id,target_flag)
		"weld","weld_draw","conduct","transfer":ok=seam(verb,point,id,target_flag)
	if not ok:return fail("could not perform "+verb+" at "+id)
	note("committed "+verb)
	return true
func go(dst:String)->bool:
	if hard_stop:return false
	_phase="transition:"+dst
	var link:Dictionary={}
	for l:Dictionary in world.links:
		if (String(l.a)==s.room_id and String(l.b)==dst) or (String(l.b)==s.room_id and String(l.a)==dst):
			link=l;break
	if link.is_empty():return fail("unknown adjacent room "+dst)
	var source:String=s.room_id
	if link.has("challenge") and link.a==source and not s.flags.get(link.challenge.flag,false):
		if s.ledger.body_count()<=2 and not refill():return false
		var feature:Dictionary={}
		for p:Dictionary in s.room_data.features:
			if p.id==link.challenge.flag:feature=p;break
		if feature.is_empty():return fail("missing challenge feature "+str(link.id))
		if not choice(String(feature.action),V(feature.at),String(feature.id)):return false
	_phase="enter:"+dst
	var at:=V(link.atA if link.a==source else link.atB)
	for _attempt in range(3):
		if hard_stop:return false
		var before:=deaths
		if not close_to(at,.32):
			if deaths>before and s.room_id==source:continue
			return fail("could not reach door "+str(link.id))
		if not interact_named(String(link.id)):return fail("door not selectable "+str(link.id))
		if s.room_id==dst:note("entered "+dst);route.append(dst);return true
	return fail("door remained locked "+str(link.id))
func itinerary(prefix:String,parts:Array)->bool:
	for bit:Variant in parts:
		if hard_stop:return false
		if bit is Array:
			match bit[0]:
				"grant":
					if not grant(str(bit[1])):return false
				"boss":
					if not fight():return false
				"gift":
					if not gift(false):return false
				"late":
					if not gift(true):return false
				"reload":
					if not do_reload():return false
				"ending":
					if not finish_story():return false
				"refill":
					if not refill():return false
			continue
		var name:=String(bit)
		var dst:=name if name.contains(".") else prefix+"."+name
		if s.room_id==dst:continue
		if not go(dst):return false
	return true
func gift(late:bool)->bool:
	if not late and no_gift:
		note("leave Ruta her own means of repair; no glass offered")
		return true
	_phase="late_gift" if late else "early_gift"
	var kind:="gift_view" if late else "gift_fixture"
	for f:Dictionary in s.room_data.features:
		if f.kind!=kind:continue
		if not close_to(V(f.at),.34):return fail("failed to approach the gift fixture")
		if not interact_named(String(f.id)):return fail("gift fixture first interaction not selectable")
		if late:
			if s.ledger.fixture_plate("ruta.bellows")!=gifted:return fail("earlier gift lost origin")
			if no_gift:
				if not gifted.is_empty():return fail("gift forged on no-gift route")
				var heard:bool=false
				for e:Dictionary in _recent:
					if int(e.frame)>=frames-1 and e.get("kind")=="notice" and String(e.get("text",""))==String(f.before):heard=true
				if not heard:return fail("no-gift dialogue did not describe Ruta's independent repair")
				note("late no-gift alternate line: "+String(f.before))
			else:note("late gift still has exact id "+gifted)
			return true
		if not tick():return false
		if not interact_named(String(f.id)):return fail("gift confirmation not selectable")
		if gifted.is_empty() or s.ledger.first_gift!=gifted:return fail("initial gift not persisted")
		note("first gift "+gifted)
		return true
	return fail("gift feature missing")
func refill()->bool:
	_phase="restore provision"
	if s.ledger.body_count()>=6:return true
	var origin:String=s.room_id
	var before:int=deaths
	for attempt in range(9):
		if s.ledger.body_count()>=6:return true
		if s.ledger.abilities.get("return_cut",false):
			if not tick({"recall_pressed":true}):return false
			if not wait_ticks(30):return false
		var stock:Array=[]
		for p:Dictionary in s.ledger.view(s.room_id):
			if p.kind not in ["loose","collector","stock","lodged"] or (p.get("claim","")=="world" and not p.get("auto_pickup",false)):continue
			if int(p.get("ready",0))>s.ledger.tick+120:continue
			stock.append(p)
		stock.sort_custom(func(a,b):return s.player.pos.distance_to(V(a.xy))<s.player.pos.distance_to(V(b.xy)))
		if stock.is_empty():return true
		var found:bool=false
		var mass:int=s.ledger.body_count()
		for p:Dictionary in stock:
			var at:=V(p.xy)
			var ground:=floor_at(at.x,at.y+.4)
			for shelf:Rect2 in s.chamber.one_ways():
				if at.x>=shelf.position.x and at.x<=shelf.end.x and shelf.end.y<=at.y+.3:ground=maxf(ground,shelf.end.y)
			if ground<-3:continue
			var home:=Vector2(at.x,ground)
			if not steer(home,.34,true,480):
				if s.room_id!=origin or deaths>before:return false
				continue
			if not wait_ticks(8):return false
			# Wait for automatic collection or explicitly invoke F if crystal is
			# lodged, without interacting with a nearby room exit/fixture.
			if s.ledger.body_count()<=mass:
				var options:=s.interaction_options()
				if not options.is_empty() and options.front().kind=="plate" and String(options.front().id)==String(p.id):
					if not tick({"interact_pressed":true}):return false
			if s.ledger.body_count()>mass:found=true;break
		if not found:return true
	return not hard_stop
func same(a:Variant,b:Variant)->bool:
	if (a is float or a is int) and (b is float or b is int):return absf(float(a)-float(b))<.00001
	if a is Dictionary and b is Dictionary:
		if a.size()!=b.size():return false
		for k in a:
			if not b.has(k) or not same(a[k],b[k]):return false
		return true
	if a is Array and b is Array:
		if a.size()!=b.size():return false
		for i in range(a.size()):
			if not same(a[i],b[i]):return false
		return true
	return a==b
func do_reload()->bool:
	_phase="save/resume"
	if not s.save():return fail("ordinary save rejected")
	var before:Dictionary=s.snapshot()
	var next:GlazierSession=Session.new()
	next.setup(world,savedir+"/campaign.save")
	var bundle:=next.load_available()
	if bundle.get("status","") not in ["ok","recovered"] or not next.resume(bundle):
		return fail("real persisted save unable to resume")
	if String(next.room_id)!=s.room_id or next.ledger.first_gift!=s.ledger.first_gift or next.flags!=s.flags:
		return fail("save/resume changed gift or progression")
	if not same(next.ledger.snapshot().plates,before.ledger.plates):
		for id in before.ledger.plates:
			if not same(next.ledger.snapshot().plates.get(id,{}),before.ledger.plates[id]):
				return fail("save/resume changed "+str(id)+" : "+str(before.ledger.plates[id])+" -> "+str(next.ledger.snapshot().plates.get(id,{})))
		return fail("save/resume changed number of physical identities")
	s.store.snapshot_validator=Callable() # release old weak callback before discarding this test session
	s=next;inputs.append({"ticks":0,"save_resume":true});note("saved and loaded generation "+str(bundle.generation))
	# New scene loses held edges, as the normal input focus restart would.
	previous_jump=false;attack_hold=false
	return true
func finish_story()->bool:
	_phase="ending:"+ending_variant
	for f:Dictionary in s.room_data.features:
		if f.kind=="ending_socket" and f.variant==ending_variant:
			return choice(String(f.action),V(f.at),String(f.id),false)
	return fail("missing ending socket")
func run():
	s=Session.new();s.setup(world,savedir+"/campaign.save");s.new_game()
	route.append(s.room_id)
	_phase="from fresh start";note("new game")
	if not itinerary("court",["bench",["gift"],"hopper","ribbon","cutting",["grant","return_cut"],"balance","weighbridge",["boss"],"fork"]):return
	var garden_route:Array=["vestibule","nursery",["grant","weld"],"seam","iris","graft","pruning",["boss"]]
	var tide_route:Array=["sluice","line",["grant","draw"],"trough","skims","anchor","lockhouse",["boss"]]
	if branch=="garden":
		if not itinerary("garden",garden_route):return
		if not itinerary("garden",["graft","iris","seam","nursery","vestibule","court.fork"]):return
		if not itinerary("tide",tide_route):return
	else:
		if not itinerary("tide",tide_route):return
		if not itinerary("tide",["anchor","skims","trough","line","sluice","court.fork"]):return
		if not itinerary("garden",garden_route):return
	if save_reload and not do_reload():return
	if not itinerary("choir",["narthex","lung",["grant","conduct"]]):return
	if secret:
		if not itinerary("choir",["loft","dust","repair",["boss"],"dust","loft","vestry","bell",["boss"],"hatch"]):return
	else:
		if not itinerary("choir",["under","stops","bell",["boss"],"hatch"]):return
	if not itinerary("white",["ash","wick",["grant","transfer"],"tongs","return","court.bellows",["grant","bellows_open"],["late"],"court.hearth",["grant","homecoming"]]):return
	# Return via the actual opened late shortcut, not a scene change / reset.
	if not itinerary("white",["court.bellows","return","tongs","mark","die",["boss"],["ending"],"veranda",["grant","credits"]]):return
	note("completed "+ending_variant+" after "+branch+" first")
	if not go("court.hearth"):return
	# Postcredits is ordinary motion back to the original hearth, then F checkpoint.
	_phase="postcredits"
	if not close_to(V(s.room_data.checkpoint),.16):fail("postcredits original checkpoint unreachable");return
	if not tick({"interact_pressed":true}):return
	visited_postcredits=s.room_id==world.start and s.safe.room==world.start and s.flags.get("credits",false)
	if not visited_postcredits:fail("postcredits checkpoint was not saved");return
	note("postcredits original hearth checkpoint reached by door and feet")
func replay(path:String)->void:
	var expected:Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
	if expected is not Dictionary or not expected.has("inputs") or expected.get("status","")!="pass":
		printerr("replay trace is missing or not a complete passing run")
		hard_stop=true;failures.append({"reason":"missing passing trace"});return
	branch=String(expected.branch);ending_variant=String(expected.ending);no_gift=bool(expected.get("no_gift",false));secret=bool(expected.get("secret",false))
	s=Session.new();s.setup(world,savedir+"/campaign.save");s.new_game()
	_phase="independent replay";note("new game replay")
	for group:Dictionary in expected.inputs:
		if group.get("save_resume",false):
			if not do_reload():return
			continue
		var c:Dictionary=group.cmd.duplicate()
		if c.has("aim"):c.aim=V(c.aim)
		for _z in range(int(group.ticks)):
			if not tick(c.duplicate()):return
	if s.room_id!=expected.room or s.ending!=expected.ending or s.flags!=expected.flags or gifted!=expected.gift_id or deaths!=int(expected.deaths):
		fail("independent input replay did not yield matching progression, gift, ending, room or deaths");return
	if frames!=int(expected.frames):fail("replay frame count changed");return
	visited_postcredits=s.room_id==world.start and s.safe.room==world.start and s.flags.get("credits",false)
	note("independent exact frame-input replay completed")
func report()->void:
	var completed:bool=failures.is_empty() and bool(s.flags.get("credits",false)) and visited_postcredits
	var result:Dictionary={"status":"pass" if completed else "blocked","no_gift":no_gift,"secret":secret,"postcredits":visited_postcredits,"branch":branch,"ending":s.ending,"frames":frames,"deaths":deaths,
		"room":s.room_id,"flags":s.flags.duplicate(true),"gift_id":gifted,"counts":_counts,"route":route,"milestones":milestones,"events":trace,"failures":failures,"inputs":inputs}
	if not evidence.is_empty():
		var f:=FileAccess.open(evidence,FileAccess.WRITE)
		if f!=null:f.store_string(JSON.stringify(result))
		else:printerr("unable to write campaign report")
	print("CAMPAIGN ",JSON.stringify({"status":result.status,"room":result.room,"frames":frames,"deaths":deaths,"flags":s.flags,"gift_id":gifted,"counts":_counts}))
	# Release the standalone test session before the release template tears down its script cache.
	s.store.snapshot_validator=Callable()
	s=null
	quit(0 if completed else 1)
func _initialize()->void:
	for item:String in OS.get_cmdline_user_args():
		if item.begins_with("--branch="):branch=item.trim_prefix("--branch=")
		if item.begins_with("--ending="):ending_variant=item.trim_prefix("--ending=")
		if item.begins_with("--report="):evidence=item.trim_prefix("--report=")
		if item.begins_with("--replay="):replay_path=item.trim_prefix("--replay=")
		if item.begins_with("--save-dir="):savedir=item.trim_prefix("--save-dir=")
		if item=="--verbose":verbose=true
		if item=="--continuous":save_reload=false
		if item=="--no-gift":no_gift=true
		if item=="--secret":secret=true
	if savedir.is_empty():savedir="/tmp/glazier-campaign-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()]
	if DirAccess.make_dir_recursive_absolute(savedir)!=OK:quit(2);return
	# Unique output per invocation; never overwrite actual player saves.
	if FileAccess.file_exists(savedir+"/campaign.save"):printerr("campaign test save already exists");quit(2);return
	world=JSON.parse_string(FileAccess.get_file_as_string("res://design/world.json"))
	if replay_path.is_empty():run()
	else:replay(replay_path)
	if s==null:quit(2);return
	if not hard_stop and not s.flags.get("credits",false):fail("runner stopped without credits")
	report()
