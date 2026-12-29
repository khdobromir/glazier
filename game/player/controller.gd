class_name GlazierPlayer
extends RefCounted
## Pure 60 Hz simulation. All coordinates use +Y up, feet as origin.
## The returned pose/events are presentation only; the glass ledger owns mass.
const DT: float = 1.0 / 60.0
const RUN: float = 5.4
const GRAVITY: float = 24.0
const JUMP: float = 8.6
const CUT_JUMP: float = 3.8
const HALF_WIDTH: float = 0.31
const HIGH: float = 1.48
const LOW: float = 1.06
const EPS: float = 0.00005
const SKIN: float = 0.00025
const NO_HIT: Vector3 = Vector3(2.0, 0.0, 0.0)
const COYOTE: int = 5
const JUMP_BUFFER: int = 6
const MAX_DASH: int = 9
const MELEE_SHORT: float = 1.64
const MELEE_LONG: float = 3.12
const HOOK_RANGE: float = 4.8

var pos: Vector2 = Vector2.ZERO
var vel: Vector2 = Vector2.ZERO
var facing: float = 1.0
var grounded: bool = false
var pose: String = "idle"
var pose_time: float = 0.0
var invulnerable_ticks: int = 0
var height: float = HIGH
var aim: Vector2 = Vector2.RIGHT
var attack_aim: Vector2 = Vector2.RIGHT
var attack: String = "idle"
var attack_ticks: int = 0
var attack_hit: bool = false
var blade_request: int = -1
var attack_reach: float = MELEE_SHORT
var dash_ticks: int = 0
var dash_cooldown: int = 0
var dodge_ticks: int = 0
var dashing: bool = false
var hook_active: bool = false
var hook_target: Vector2 = Vector2.ZERO
var blocked_platform: String = ""
var blocked_platform_delta: Vector2 = Vector2.ZERO
var resize_blocked: bool = false
var landed: bool = false
var jumped: bool = false
var _coyote: int = 0
var _jump_buffer: int = 0
var _drop_ticks: int = 0
var _air_dash: bool = true
var _dash_direction: float = 1.0
var _hurt_ticks: int = 0
var _land_ticks: int = 0
var _attack_buffer: int = 0
var _hook_ticks: int = 0
var _extension: bool = false
var _retract_pending: bool = false
var _on_one_way: bool = false
var _support: String = ""
var _wall_contact: bool = false
var _head_contact: bool = false

func reset(at: Vector2) -> void:
    pos = at
    vel = Vector2.ZERO
    facing = 1.0
    grounded = false
    pose = "idle"
    pose_time = 0.0
    invulnerable_ticks = 0
    height = HIGH
    aim = Vector2.RIGHT
    attack_aim = aim
    attack = "idle"
    attack_ticks = 0
    attack_hit = false
    blade_request = -1
    attack_reach = MELEE_SHORT
    dash_ticks = 0
    dash_cooldown = 0
    dodge_ticks = 0
    dashing = false
    hook_active = false
    hook_target = at
    blocked_platform = ""
    blocked_platform_delta = Vector2.ZERO
    resize_blocked = false
    grounded = false
    landed = false
    jumped = false
    _coyote = 0
    _jump_buffer = 0
    _drop_ticks = 0
    _air_dash = true
    _dash_direction = 1.0
    _hurt_ticks = 0
    _land_ticks = 0
    _attack_buffer = 0
    _hook_ticks = 0
    _extension = false
    _retract_pending = false
    _on_one_way = false
    _support = ""
    _wall_contact = false
    _head_contact = false

func set_position(at: Vector2, mass: int = -1) -> void:
    # Explicit safe transition/transfer only. No stale impulse or held hook.
    pos = at
    if mass >= 0:
        height = height_for(mass)
    vel = Vector2.ZERO
    grounded = false
    _coyote = 0
    _jump_buffer = 0
    _drop_ticks = 0
    _support = ""
    _on_one_way = false
    _air_dash = true
    dash_ticks = 0
    dashing = false
    dodge_ticks = 0
    hook_active = false
    _hook_ticks = 0
    attack = "idle"
    attack_ticks = 0
    attack_hit = false
    blade_request = 0 if _extension else -1
    _retract_pending = _extension
    _extension = false
    _attack_buffer = 0
    attack_reach = MELEE_SHORT
    _land_ticks = 0

static func height_for(mass: int) -> float:
    return LOW if mass <= 3 else HIGH

func box() -> Rect2:
    return Rect2(pos - Vector2(HALF_WIDTH, 0.0), Vector2(HALF_WIDTH * 2.0, height))

static func _overlap(a: Rect2, b: Rect2) -> bool:
    # Contact is legal; only a genuine volume intersection denies resize.
    return a.position.x < b.end.x - EPS and a.end.x > b.position.x + EPS and a.position.y < b.end.y - EPS and a.end.y > b.position.y + EPS

func can_stand(at: Vector2, mass: int, solid_rects: Array[Rect2]) -> bool:
    var candidate: Rect2 = Rect2(at - Vector2(HALF_WIDTH, 0.0), Vector2(HALF_WIDTH * 2.0, height_for(mass)))
    for r: Rect2 in solid_rects:
        if _overlap(candidate, r):
            return false
    return true

static func _point_sweep(at: Vector2, advance: Vector2, min_corner: Vector2, max_corner: Vector2) -> Vector3:
    # Swept point vs expanded bounds. A stationary axis exactly on its edge
    # does not enter volume: floor seams, ceilings and corners remain slidable.
    var tx0: float = -INF
    var tx1: float = INF
    var ty0: float = -INF
    var ty1: float = INF
    if absf(advance.x) < EPS:
        if at.x <= min_corner.x + EPS or at.x >= max_corner.x - EPS:
            return NO_HIT
    else:
        var xa: float = (min_corner.x - at.x) / advance.x
        var xb: float = (max_corner.x - at.x) / advance.x
        tx0 = minf(xa, xb)
        tx1 = maxf(xa, xb)
    if absf(advance.y) < EPS:
        if at.y <= min_corner.y + EPS or at.y >= max_corner.y - EPS:
            return NO_HIT
    else:
        var ya: float = (min_corner.y - at.y) / advance.y
        var yb: float = (max_corner.y - at.y) / advance.y
        ty0 = minf(ya, yb)
        ty1 = maxf(ya, yb)
    var entry: float = maxf(tx0, ty0)
    var leave: float = minf(tx1, ty1)
    if entry < -EPS or entry > 1.0 + EPS or entry >= leave - EPS:
        return NO_HIT
    # At equal simultaneous corner time prefer vertical support on descent;
    # either axis may slide safely, but do not nondeterministically flip.
    if tx0 > ty0 + EPS or (absf(tx0 - ty0) < EPS and advance.y > 0):
        return Vector3(clampf(entry, 0.0, 1.0), -signf(advance.x), 0.0)
    return Vector3(clampf(entry, 0.0, 1.0), 0.0, -signf(advance.y))

func _solid_hit(at: Vector2, advance: Vector2, r: Rect2) -> Vector3:
    return _point_sweep(at, advance, r.position - Vector2(HALF_WIDTH, height), r.end + Vector2(HALF_WIDTH, 0.0))

func _one_way_hit(at: Vector2, advance: Vector2, r: Rect2) -> Vector3:
    if advance.y >= -EPS or at.y < r.end.y - EPS:
        return NO_HIT
    var t: float = (r.end.y - at.y) / advance.y
    if t < -EPS or t > 1.0 + EPS:
        return NO_HIT
    var x: float = at.x + advance.x * t
    if x + HALF_WIDTH <= r.position.x + EPS or x - HALF_WIDTH >= r.end.x - EPS:
        return NO_HIT
    return Vector3(clampf(t, 0.0, 1.0), 0, 1)

func _sweep(advance: Vector2, solids: Array[Rect2], one_way: Array[Rect2], allow_one_way: bool) -> void:
    var remain: Vector2 = advance
    # At most two independent orthogonal normal projections, plus a contact
    # safety iteration. The actual fraction is solved, no micro-stepping.
    for _i: int in range(3):
        if remain.length_squared() < EPS * EPS:
            break
        var best: Vector3 = NO_HIT
        for r: Rect2 in solids:
            var h: Vector3 = _solid_hit(pos, remain, r)
            if h.x < best.x - EPS or (absf(h.x - best.x) < EPS and h.z > best.z):
                best = h
        if allow_one_way:
            for r: Rect2 in one_way:
                var h: Vector3 = _one_way_hit(pos, remain, r)
                if h.x < best.x - EPS:
                    best = h
        if best.x > 1.0:
            pos += remain
            break
        pos += remain * best.x
        remain *= 1.0 - best.x
        if absf(best.y) > 0.5:
            remain.x = 0.0
            if vel.x * best.y < 0:
                vel.x = 0.0
            _wall_contact = true
        if best.z < -0.5:
            remain.y = 0.0
            vel.y = minf(vel.y, 0.0)
            _head_contact = true
        elif best.z > 0.5:
            remain.y = 0.0
            vel.y = maxf(vel.y, 0.0)

static func _stands_on(at: Vector2, r: Rect2) -> bool:
    return absf(at.y - r.end.y) < SKIN * 4.0 and at.x + HALF_WIDTH > r.position.x + EPS and at.x - HALF_WIDTH < r.end.x - EPS

func _probe_ground(solids: Array[Rect2], one_way: Array[Rect2]) -> void:
    grounded = false
    _on_one_way = false
    if vel.y > EPS:
        return
    for r: Rect2 in solids:
        if _stands_on(pos, r):
            pos.y = r.end.y
            grounded = true
            return
    if _drop_ticks <= 0:
        for r: Rect2 in one_way:
            if _stands_on(pos, r):
                pos.y = r.end.y
                grounded = true
                _on_one_way = true
                return

func _carry(moving: Array[Dictionary], solids: Array[Rect2], one_way: Array[Rect2], dropping: bool) -> void:
    _support = ""
    blocked_platform = ""
    blocked_platform_delta = Vector2.ZERO
    var rider: int = -1
    for i: int in range(moving.size()):
        var m: Dictionary = moving[i]
        var r: Rect2 = m["rect"]
        var delta: Vector2 = m["delta"]
        if _stands_on(pos, Rect2(r.position - delta, r.size)) and vel.y <= EPS and not (bool(m.get("one_way", true)) and (dropping or _drop_ticks > 0)):
            rider = i
            break
    # Include other platforms at their current coordinates. A solid platform
    # pushed into the avatar is handled via relative sweep below if necessary.
    for i: int in range(moving.size()):
        if i == rider:
            continue
        var m: Dictionary = moving[i]
        var r: Rect2 = m["rect"]
        var delta: Vector2 = m["delta"]
        var pass_through: bool = bool(m.get("one_way", true))
        if not pass_through and delta.length_squared() > EPS * EPS:
            var h: Vector3 = _solid_hit(pos, -delta, Rect2(r.position - delta, r.size))
            if h.x <= 1.0:
                var initial: Vector2 = pos
                var push: Vector2 = delta * (1.0 - h.x) * Vector2(absf(h.y), absf(h.z))
                _sweep(push, solids, one_way, not dropping)
                if not pos.is_equal_approx(initial + push):
                    blocked_platform = str(m["id"])
                    # Only movement orthogonal to the blocked contact is lost.
                    blocked_platform_delta = delta - (push - (pos - initial))
                    r.position += blocked_platform_delta - delta
        if pass_through:
            one_way.append(r)
        else:
            solids.append(r)
    if rider < 0:
        return
    var m: Dictionary = moving[rider]
    var travel: Vector2 = m["delta"]
    var before: Vector2 = pos
    var r: Rect2 = m["rect"]
    _sweep(travel, solids, one_way, not dropping)
    var carried: Vector2 = pos - before
    if not carried.is_equal_approx(travel):
        # Expose an accepted movement to the room for rollback / jam. A
        # blocked descending/sideways platform may be left behind safely.
        var pass_through: bool = bool(m.get("one_way", true))
        if not pass_through and _overlap(box(), r):
            blocked_platform = str(m["id"])
            blocked_platform_delta = carried
            r.position += carried - travel
    if bool(m.get("one_way", true)):
        one_way.append(r)
    else:
        solids.append(r)
    if _stands_on(pos, r):
        _support = str(m["id"])

func _retract() -> void:
    if _extension:
        blade_request = 0
    _extension = false
    attack = "recovery"
    attack_ticks = 0
    attack_reach = MELEE_SHORT

func cancel_extension() -> void:
    # Called after a denied ledger transaction or on hurt; edge is visible
    # now and for the following step if cancellation happened outside step.
    _retract()
    _retract_pending = blade_request == 0
    hook_active = false

func _combat(cmd: Dictionary, abilities: Dictionary, mass: int) -> void:
    attack_hit = false
    blade_request = 0 if _retract_pending else -1
    _retract_pending = false
    if bool(cmd.get("attack_pressed", false)):
        _attack_buffer = 6
    else:
        _attack_buffer = maxi(0, _attack_buffer - 1)
    if _hurt_ticks > 0 or dashing:
        _attack_buffer = 0
        if attack != "idle":
            _retract()
        return
    if attack == "idle":
        if _attack_buffer > 0:
            _attack_buffer = 0
            attack = "short"
            attack_ticks = 0
            attack_aim = aim
            attack_reach = MELEE_SHORT
        return
    attack_ticks += 1
    match attack:
        "short", "charge":
            if attack_ticks == 4:
                attack_hit = true
            if attack_ticks >= 10 and bool(abilities.get("draw", false)) and bool(cmd.get("attack_held", false)) and mass > 1:
                attack = "charge"
                if attack_ticks >= 13:
                    attack = "extended"
                    _extension = true
                    attack_ticks = 0
                    blade_request = mini(2, mass - 1)
                    attack_reach = MELEE_LONG
                    attack_aim = aim
            elif attack_ticks >= 15:
                attack = "idle"
                attack_ticks = 0
        "extended":
            if not bool(cmd.get("attack_held", false)) or attack_ticks >= 43:
                _retract()
            elif attack_ticks == 5:
                attack_hit = true
        "recovery":
            if attack_ticks >= 9:
                attack = "idle"
                attack_ticks = 0

static func _ray_rect(from: Vector2, to: Vector2, r: Rect2) -> float:
    if r.has_point(from):
        return 0.0
    var h: Vector3 = _point_sweep(from, to - from, r.position, r.end)
    return h.x

func _occluded(from: Vector2, to: Vector2, solids: Array[Rect2], margin: float = .03) -> bool:
    var dist: float = from.distance_to(to)
    if dist < EPS:
        return false
    for solid: Rect2 in solids:
        if _ray_rect(from, to, solid) < 1.0 - maxf(EPS, margin / dist):
            return true
    return false

func melee_hits(actors: Dictionary, solids: Array[Rect2]) -> Array[String]:
    var hits: Array[String] = []
    if not attack_hit:
        return hits
    var origin: Vector2 = pos + Vector2(0, height * .60)
    var end_point: Vector2 = origin + attack_aim * attack_reach
    var keys: Array = actors.keys()
    keys.sort()
    for id: String in keys:
        var target: Rect2 = actors[id]
        var extended: Rect2 = target.grow(.20 if attack == "extended" else .28)
        if _ray_rect(origin, end_point, extended) > 1.0:
            continue
        var nearest: Vector2 = Vector2(clampf(origin.x, target.position.x, target.end.x), clampf(origin.y, target.position.y, target.end.y))
        var projected: Vector2 = origin + attack_aim * clampf((target.get_center() - origin).dot(attack_aim), 0, attack_reach)
        var contact: Vector2 = Vector2(clampf(projected.x, target.position.x, target.end.x), clampf(projected.y, target.position.y, target.end.y))
        if nearest.distance_to(origin) > attack_reach + .28 or _occluded(origin, contact, solids):
            continue
        hits.append(id)
    return hits

func hook_for(anchors: Dictionary, solids: Array[Rect2]) -> String:
    if blade_request <= 0 or not _extension or hook_active:
        return ""
    var center: Vector2 = pos + Vector2(0, height * .62)
    var keys: Array = anchors.keys()
    keys.sort()
    var best: String = ""
    var score: float = INF
    for id: String in keys:
        var anchor: Vector2 = anchors[id]
        var diff: Vector2 = anchor - center
        var distance: float = diff.length()
        if distance < .9 or distance > HOOK_RANGE or diff.normalized().dot(attack_aim) < .78 or _occluded(center, anchor, solids, .10):
            continue
        var cost: float = distance + (1.0 - diff.normalized().dot(attack_aim)) * 4.5
        if cost < score:
            best = id
            score = cost
    return best

func begin_hook(at: Vector2) -> bool:
    if not _extension or hook_active:
        return false
    var center: Vector2 = pos + Vector2(0, height * .62)
    var diff: Vector2 = at - center
    if diff.length() > HOOK_RANGE + EPS or diff.length() < .9:
        return false
    hook_target = at - diff.normalized() * .68 - Vector2(0, height * .62)
    hook_active = true
    _hook_ticks = 26
    vel = Vector2.ZERO
    _coyote = 0
    grounded = false
    return true

func hurt(from: Vector2, mass: int) -> bool:
    if invulnerable_ticks > 0 or dodge_ticks > 0:
        return false
    var knock: float = signf(pos.x - from.x)
    if knock == 0.0:
        knock = -facing
    vel = Vector2(knock * lerpf(6.7, 3.8, clampf(float(mass - 1) / 7.0, 0, 1)), 4.2)
    invulnerable_ticks = 45
    _hurt_ticks = 10
    grounded = false
    _coyote = 0
    dash_ticks = 0
    dodge_ticks = 0
    dashing = false
    hook_active = false
    cancel_extension()
    return true

func _pose_update() -> void:
    var next: String = "idle"
    if _hurt_ticks > 0:
        next = "hurt"
    elif hook_active:
        next = "hook"
    elif dashing:
        next = "dash"
    elif attack != "idle" and attack != "recovery":
        next = "attack"
    elif not grounded:
        next = "jump" if vel.y > 0.5 else "fall"
    elif _land_ticks > 0:
        next = "land"
    elif absf(vel.x) > .25:
        next = "run"
    if next != pose:
        pose = next
        pose_time = 0.0
    else:
        pose_time += DT

func step(command: Dictionary, solid_rects: Array[Rect2], one_way: Array[Rect2], mass: int, abilities: Dictionary, moving_platforms: Array[Dictionary] = []) -> void:
    var solids: Array[Rect2] = solid_rects.duplicate()
    var shelves: Array[Rect2] = one_way.duplicate()
    var requested: float = height_for(mass)
    resize_blocked = requested > height and not can_stand(pos, mass, solids)
    if requested > height and not resize_blocked:
        for platform: Dictionary in moving_platforms:
            if not bool(platform.get("one_way", true)):
                var r: Rect2 = platform["rect"]
                var d: Vector2 = platform["delta"]
                if _overlap(Rect2(pos - Vector2(HALF_WIDTH, 0), Vector2(HALF_WIDTH * 2, requested)), Rect2(r.position - d, r.size)):
                    resize_blocked = true
                    break
    if not resize_blocked:
        height = requested
    invulnerable_ticks = maxi(0, invulnerable_ticks - 1)
    _hurt_ticks = maxi(0, _hurt_ticks - 1)
    _land_ticks = maxi(0, _land_ticks - 1)
    _drop_ticks = maxi(0, _drop_ticks - 1)
    dash_cooldown = maxi(0, dash_cooldown - 1)
    dodge_ticks = maxi(0, dodge_ticks - 1)
    landed = false
    jumped = false
    _wall_contact = false
    _head_contact = false
    var move: float = clampf(float(command.get("move", 0.0)), -1, 1)
    var desired_aim: Vector2 = command.get("aim", Vector2.ZERO)
    if desired_aim.length_squared() > .001:
        aim = desired_aim.normalized()
    if absf(move) > .01:
        facing = signf(move)
    var drop: bool = bool(command.get("drop", false))
    _carry(moving_platforms, solids, shelves, drop)
    _probe_ground(solids, shelves)
    var was_grounded: bool = grounded
    if grounded:
        _air_dash = true
        _coyote = COYOTE + 1
    else:
        _coyote = maxi(0, _coyote - 1)
    if bool(command.get("jump_pressed", false)):
        _jump_buffer = JUMP_BUFFER
    else:
        _jump_buffer = maxi(0, _jump_buffer - 1)
    if drop and _on_one_way:
        _drop_ticks = 12
        grounded = false
        _coyote = 0
        _jump_buffer = 0
        vel.y = minf(vel.y, -.92)
    if bool(command.get("dash_pressed", false)) and dash_cooldown == 0 and _hurt_ticks == 0 and (grounded or _air_dash):
        dash_ticks = MAX_DASH
        dash_cooldown = 34
        dodge_ticks = 6
        _dash_direction = signf(move) if absf(move) > .2 else facing
        _air_dash = false
        hook_active = false
    dashing = dash_ticks > 0
    _combat(command, abilities, mass)
    if hook_active:
        _hook_ticks -= 1
        var remaining: Vector2 = hook_target - pos
        if _hook_ticks <= 0 or attack != "extended" or remaining.length() < .04:
            hook_active = false
            _retract()
            vel = Vector2.ZERO
        else:
            var target_delta: Vector2 = remaining.limit_length(12.0 * DT)
            var previous: Vector2 = pos
            vel = target_delta / DT
            _sweep(target_delta, solids, shelves, _drop_ticks <= 0)
            if pos.distance_to(previous + target_delta) > .002:
                hook_active = false
                _retract()
            _probe_ground(solids, shelves)
            _pose_update()
            return
    if dashing:
        vel = Vector2(_dash_direction * 11.6, 0)
        _sweep(vel * DT, solids, shelves, _drop_ticks <= 0)
        dash_ticks -= 1
        if _wall_contact:
            dash_ticks = 0
            vel.x = 0
    else:
        var accel: float = 54.0 if grounded else (46.0 if mass <= 3 else 30.0)
        if absf(move) < EPS and grounded:
            accel = 72.0
        if _hurt_ticks <= 0:
            vel.x = move_toward(vel.x, move * RUN, accel * DT)
        if _jump_buffer > 0 and _coyote > 0 and _hurt_ticks == 0:
            vel.y = JUMP
            jumped = true
            grounded = false
            _coyote = 0
            _jump_buffer = 0
        if _hurt_ticks <= 0 and not bool(command.get("jump_held", false)) and vel.y > CUT_JUMP:
            vel.y = CUT_JUMP
        var vertical: float = vel.y * DT - GRAVITY * DT * DT * .5
        vel.y = maxf(vel.y - GRAVITY * DT, -22.0)
        _sweep(Vector2(vel.x * DT, vertical), solids, shelves, _drop_ticks <= 0)
    _probe_ground(solids, shelves)
    landed = grounded and not was_grounded
    if landed:
        _land_ticks = 5
    if grounded:
        _air_dash = true
    _pose_update()
