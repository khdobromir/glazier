extends SceneTree
# Actual production controller through input edges, no position writes after reset.
const Player := preload("res://game/player/controller.gd")
const FULL := 8
var failures: Array[String] = []
var count: int = 0

func _ok(condition: bool, label: String) -> void:
    count += 1
    if not condition:
        failures.append(label)
        push_error(label)

func _rects(list: Array) -> Array[Rect2]:
    var out: Array[Rect2] = []
    for a: Array in list:
        out.append(Rect2(a[0], a[1], a[2], a[3]))
    return out

func _move(p: RefCounted, solids: Array[Rect2], one: Array[Rect2], n: int, controls: Dictionary = {}, mass: int = FULL, moving: Array[Dictionary] = [], abilities: Dictionary = {}) -> void:
    for _i: int in range(n):
        p.step(controls, solids, one, mass, abilities, moving)

func _init() -> void:
    var floor: Array[Rect2] = [Rect2(-50,-2,100,2)]
    var none: Array[Rect2] = []
    var p := Player.new()
    p.reset(Vector2(0,0))
    _move(p,floor,none,15,{"move":1.0})
    _ok(p.grounded and absf(p.vel.x - 5.4) < 0.001,"run caps and remains on floor")
    _move(p,floor,none,5,{},FULL)
    _ok(absf(p.vel.x) < .001 and p.grounded,"short brake on floor")
    var maxima: Array[float] = []
    for mass: int in [1,8]:
        p.reset(Vector2(0,0))
        p.step({"jump_pressed":true,"jump_held":true},floor,none,mass,{})
        var ymax: float = p.pos.y
        var flight: int = 1
        while not p.grounded and flight < 100:
            p.step({"jump_held":true},floor,none,mass,{})
            ymax = maxf(ymax,p.pos.y)
            flight += 1
        _ok(p.grounded and ymax > 1.50 and ymax < 1.57 and flight >=42 and flight<=44,"full jump apex, duration mass "+str(mass))
        maxima.append(ymax)
    _ok(absf(maxima[0]-maxima[1])<.0001,"mass-independent full jump")
    p.reset(Vector2(0,0))
    p.step({"jump_pressed":true,"jump_held":true},floor,none,FULL,{})
    var peak: float = p.pos.y
    for _i: int in range(45):
        p.step({},floor,none,FULL,{})
        peak = maxf(peak,p.pos.y)
    _ok(peak < .55 and peak>.30 and p.grounded,"held release shortens jump")
    p.reset(Vector2(0,0))
    p.step({"jump_pressed":true,"jump_held":true},floor,none,1,{})
    _move(p,floor,none,3,{"move":-1.0,"jump_held":true},1)
    var light_v: float = p.vel.x
    p.reset(Vector2(0,0))
    p.step({"jump_pressed":true,"jump_held":true},floor,none,8,{})
    _move(p,floor,none,3,{"move":-1.0,"jump_held":true},8)
    _ok(light_v < p.vel.x,"low-mass air correction stronger")
    var joined: Array[Rect2] = [Rect2(-8,-2,8,2),Rect2(0,-2,3,2),Rect2(3,-2,8,2)]
    p.reset(Vector2(-5,0))
    _move(p,joined,none,120,{"move":1.0})
    _ok(p.grounded and p.pos.x>4.5 and absf(p.pos.y)<.001,"cross flush floor contacts smoothly")
    var wall: Array[Rect2] = [floor[0],Rect2(2,0,.03,3)]
    p.reset(Vector2(1.0,0))
    p.step({"move":1.0,"dash_pressed":true},wall,none,FULL,{})
    _move(p,wall,none,12,{"move":1.0})
    _ok(absf(p.pos.x-1.69)<.001 and p.grounded and not p.dashing,"dash sweep stops at 3cm wall")
    p.reset(Vector2(3,0))
    p.step({"move":-1.0,"dash_pressed":true},wall,none,FULL,{})
    _move(p,wall,none,12,{"move":-1.0})
    _ok(absf(p.pos.x-2.34)<.001,"wall sweep opposite direction")
    var ceiling: Array[Rect2] = [floor[0], Rect2(-1,1.94,3,.035)]
    p.reset(Vector2(0,0))
    p.step({"jump_pressed":true,"jump_held":true},ceiling,none,8,{})
    peak=0.0
    for _i: int in range(50):
        p.step({"jump_held":true},ceiling,none,8,{})
        peak=maxf(peak,p.pos.y)
    _ok(peak<=.461 and peak>=.44 and p.grounded,"thin ceiling cancels upward speed")
    var ledge: Array[Rect2] = [Rect2(-1,.98,2,.02)]
    p.reset(Vector2(0,0))
    p.step({"jump_pressed":true,"jump_held":true},floor,ledge,8,{})
    _move(p,floor,ledge,43,{"jump_held":true},8)
    _ok(p.grounded and absf(p.pos.y-1)<.001,"jump through and land on two-centimetre one-way shelf")
    p.step({"drop":true},floor,ledge,8,{})
    _move(p,floor,ledge,43,{},8)
    _ok(p.grounded and absf(p.pos.y)<.001,"drop ignores shelf temporarily, not solid floor")
    var pit: Array[Rect2] = [Rect2(-5,-2,5,2),Rect2(2,-2,5,2)]
    p.reset(Vector2(-1.6,0))
    _move(p,pit,none,24,{"move":1.0},8)
    _ok(not p.grounded and p.pos.x>.31 and p.pos.y>-.1,"walk over edge before coyote")
    p.step({"move":1.0,"jump_pressed":true,"jump_held":true},pit,none,8,{})
    _ok(p.jumped and p.vel.y>7.9,"coyote edge accepted")
    _move(p,pit,none,43,{"move":1.0,"jump_held":true},8)
    _ok(p.grounded and p.pos.x>2,"coyote-controlled actual gap landing")
    p.reset(Vector2(0,.27))
    p.step({"jump_pressed":true,"jump_held":true},floor,none,8,{})
    var buffered: bool = false
    for _i: int in range(15):
        p.step({"jump_held":true},floor,none,8,{})
        if p.jumped:
            buffered = true
    _ok(not buffered, "jump pressed much too early expires before touchdown")
    p.reset(Vector2(0,.025))
    p.step({"jump_pressed":true,"jump_held":true},floor,none,8,{})
    buffered = false
    for _i: int in range(10):
        p.step({"jump_held":true},floor,none,8,{})
        buffered = buffered or p.jumped
    _ok(buffered,"jump edge buffered before touchdown")
    var low_tunnel: Array[Rect2] = [floor[0],Rect2(-1,1.17,4,.9)]
    p.reset(Vector2(0,0))
    p.step({},low_tunnel,none,1,{})
    _ok(p.height==Player.LOW and p.can_stand(p.pos,3,low_tunnel) and not p.can_stand(p.pos,4,low_tunnel),"clearance query agrees with low body")
    p.step({"move":1.0},low_tunnel,none,4,{})
    _ok(p.resize_blocked and p.height==Player.LOW and not p.can_stand(p.pos,4,low_tunnel),"blocked resize does not embed in ceiling")
    _move(p,low_tunnel,none,60,{"move":1.0},4)
    _ok(p.pos.x>3.32 and p.height==Player.HIGH,"resize succeeds after clearing tunnel")
    p.reset(Vector2(0,1.0))
    for k: int in range(30):
        var m: Array[Dictionary] = [{"id":"trolley","rect":Rect2(-.8+.024*(k+1),.8,1.6,.2),"delta":Vector2(.024,0),"one_way":true}]
        p.step({},floor,none,FULL,{},m)
    _ok(p.grounded and absf(p.pos.x-.72)<.001 and absf(p.pos.y-1)<.001,"feet ride moving shelf with no drift")
    p.reset(Vector2(0,1))
    var roof: Array[Rect2] = [Rect2(-3,2.50,6,.1)]
    var up: Array[Dictionary] = [{"id":"jack","rect":Rect2(-1,1.15,2,.2),"delta":Vector2(0,.35),"one_way":false}]
    p.step({},roof,none,8,{},up)
    _ok(p.blocked_platform=="jack" and absf(p.blocked_platform_delta.y-.02)<.001 and p.pos.y+Player.HIGH<=2.501,"elevator halts against ceiling; returns safe delta")
    p.reset(Vector2(0,0))
    var mover: Array[Dictionary] = [{"id":"pusher","rect":Rect2(-.9,0,1,1.7),"delta":Vector2(1.0,0),"one_way":false}]
    p.step({},floor,none,8,{},mover)
    _ok(p.pos.x>=.409 and p.pos.x<.42,"swept solid platform safely pushes from side")
    p.reset(Vector2(0,0))
    p.step({"move":1.0,"dash_pressed":true},floor,none,8,{})
    _ok(p.dashing and p.dodge_ticks==6 and not p.hurt(Vector2(-1,0),8),"dash evade opens but no health side effect")
    _move(p,floor,none,12,{})
    _ok(p.hurt(Vector2(-1,0),8) and not p.hurt(Vector2(-1,0),8),"hurt lock prevents repeated response")
    var heavy_knock: float = p.vel.x
    p.reset(Vector2.ZERO)
    p.hurt(Vector2(-1,0),1)
    _ok(p.vel.x>heavy_knock and p.invulnerable_ticks==45,"low mass receives stronger knock-back")
    p.reset(Vector2.ZERO)
    p.step({"attack_pressed":true,"attack_held":false,"aim":Vector2.RIGHT},floor,none,8,{})
    var actors: Dictionary = {"near":Rect2(.8,.3,.2,.4),"behind":Rect2(-.9,.2,.3,.7),"screened":Rect2(1.3,.3,.3,.8)}
    var attack_solids: Array[Rect2] = [floor[0],Rect2(1.14,0,.035,3)]
    var contacts: int = 0
    for _i: int in range(20):
        p.step({},attack_solids,none,8,{})
        if p.attack_hit:
            contacts += 1
            _ok(p.melee_hits(actors,attack_solids)==["near"],"short hits only forward visible target")
    _ok(contacts==1,"one hit edge per short attack")
    p.reset(Vector2.ZERO)
    p.step({"attack_pressed":true,"attack_held":true},floor,none,4,{"draw":true})
    var request: int = -1
    for _i: int in range(13):
        p.step({"attack_held":true},floor,none,4,{"draw":true})
        if p.blade_request>0: request=p.blade_request
    _ok(p.attack=="extended" and request==2,"long hold requests two panes once")
    var hooks: Dictionary = {"hook.z":Vector2(3.4,1.02), "hook.a":Vector2(3.4,1.02)}
    _ok(p.hook_for(hooks,attack_solids).is_empty() and p.hook_for(hooks,floor)=="hook.a","hook occlusion and deterministic stable-ID tie")
    _ok(p.begin_hook(Vector2(3.4,1.02)),"approved hook starts")
    _move(p,floor,none,32,{"attack_held":true},2,[],{"draw":true})
    _ok(not p.hook_active and p.pos.x>2.6 and p.pos.x<3.0,"swept physical hook follows visible line then retracts")
    p.reset(Vector2.ZERO)
    p.step({"attack_pressed":true,"attack_held":true},floor,none,1,{"draw":true})
    _move(p,floor,none,14,{"attack_held":true},1,[],{"draw":true})
    _ok(p.blade_request<0 and p.attack!="extended","last pane not requested for drawn attack")
    for grace: int in [5,6]:
        p.reset(Vector2(-1.6,0))
        var fringe: Array[Rect2] = [Rect2(-8,-2,8,2)]
        for _i: int in range(60):
            p.step({"move":1.0},fringe,none,8,{})
            if not p.grounded:
                break
        for _i: int in range(grace-1):
            p.step({"move":1.0},fringe,none,8,{})
        p.step({"move":1.0,"jump_pressed":true,"jump_held":true},fringe,none,8,{})
        _ok(p.jumped == (grace==5),"coyote accepts tick 5, rejects tick 6: "+str(grace))
    p.reset(Vector2.ZERO)
    contacts=0
    var buffer_solid: Array[Rect2] = [Rect2(-10,-2,20,2)]
    for i: int in range(40):
        p.step({"attack_pressed":i==0 or i==13},buffer_solid,none,8,{})
        if p.attack_hit: contacts+=1
    _ok(contacts==2,"tap near recovery buffered to next strike")
    p.reset(Vector2.ZERO)
    p.step({"attack_pressed":true,"attack_held":true},floor,none,4,{"draw":true})
    _move(p,floor,none,13,{"attack_held":true},4,[],{"draw":true})
    _ok(p.attack=="extended","extension active before transfer")
    p.set_position(Vector2(5,0),1)
    _ok(p.attack=="idle" and p.height==Player.LOW and p.blade_request==0 and not p.hook_active and p.vel==Vector2.ZERO,"explicit transfer clears stale weapon and resizes")
    var chamber: Array[Rect2] = [Rect2(-8,-2,16,2),Rect2(-8,0,.03,6),Rect2(7.97,0,.03,6),Rect2(-2,0,.12,.65),Rect2(1.0,1.34,2.4,.11),Rect2(-6,2.5,3.8,.04)]
    var mesh: Array[Rect2] = [Rect2(-3.1,1.17,2.9,.05),Rect2(2.5,1.24,2.3,.04)]
    var rng := RandomNumberGenerator.new()
    rng.seed = 19270817
    p.reset(Vector2(0,0))
    var second:=Player.new()
    second.reset(Vector2(0,0))
    var stable: bool = true
    var safe: bool = true
    var mass_jitter: int = 8
    for i: int in range(4500):
        if i%17==0:
            var propose: int = rng.randi_range(1,8)
            if p.can_stand(p.pos,propose,chamber): mass_jitter=propose
        var control: Dictionary = {
            "move":float(rng.randi_range(-1,1)),
            "jump_pressed":rng.randf()<.07,
            "jump_held":rng.randf()<.8,
            "dash_pressed":rng.randf()<.05,
            "drop":rng.randf()<.04}
        p.step(control,chamber,mesh,mass_jitter,{})
        second.step(control,chamber,mesh,mass_jitter,{})
        stable=stable and p.pos==second.pos and p.vel==second.vel and p.jumped==second.jumped
        safe=safe and p.can_stand(p.pos,mass_jitter,chamber) and p.pos.is_finite() and p.vel.is_finite()
    _ok(stable,"same-build deterministic replay across 4500 mixed movement ticks")
    _ok(safe,"4500 mixed ticks no static body penetration")
    print("player controller: ",count-failures.size(),"/",count," checks passed")
    if not failures.is_empty():
        print(failures)
    quit(1 if not failures.is_empty() else 0)
