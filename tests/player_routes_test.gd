extends SceneTree
# Input-only physical route probe. Search forks a previously simulated state;
# every winning input sequence is then independently replayed from the named
# room spawn. Never calls set_position or changes a winning player position.
const Player := preload("res://game/player/controller.gd")
const SLICE: int = 8
const BEAM: int = 24
const MAX_SLICES: int = 78
const ROUTE_STATE := ["pos","vel","facing","grounded","height","_coyote","_jump_buffer","_drop_ticks","_air_dash","dash_ticks","dash_cooldown","dodge_ticks","dashing","_dash_direction"]

func _point(xs: Array) -> Vector2:
    return Vector2(float(xs[0]),float(xs[1]))

func _geometry(room: Dictionary) -> Array:
    var solids: Array[Rect2] = []
    var shelves: Array[Rect2] = []
    var i: int = 0
    for q: Array in room.solids:
        var r := Rect2(float(q[0]),float(q[1]),float(q[2]),float(q[3]))
        if i < int(room.floorCount): solids.append(r)
        else: shelves.append(r)
        i += 1
    return [solids,shelves]

func _snapshot(p: RefCounted) -> Array:
    var s: Array = []
    for key: String in ROUTE_STATE: s.append(p.get(key))
    return s

func _restore(p: RefCounted, values: Array) -> void:
    for i: int in range(ROUTE_STATE.size()): p.set(ROUTE_STATE[i],values[i])

func _input(code: int, last: int, j: int) -> Dictionary:
    var moving: float = float((code % 3 + 1) % 3 - 1)
    var holding: bool = code >= 3 and code < 6
    return {"move":moving,"jump_pressed":holding and (last<3 or last>=6) and j==0,"jump_held":holding,"drop":code>=6 and j==0}

func _cost(s: Array, target: Vector2, width: float, last: int) -> float:
    var at: Vector2 = s[0]
    var speed: Vector2 = s[1]
    var d: Vector2 = target - at
    if at.y < -2.0 or at.x<.18 or at.x>width-.18: return INF
    var vertical_weight: float = lerpf(1.45,.20,smoothstep(1.1,4.0,absf(d.x)))
    return absf(d.x) + vertical_weight*absf(d.y) + .22*maxf(0.,-at.y) + .018*absf(speed.y) + (.06 if not bool(s[3]) else 0.0) + (.00001*last)

func _key(s: Array, last: int) -> Vector2i:
    var at: Vector2 = s[0]
    var speed: Vector2 = s[1]
    var a: int = roundi(at.x*14.0)*2048 + roundi(at.y*14.0)
    var b: int = roundi(speed.x*2.0)*262144 + roundi(speed.y*4.0)*128 + (64 if bool(s[3]) else 0) + int(s[5])*8 + (4 if last>=3 and last<6 else 0)
    return Vector2i(a,b)

func _arrived(p: RefCounted, target: Vector2) -> bool:
    return p.grounded and absf(p.pos.x-target.x)<=.64 and absf(p.pos.y-target.y)<=.18

func _search(room: Dictionary, start: Vector2, target: Vector2, mass: int) -> PackedInt32Array:
    var geom: Array = _geometry(room)
    var solids: Array[Rect2] = geom[0]
    var shelves: Array[Rect2] = geom[1]
    var width: float = float(room.size[0])
    var p := Player.new()
    p.reset(start)
    p.step({},solids,shelves,mass,{})
    if _arrived(p,target): return PackedInt32Array([0])
    var begin: Array = _snapshot(p)
    var beam: Array = [{"state":begin,"path":PackedInt32Array(),"cost":_cost(begin,target,width,0),"last":0}]
    var path: PackedInt32Array = PackedInt32Array()
    for _slice: int in range(MAX_SLICES):
        var next: Array = []
        var seen: Dictionary = {}
        for candidate: Dictionary in beam:
            var last: int = int(candidate.last)
            for code: int in range(9):
                if code>=6 and (not bool(candidate.state[3]) or float((candidate.state[0] as Vector2).y) <= target.y+.18): continue
                _restore(p,candidate.state)
                var completed: bool = false
                for j: int in range(SLICE):
                    p.step(_input(code,last,j),solids,shelves,mass,{})
                    if _arrived(p,target):
                        completed = true
                        break
                if completed:
                    path = candidate.path.duplicate()
                    path.append(code)
                    return path
                var state: Array = _snapshot(p)
                var merit: float = _cost(state,target,width,code)
                if is_inf(merit): continue
                var key: Vector2i = _key(state,code)
                if seen.has(key): continue
                seen[key]=true
                path = candidate.path.duplicate()
                path.append(code)
                next.append({"state":state,"path":path,"cost":merit,"last":code})
        if next.is_empty(): return PackedInt32Array()
        next.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return float(a.cost)<float(b.cost))
        beam = next.slice(0,mini(BEAM,next.size()))
    return PackedInt32Array()

func _replay(room: Dictionary,start: Vector2,target: Vector2,mass: int,path: PackedInt32Array) -> Dictionary:
    var geom: Array = _geometry(room)
    var solids: Array[Rect2] = geom[0]
    var shelves: Array[Rect2] = geom[1]
    var p := Player.new()
    p.reset(start)
    p.step({},solids,shelves,mass,{})
    var last: int = 0
    var ticks: int = 1
    var jumps: int = 0
    var clearance: bool = true
    if _arrived(p,target): return {"end":[p.pos.x,p.pos.y],"ticks":ticks,"jumps":jumps,"valid":true}
    for code: int in path:
        for j: int in range(SLICE):
            p.step(_input(code,last,j),solids,shelves,mass,{})
            ticks+=1
            if p.jumped: jumps+=1
            clearance=clearance and p.can_stand(p.pos,mass,solids) and p.pos.y>=-2.0
            if _arrived(p,target): return {"end":[p.pos.x,p.pos.y],"ticks":ticks,"jumps":jumps,"valid":clearance}
        last=code
    return {"end":[p.pos.x,p.pos.y],"ticks":ticks,"jumps":jumps,"valid":false}

func _init() -> void:
    var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://design/world.json"))
    var rooms: Dictionary = {}
    for room: Dictionary in manifest.rooms: rooms[str(room.id)] = room
    var arguments: PackedStringArray = OS.get_cmdline_user_args()
    var exhaustive: bool = "--all" in arguments
    var return_trip: bool = "--return" in arguments
    var all_masses: bool = "--all-masses" in arguments
    var room_limit: PackedStringArray = []
    for arg: String in arguments:
        if arg.begins_with("--rooms="): room_limit=arg.trim_prefix("--rooms=").split(",")
    var target_ids: Dictionary = {}
    var data: Array[Dictionary] = []
    var failures: Array[String] = []
    for l: Dictionary in manifest.links:
        for side: String in ["a","b"]:
            var r: Dictionary = rooms[str(l[side])]
            var target: Vector2 = _point(l["at"+side.to_upper()])
            var start: Vector2 = _point(r.spawn)
            if return_trip:
                var previous_target: Vector2 = target
                target = start
                start = previous_target
            if not room_limit.is_empty() and not str(r.id) in room_limit: continue
            if room_limit.is_empty() and not exhaustive and str(r.id) not in ["court.hearth","court.balance","court.basket","garden.pollen","garden.iris","tide.skims","choir.lung","white.tongs"]: continue
            if start.distance_to(target)<.3: continue
            var masses: Array = [1,8] if all_masses or maxf(target.y,start.y)>.75 else [1]
            for mass: int in masses:
                var tag: String = "%s/%0.2f,%0.2f→%0.2f,%0.2f/%d" % [r.id,start.x,start.y,target.x,target.y,mass]
                if target_ids.has(tag): continue
                target_ids[tag]=true
                var seq: PackedInt32Array = _search(r,start,target,mass)
                var result: Dictionary = _replay(r,start,target,mass,seq)
                result["case"]=tag
                result["room"]=r.id
                result["start"]=[start.x,start.y]
                result["target"]=[target.x,target.y]
                result["mass"]=mass
                result["input_slices"]=Array(seq)
                data.append(result)
                if bool(result.valid):
                    print("pass ",tag," ticks=",result.ticks," jumps=",result.jumps)
                else:
                    failures.append(tag)
                    print("NO WITNESS ",tag)
    var output: String = ""
    for arg: String in arguments:
        if arg.begins_with("--json="): output=arg.trim_prefix("--json=")
    if not output.is_empty():
        var f := FileAccess.open(output,FileAccess.WRITE)
        if f == null:
            push_error("cannot write routes output")
            quit(2)
            return
        f.store_string(JSON.stringify({"planner":"bounded beam input search, independent replay","cases":data,"unproven":failures},"\t"))
    print("Physical route witnesses: ",data.size()-failures.size(),"/",data.size(),"; missing ",failures.size(),". Unproven is not a proof of impossible reach.")
    if not failures.is_empty(): print(failures)
    quit(1 if not failures.is_empty() else 0)
