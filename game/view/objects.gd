extends RefCounted
const Palette=preload("res://game/view/material_library.gd")
const Forms=preload("res://game/view/forms.gd")
var stage:Node3D
var palette:Palette
var forms:Forms
var cache:Dictionary={}
var marks:=preload("res://game/view/marks.gd").new()
var bursts:Array=[]
var signatures:Dictionary={}
var time:=0.
var effect_strength:=1.
var tread_name:="tread_garden"

func setup(parent:Node3D,p:Palette,f:Forms,region:String)->void:
    stage=parent;palette=p;forms=f;tread_name=str(palette.art.regions[region].tread)

func update_groups(plates:Array,hazards:Array,moving:Array,events:Array,dt:float)->void:
    time+=dt
    var live:Dictionary={}
    for record:Dictionary in plates:
        var key:="plate/"+str(record.id);live[key]=true
        var item:=ensure_plate(key,record)
        var node:=item.node as Node3D
        var kind:=str(record.kind)
        var pos:=forms.point(record.get("xy",Vector2.ZERO))
        var previous:=item.pos as Vector2
        var trend:=pos-previous
        var moving_now:=kind in ["flight","return","returning"]
        (item.pane as Node3D).visible=kind!="support"
        (item.shelf as Node3D).visible=kind=="support"
        (item.ligature as Node3D).visible=kind=="support"
        node.position=Vector3(pos.x,pos.y+(.13 if kind in ["loose","collector","fixture"] else 0.),.43)
        var pane:=item.pane as Node3D
        pane.rotation.y=.17*sin(time*1.65+float(item.phase))
        if moving_now and trend.length_squared()>.00001:pane.rotation.z=lerp_angle(pane.rotation.z,trend.angle(),.75)
        elif not moving_now:pane.rotation.z=-.18 if kind in ["lodged","carried"] else .05
        if kind=="support":
            var rect:Rect2=record.get("rect",Rect2(pos-Vector2(.58,.10),Vector2(1.16,.20)))
            node.position=Vector3(rect.get_center().x,rect.end.y,.24)
            var deck:=item.shelf as Node3D;deck.scale=Vector3(rect.size.x,rect.size.y,.46)
            deck.position=Vector3(0.,-.5*rect.size.y,0.)
            var joint:=item.ligature as Node3D;joint.position=Vector3(0,-rect.size.y,.04)
        if item.kind!="":
            if kind!=str(item.kind) and kind in ["lodged","support","loose","return"]:
                spark(node.position,5 if kind=="return" else 10,palette.accent(str(record.get("glass","amber"))))
        item.pos=pos;item.kind=kind
    for projectile:Dictionary in hazards:
        var key:="hazard/"+str(projectile.id);live[key]=true
        var root:Node3D
        var kind:=str(projectile.type)
        if not cache.has(key):
            root=Node3D.new();stage.add_child(root)
            if kind=="wave":
                forms.circle(root,Vector3.ZERO,Vector3(1.,.11,.75),palette.material("rosemary",4))
            elif kind=="droplet":
                forms.piece(root,"pearl",Vector3.ZERO,Vector3(.34,.24,.21),palette.material("ember",4))
            else:
                forms.piece(root,"petal",Vector3.ZERO,Vector3(.15,.55,.13),palette.material("opal",4))
            cache[key]={"node":root}
        root=cache[key].node
        var at:=forms.point(projectile.pos);var vel:=forms.point(projectile.vel)
        root.position=Vector3(at.x,at.y,.43)
        root.rotation.z=0. if kind=="wave" else vel.angle()-PI*.5
    for platform:Dictionary in moving:
        var key:="platform/"+str(platform.id);live[key]=true
        var node:Node3D
        if not cache.has(key):
            node=palette.model(tread_name,1,true);stage.add_child(node)
            cache[key]={"node":node}
        node=cache[key].node
        var r:Rect2=platform.rect
        node.position=Vector3(r.get_center().x,r.end.y,.03);node.scale=Vector3(r.size.x*.5,.38,1.)
    for key:String in cache.keys():
        if live.has(key):continue
        (cache[key].node as Node).queue_free();cache.erase(key)
    for event:Dictionary in events:
        var kind:=str(event.get("kind",""))
        if kind=="plate_moved":
            kind=str(event.get("new",""))
            if kind not in ["lodged","support","fixture","body"]:continue
        if kind not in ["cut","welded","conducted","flame_transferred","died","lodged","support","fixture","body","hit","hurt","damage","shatter","enemy_down","boss_down","boss_defeated","weld","split","release","recall_hit","melee_hit","body_hit","death","anchor_broken","plate_lodged","enemy_hit","sculpt","conduct","transfer"]:continue
        if not (event.has("position") or event.has("pos") or event.has("xy")):continue
        var p:=forms.point(event.get("position",event.get("pos",event.get("xy",Vector2.ZERO))))
        var sig:="%s:%s:%s:%s"%[kind,event.get("tick",-1),event.get("id",""),p.snapped(Vector2(.1,.1))]
        if time-float(signatures.get(sig,-9.))<.17:continue
        signatures[sig]=time
        spark(Vector3(p.x,p.y,.46),22 if kind in ["shatter","death","died","boss_defeated","boss_down"] else 8,"ruby_cast" if kind=="hurt" else "honey")
    for sig:String in signatures.keys():
        if time-float(signatures[sig])>1.:signatures.erase(sig)
    for i:int in range(bursts.size()-1,-1,-1):
        var b:Dictionary=bursts[i];var age:=time-float(b.start)
        if age>.58:
            (b.chips as Node).queue_free();bursts.remove_at(i);continue
        var mm:MultiMesh=(b.chips as MultiMeshInstance3D).multimesh
        for j:int in mm.instance_count:
            var a:float=b.angles[j];var size:float=b.sizes[j]*(1.-smoothstep(.26,.58,age))
            var pos:Vector3=b.center+Vector3(cos(a)*age*b.speeds[j],sin(a)*age*b.speeds[j]-4.9*age*age,0.)
            var basis:=Basis(Vector3.FORWARD,a+age*4.9).scaled(Vector3(size*.58,size*1.7,size*.58))
            mm.set_instance_transform(j,Transform3D(basis,pos))

func ensure_plate(key:String,p:Dictionary)->Dictionary:
    if cache.has(key):return cache[key]
    var root:=Node3D.new();stage.add_child(root)
    var shade:=palette.material(palette.accent(str(p.get("glass","amber"))),5)
    var pane:=palette.model("shard",4,true);root.add_child(pane)
    for child:Node in pane.find_children("*","MeshInstance3D",true,false):
        var m:=child as MeshInstance3D
        for i:int in m.mesh.get_surface_count():
            var mat:=m.mesh.surface_get_material(i)
            if mat and mat.resource_name not in ["brass","lead","bronze","ember"]:m.set_surface_override_material(i,shade)
    var glyph:Dictionary=p.get("glyph",{})
    marks.attach(pane,glyph,.43,Vector3(.015,.02,.125))
    var shelf:=forms.piece(root,"box",Vector3.ZERO,Vector3.ONE,shade)
    var foot:=forms.circle(root,Vector3.ZERO,Vector3(.18,.09,.18),palette.material("brass",6))
    var data:Dictionary={"node":root,"pane":pane,"shelf":shelf,"ligature":foot,"kind":"","pos":forms.point(p.get("xy",[])),"phase":float(absi(key.hash())%37)*.13}
    cache[key]=data
    return data

func spark(p:Vector3,count:int,swatch:String)->void:
    if effect_strength<=.01 or bursts.size()>=10:return
    var n:=clampi(roundi(count*effect_strength),2,28)
    var inst:=MultiMeshInstance3D.new();var mm:=MultiMesh.new()
    mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=forms.geom("petal");mm.instance_count=n
    inst.multimesh=mm;inst.material_override=palette.material(swatch,5,false);stage.add_child(inst)
    var angles:=PackedFloat32Array();var scales:=PackedFloat32Array();var speeds:=PackedFloat32Array()
    for i:int in n:
        var s:=float(posmod(i*113+int(p.x*19.),127))/127.
        angles.append(TAU*.62*s+.10);scales.append(.028+.037*s);speeds.append(1.3+2.7*fmod(i*.634+.23,1.))
    bursts.append({"chips":inst,"start":time,"center":p,"angles":angles,"sizes":scales,"speeds":speeds})
