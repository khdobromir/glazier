extends RefCounted
# Seconds, not animation frames. Handheld camera stage N is strictly a 2D collision plane.
const FIRE := 2.58
var latch:=4.02
var arc:=preload("res://scripts/shard_arc.gd").new()
const RELEASE := 5.12
const RECOVER := 5.84
var telegraph_start := 3.14
var support_offset:=Vector3.ZERO
var weld:ShaderMaterial
const SLASH := 3.55
const BREAK := 6.10
var h: Dictionary = {}
var m: Dictionary = {}
var hero: Node3D
var mantis: Node3D
var plate: Node3D
var lure: Node3D
var view: Camera3D
var scenery: Node3D
var debris: MultiMeshInstance3D
var bases: Dictionary = {}
var starts := PackedVector3Array()
var speeds := PackedVector3Array()
var scales := PackedVector3Array()
var spins := PackedFloat32Array()

func bones(root: Node3D) -> Dictionary:
    var all: Dictionary = {}
    for c: Node in root.find_children("*","Node3D",true,false):
        var joint:=c as Node3D
        all[String(joint.name)] = joint
    return all

func setup(player: Node3D, bug: Node3D, shot: Node3D, seed_shard: Node3D, cam: Camera3D, room: Node3D, chips: MultiMeshInstance3D) -> void:
    hero=player; mantis=bug; plate=shot; lure=seed_shard
    view=cam; scenery=room; debris=chips
    h=bones(hero); m=bones(mantis)
    var source:=h.get("plate_3") as Node3D
    var origin:=source.global_position if source else hero.position+Vector3(.1,.82,.22)
    arc.configure(Vector2(origin.x,origin.y),Vector2(support_offset.x,support_offset.y))
    latch=FIRE+arc.contact_time
    for c: Node in scenery.find_children("*","Node3D",true,false):
        if str(c.name).begins_with("far_") or str(c.name).begins_with("mid_"):
            bases[c] = (c as Node3D).position.x
    var rng:=RandomNumberGenerator.new()
    rng.seed=180639
    for i: int in debris.multimesh.instance_count:
        starts.append(Vector3(rng.randf_range(5.12,5.51), rng.randf_range(2.23,2.99),rng.randf_range(.15,.43)))
        speeds.append(Vector3(rng.randf_range(-4.4,1.9),rng.randf_range(.6,4.7),rng.randf_range(-.3,.3)))
        var size:=rng.randf_range(.025,.088)
        scales.append(size*Vector3(rng.randf_range(.65,1.1),rng.randf_range(1.05,2.2),rng.randf_range(.4,1.0)))
        spins.append(rng.randf_range(-5,5))

func turn(rig: Dictionary, id: String, angle: float) -> void:
    var node:=rig.get(id) as Node3D
    if node: node.rotation.z=angle

func envelope(a:float,b:float,c:float,d:float,t:float)->float:
    return smoothstep(a,b,t)*(1.-smoothstep(c,d,t))

func pose(t: float) -> void:
    var gaze:=.7*envelope(1.,2.,6.,8.,t)
    view.position.x=gaze
    for node: Node3D in bases:
        node.position.x=float(bases[node])+gaze*(.63 if str(node.name).begins_with("far_") else .34)
    var idle:=sin(t*3.)*.017
    var draw:=envelope(2.02,2.37,2.40,FIRE,t)
    var fire:=envelope(2.43,FIRE,2.70,2.98,t)
    var catch:=envelope(5.43,5.75,5.84,6.11,t)
    turn(h,"chest",idle+.15*draw-.17*fire-.09*catch)
    turn(h,"head",-.7*idle-.10*draw+.17*fire)
    turn(h,"shoulder_R",.05+(.19*draw)-.13*fire+.22*catch)
    turn(h,"elbow_R",.23*draw-.14*fire)
    turn(h,"shoulder_L",.22*draw-.12*catch)
    turn(h,"knee_L",-.06*draw+.08*fire)
    var active:=t>=FIRE and t<RECOVER
    var source:=h.get("plate_3") as Node3D
    if source: source.visible=not active
    var start:=source.global_position if source else hero.position+Vector3(.1,.82,.22)
    var landing:=Vector3(arc.contact_point.x,arc.contact_point.y,.55+support_offset.z)
    if weld:weld.set_shader_parameter("charge",(.45+.55*exp(-7.*maxf(0.,t-latch)))*envelope(latch-.045,latch+.03,RELEASE,RELEASE+.15,t))
    plate.visible=active
    if active:
        if t<latch:
            var u:=clampf((t-FIRE)/(latch-FIRE),0.,1.)
            var p:=arc.at(t-FIRE)
            plate.position=Vector3(p.x,p.y,lerpf(start.z,landing.z,u))
            plate.rotation.z=-.18+.20*cos(PI*u)
        elif t<RELEASE:
            plate.position=landing; plate.rotation.z=.09
        else:
            var u:=clampf((t-RELEASE)/(RECOVER-RELEASE),0.,1.)
            plate.position=landing.lerp(start,smoothstep(0.,1.,u))+Vector3(0.,.50*sin(PI*u),.15)
            plate.rotation.z=.10+.72*sin(PI*u)
    lure.position=Vector3(0.,3.2+.07*sin(2.2*t),.30)
    lure.rotation=Vector3(.11*sin(t*1.3),t*.7,.10*sin(t*1.9))
    var wind:=envelope(telegraph_start,SLASH-.08,SLASH,SLASH+.08,t)
    var cut:=envelope(SLASH-.03,SLASH+.09,SLASH+.19,3.99,t)
    var recoil:=envelope(4.02,4.12,4.16,4.40,t)
    turn(m,"thorax",-.035+idle-.12*wind+.12*cut-.07*recoil)
    turn(m,"upper_R",.05+.71*wind-.63*cut)
    turn(m,"claw_R",-.07-.76*wind+.66*cut)
    turn(m,"upper_L",-.03+.4*wind-.34*cut)
    turn(m,"claw_L",.06-.30*wind+.42*cut)
    turn(m,"head",-.03+.18*wind-.12*cut+recoil*.21)
    turn(m,"abdomen",idle*1.2+.09*wind-.11*cut)
    var age:=t-BREAK
    debris.visible=age>=0. and age<1.88
    if debris.visible:
        for i: int in starts.size():
            var p:=starts[i]+support_offset+speeds[i]*age+Vector3.DOWN*4.1*age*age
            var fade:=1.-smoothstep(1.22,1.88,age)
            var b:=Basis(Vector3(.3,.5,.8).normalized(),age*spins[i]+i*.39).scaled(scales[i]*maxf(fade,.001))
            debris.multimesh.set_instance_transform(i,Transform3D(b,p))
