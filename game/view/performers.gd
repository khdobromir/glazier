extends RefCounted
const Palette=preload("res://game/view/material_library.gd")
const Forms=preload("res://game/view/forms.gd")
var palette:Palette
var forms:Forms
var stage:Node3D
var player:Dictionary={}
var cast:Dictionary={}
var time:=0.
var walk:=0.
var last_foot:=Vector2.ZERO
var player_ready:=false
var glow:MeshInstance3D
var pool:MeshInstance3D
var blade_parts:Array=[]
var highlit:Dictionary={}
var etches:=preload("res://game/view/marks.gd").new()
var body_marks:Dictionary={}
var flash_strength:=1.
var foot_shadow:ShaderMaterial

func setup(parent:Node3D,p:Palette,f:Forms)->void:
    stage=parent;palette=p;forms=f
    foot_shadow=ShaderMaterial.new()
    foot_shadow.shader=preload("res://game/view/shaders/contact.gdshader")
    foot_shadow.render_priority=3
    player=create("hero",4)
    var pink:=ShaderMaterial.new();pink.shader=preload("res://game/view/shaders/weld.gdshader");pink.render_priority=10
    pink.set_shader_parameter("charge",.62)
    for i:int in 2:
        var q:=MeshInstance3D.new();var mesh:=QuadMesh.new();mesh.size=Vector2(.94,.82) if i==0 else Vector2(1.70,.30)
        q.mesh=mesh;q.material_override=pink
        stage.add_child(q)
        if i==0:glow=q
        else:pool=q
    for i:int in 2:
        var blade:=forms.piece(stage,"petal",Vector3.ZERO,Vector3(.1,.42,.12),palette.material("honey",5))
        blade.visible=false;blade_parts.append(blade)

func create(id:String,band:int)->Dictionary:
    var spec:Dictionary=palette.art.actors.get(id,{})
    var root:=Node3D.new();stage.add_child(root)
    if spec.is_empty():push_error("No character rig in manifest: "+id);return {"root":root,"rig":{},"meta":{}}
    var rig_root:=palette.model(str(spec.model),band,true);root.add_child(rig_root)
    var selection:=Palette.joints(rig_root)
    var rest:Dictionary={}
    for k:String in selection:
        var n:=selection[k] as Node3D
        rest[k]=n.position
    var contact:=MeshInstance3D.new();var contact_mesh:=QuadMesh.new()
    contact_mesh.size=Vector2(1.,.14);contact.mesh=contact_mesh;contact.material_override=foot_shadow
    contact.position=Vector3(0,.0,.75);root.add_child(contact)
    return {"root":root,"shadow":contact,"model":rig_root,"rig":selection,"rest":rest,"meta":spec,"face":1.,"target_face":1.,"width":1.,"signature":"","tell":null}

func turn(r:Dictionary,k:String,v:float)->void:
    var n:=r.get(k) as Node3D
    if n:n.rotation.z=v

func mirror(group:Dictionary,wanted:float,dt:float)->void:
    var target:=1. if wanted>=0. else -1.
    var root:=group.model as Node3D
    if target!=float(group.target_face):
        group.target_face=target;group.width=.42
    group.width=move_toward(float(group.width),1.,dt*7.5)
    root.scale.x=float(group.width)*target
    root.rotation.y=(1.-float(group.width))*.28*target

func leg(rig:Dictionary,rest:Dictionary,side:String,forward:float,lift:float)->void:
    var hip_name:="hip_"+side;var knee_name:="knee_"+side;var foot_name:="foot_"+side
    var upper:Vector3=rest[knee_name];var lower:Vector3=rest[foot_name]
    var u:=Vector2(upper.x,upper.y);var l:=Vector2(lower.x,lower.y)
    var target:=u+l+Vector2(forward,lift)
    var dist:=clampf(target.length(),abs(u.length()-l.length())+.002,u.length()+l.length()-.001)
    var bend:=-1. if u.cross(l)<0. else 1.
    var off:=acos(clampf((dist*dist+u.length_squared()-l.length_squared())/(2.*dist*u.length()),-1,1))
    var angle:=target.angle()-bend*off
    var k:=acos(clampf((dist*dist-u.length_squared()-l.length_squared())/(2.*u.length()*l.length()),-1,1))*bend
    var a:=angle-u.angle();var b:=k+u.angle()-l.angle()
    turn(rig,hip_name,a);turn(rig,knee_name,b);turn(rig,foot_name,-a-b)

func update_player(info:Dictionary,dt:float)->void:
    var pos:=forms.point(info.get("pos",Vector2.ZERO));var vel:=forms.point(info.get("vel",Vector2.ZERO))
    var pose:=str(info.get("pose","idle"));var pose_time:=float(info.get("pose_time",0.))
    var facing:=float(info.get("facing",1.));var grounded:=bool(info.get("grounded",true))
    var root:=player.root as Node3D;root.position=Vector3(pos.x,pos.y,.11)
    (player.shadow as Node3D).visible=grounded
    mirror(player,facing,dt)
    var rig:Dictionary=player.rig;var rest:Dictionary=player.rest
    if rig.is_empty():return
    if player_ready:walk+=absf(pos.x-last_foot.x)*5.7 if absf(pos.x-last_foot.x)<1.2 else 0.
    player_ready=true;last_foot=pos
    var run:=clampf(absf(vel.x)/4.3,0.,1.) if grounded else 0.
    var air:=0. if grounded else 1.
    var land:=maxf(0.,1.-pose_time/.13) if pose=="land" else 0.
    var w:=sin(walk);var breath:=sin(time*2.8)
    var hips:=rig.pelvis as Node3D
    hips.position=rest.pelvis+Vector3(0.,run*.036*absf(w)-.095*land+.016*breath,0)
    # Continuous stride distance, independent of render FPS; opposed ankles follow two-link IK.
    for side:String in ["L","R"]:
        var swing:=w if side=="L" else -w
        var advance:=run*.28*swing+air*(.10 if side=="R" else -.12)
        var rise:=run*.16*maxf(0.,swing)+air*(.16 if side=="R" else .09)-float(hips.position.y-(rest.pelvis as Vector3).y)
        leg(rig,rest,side,advance,rise)
    var attack:=str(info.get("attack","idle"))
    var aim:=forms.point(info.get("attack_aim",info.get("aim",Vector2(facing,0))) if attack in ["short","extended","charge"] else info.get("aim",Vector2(facing,0))).normalized()
    if aim.length_squared()<.04:aim=Vector2(facing,0)
    var aim_angle:=clampf(atan2(aim.y,aim.x*facing),-1.42,1.42)
    var tick:=int(info.get("attack_ticks",roundi(pose_time*60.)))
    var strike:=clampf(1.-absf(float(tick)-4.)/4.5,0.,1.) if attack=="short" else 0.
    if attack=="extended":strike=clampf(1.-absf(float(tick)-5.)/5.5,0.,1.)
    var draw:=1. if attack=="extended" else (.56 if attack=="charge" else 0.)
    var hurt:=maxf(0.,1.-pose_time/.17) if pose=="hurt" else 0.
    var dash:=1. if pose in ["dash","hook"] else 0.
    turn(rig,"chest",-.13*run-.17*strike-.10*draw-.26*dash+.32*hurt+.024*breath)
    turn(rig,"head",.075*run-.08*air+.13*draw-.14*hurt-.024*breath)
    turn(rig,"shoulder_R",aim_angle*.69+.10*run*w-.22*strike-.16*draw+.26*hurt)
    turn(rig,"elbow_R",aim_angle*.30+.12*draw+.07*strike)
    turn(rig,"shoulder_L",-.38*run*w-.20*air+.33*draw+.20*hurt)
    turn(rig,"elbow_L",-.21*run*w-.18*draw)
    var body:Array=info.get("body",[])
    var mass:=int(info.get("mass",8))
    var occupied:Dictionary={};var blade:Array=[]
    if body.is_empty():
        for i:int in mass:occupied[i]={"slot":i,"id":"body.%02d"%(i+1),"glass":"amber"}
    for pane:Dictionary in body:
        if str(pane.get("kind","body"))=="weapon":blade.append(pane)
        else:occupied[int(pane.get("slot",0))]=pane
    for i:int in 8:
        var petal:=rig["plate_"+str(i)] as Node3D;petal.visible=occupied.has(i)
        if not petal.visible:continue
        var record:Dictionary=occupied[i]
        var stamp:=str(record.get("id",""))+"@"+str(record.get("glass",""))
        if str(highlit.get(i,""))!=stamp:
            color_plate(petal,palette.accent(str(record.get("glass","amber"))),4)
            if body_marks.has(i):(body_marks[i] as Node3D).queue_free()
            body_marks[i]=etches.attach(petal,record.get("glyph",{}),.117,Vector3(0.,0.,.041))
            highlit[i]=stamp
        petal.rotation.z=.026*breath+.053*run*sin(walk+.7*i)+.35*hurt
    var hand:=rig.get("hand_R") as Node3D
    var start:=hand.global_position if hand else root.position+Vector3(0,.83,.14)
    var extent:=float(info.get("attack_reach",2.35))
    for j:int in blade_parts.size():
        var b:=blade_parts[j] as MeshInstance3D;b.visible=j<blade.size()
        if not b.visible:continue
        var rec:Dictionary=blade[j]
        b.material_override=palette.material(palette.accent(str(rec.get("glass","amber"))),5)
        var center:=.33+(extent-.49)*(float(j)+.5)/blade.size()
        b.position=start+Vector3(aim.x,aim.y,0)*center+Vector3(0,0,.06)
        b.rotation.z=aim.angle()-PI*.5;b.scale=Vector3(.12,(extent-.35)/blade.size(),.11)
    glow.position=root.position+Vector3(.015,.87,.23)
    glow.scale=Vector3.ONE*(.93+.035*breath*flash_strength+(8-mass)*.023)
    pool.position=Vector3(pos.x,pos.y+.012,.59);pool.visible=grounded

func color_plate(node:Node,swatch:String,priority:int)->void:
    if node is MeshInstance3D:
        var inst:=node as MeshInstance3D
        if inst.mesh:
            for i:int in inst.mesh.get_surface_count():
                var mat:=inst.mesh.surface_get_material(i)
                if mat and mat.resource_name not in ["brass","lead","bronze","flame","ember","rosemary"]:
                    inst.set_surface_override_material(i,palette.material(swatch,priority,true))
    for n:Node in node.get_children():color_plate(n,swatch,priority)

func actors(list:Array,dt:float)->void:
    var seen:Dictionary={}
    for a:Dictionary in list:
        var id:=str(a.id);var type:=str(a.type);seen[id]=true
        if not cast.has(id):
            var group:=create(type,3);cast[id]=group
            var tell:=Node3D.new();stage.add_child(tell)
            group.tell=tell
            var anatomy:Dictionary=group.rig
            var body_anchor:=anatomy.get(str(group.meta.get("weight","body"))) as Node3D
            if body_anchor and (bool(a.get("boss",false)) or type=="strider"):
                # The moving chest cast and two shoulder seams are attached to the actor's
                # skeleton, not placed on the camera/HUD. Their asymmetric inlay remains
                # visible on both pale furnaces and dark organ pipes.
                var scale0:=.85 if type=="strider" else 1.
                var cast_node:=Node3D.new();body_anchor.add_child(cast_node);group.jewel=cast_node
                cast_node.position=Vector3(0.,.04,.265 if bool(a.get("boss",false)) else .12)
                cast_node.scale=Vector3.ONE*scale0
                forms.piece(cast_node,"petal",Vector3(0.,0.,0.),Vector3(.31,.44,.08),palette.material("char",5),-.14)
                forms.piece(cast_node,"petal",Vector3(-.025,.016,.06),Vector3(.20,.29,.085),palette.material("iris_lit" if type!="last_form" else "ember",5),-.19)
                forms.line(cast_node,Vector3(-.27,.09,-.03),Vector3(-.095,-.055,.052),.042,palette.material("pearl",5))
                forms.line(cast_node,Vector3(.091,-.041,.051),Vector3(.22,.15,-.025),.04,palette.material("brass",5))
            var ring:=forms.circle(tell,Vector3.ZERO,Vector3(.22,.052,.22),palette.material("iris_lit",5))
            group.ring=ring
            group.bite=forms.piece(stage,"petal",Vector3.ZERO,Vector3.ONE,palette.material("rosemary",4))
        var g:Dictionary=cast[id]
        var r:Dictionary=g.rig;if r.is_empty():continue
        var meta:Dictionary=g.meta;var pos:=forms.point(a.pos);var pose:=str(a.pose)
        var t:=float(a.get("progress",0.));var phase:=int(a.get("phase",1))
        var rect:Rect2=a.get("rect",Rect2(pos,Vector2(1.,1.)))
        var bounds:Array=meta.bounds
        var native_h:=maxf(.1,float(bounds[1][1])-float(bounds[0][1]))
        var h:=maxf(.4,rect.size.y)/native_h
        var actor:=g.root as Node3D;actor.position=Vector3(pos.x,pos.y,.08)
        actor.scale=Vector3.ONE*h
        (g.shadow as Node3D).scale=Vector3(clampf(rect.size.x/h,.4,3.8),1.,1.)
        (g.shadow as Node3D).visible=type not in ["moth","weaver"]
        var face:=float(a.get("facing",-1.))*float(meta.facing)
        mirror(g,face,dt)
        var prepare:=smoothstep(0.,.74,t) if pose=="tell" else 0.
        var cut:=sin(t*PI) if pose=="attack" else 0.
        var ring_open:=bool(a.get("seam",false))
        var stagger:=(1.-t) if pose=="hurt" else 0.;var stride:=sin(time*8.6+pos.x*2.) if pose=="walk" else 0.
        var weight:=str(meta.weight);var prep_node:=str(meta.anticipate);var contact:=str(meta.contact)
        var bright:=pose=="tell" or pose=="attack"
        if bright!=bool(g.get("hot_joint",false)):
            var driven:=r.get(contact) as Node3D
            if driven:palette.dress(driven,7 if bright else 3,true)
            g.hot_joint=bright
        var br:=sin(time*(3.3 if phase==2 else 2.6)+pos.x)*.02
        turn(r,weight,br+.09*prepare-.12*cut+.18*stagger)
        turn(r,prep_node,br+.54*prepare-.58*cut+.07*stride)
        if contact!=prep_node:turn(r,contact,-.38*prepare+.65*cut+.1*stagger)
        if type=="mantis":
            turn(r,"upper_L",.33*prepare-.37*cut)
            turn(r,"claw_L",-.34*prepare+.40*cut)
            turn(r,"head",.14*prepare-.16*cut+.20*stagger)
            turn(r,"abdomen",.065*br+.11*prepare)
        for side:String in ["L","R"]:
            if "leg_"+side!=prep_node:turn(r,"leg_"+side,stride*(.30 if side=="L" else -.30))
        animate_signature(type,g,r,prepare,cut,stride,phase)
        var signal_ring:=g.tell as Node3D
        signal_ring.visible=pose=="tell" or ring_open
        var wrist:=r.get(contact) as Node3D
        if wrist:
            signal_ring.position=wrist.global_position+Vector3(0.,0.,.19)
            signal_ring.scale=Vector3.ONE*(.5+.55*h+.22*prepare)
            (g.ring as MeshInstance3D).material_override=palette.material("iris_lit" if pose=="tell" else "seed_blue",5)
        var box:Rect2=a.get("attack_rect",Rect2())
        var bite:=g.bite as MeshInstance3D
        bite.visible=pose=="attack" and box.has_area()
        if bite.visible:
            bite.position=Vector3(box.get_center().x,box.get_center().y,.29)
            bite.scale=Vector3(box.size.x,maxf(.07,minf(box.size.y,.18)),.05)
    for id:String in cast.keys():
        if seen.has(id):continue
        var s:Dictionary=cast[id];(s.root as Node3D).queue_free()
        if s.get("tell"):(s.tell as Node3D).queue_free()
        if s.get("bite"):(s.bite as Node3D).queue_free()
        cast.erase(id)


func animate_signature(type:String,g:Dictionary,r:Dictionary,prepare:float,cut:float,stride:float,phase:int)->void:
    var t:=time*(1.15 if phase==2 else 1.)
    if g.has("jewel"):
        var jewel:=g.jewel as Node3D
        jewel.rotation.z=.12*sin(t*4.8)-.25*prepare+.22*cut
        jewel.rotation.y=.08*sin(t*3.1)
    match type:
        "choir","singers":
            var alt:=sin(t*3.8)*.16
            var left:="bowl_0" if type=="choir" else "voice_0"
            var right:="bowl_1" if type=="choir" else "voice_1"
            turn(r,left,-.15+alt-.49*prepare+.69*cut);turn(r,right,.15-alt+.54*prepare-.70*cut)
        "last_form":
            turn(r,"hand_L",-.26+.12*sin(t*2.6)-.62*prepare+.66*cut)
            turn(r,"hand_R",.17-.10*sin(t*2.2)+.55*prepare-.83*cut)
            turn(r,"body",.06*sin(t*2.1)-.15*prepare+.21*cut)
        "strider":
            for j:int in 4:
                turn(r,"leg_"+str(j),.13*sin(t*5.6+j*PI*.52)+stride*.14+(-.24 if j%2==0 else .19)*prepare)
            turn(r,"body",.05*sin(t*4.4)-.12*prepare+.17*cut)
        "restorer":
            for j:int in 5:turn(r,"sleeve_"+str(j),.16*sin(t*2.5+j*.87)+(-.42 if j%2 else .54)*prepare)
        "gardener":
            turn(r,"sickle_L",.09*sin(t*2.3)+.50*prepare-.59*cut)
            turn(r,"head",.045*sin(t*1.67)+.10*prepare-.14*cut)
        "moth":
            turn(r,"wing_L",.22+.46*sin(t*8.6)-.22*prepare);turn(r,"wing_R",-.18-.42*sin(t*8.6)+.29*prepare)
        "ferryman":
            turn(r,"head",-.055+.07*sin(t*2.)+.13*prepare);turn(r,"keel",.09*sin(t*1.66)-.21*cut)
