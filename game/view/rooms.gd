extends Node3D
const Palette=preload("res://game/view/material_library.gd")
const Forms=preload("res://game/view/forms.gd")
var palette:Palette
var forms:Forms
var world:Dictionary
var room:Dictionary
var style:Dictionary
var looks:Dictionary
var parallax:Dictionary={}
var anchors:Dictionary={}
var doors:Array=[]
var residents:Array=[]
var glints:Array=[]
var sky:MeshInstance3D
var midpoint:=0.
var profile:Dictionary
var prop_catalog:Dictionary
var total_width:=20.
var body_material:ShaderMaterial
var marquetry:=preload("res://game/view/marquetry.gd").new()

func configure(p:Palette,f:Forms,data:Dictionary,source:Dictionary)->void:
    palette=p;forms=f;world=data;room=source
    var region:=str(room.region)
    looks=palette.read_json("res://game/view/looks.json")
    style=looks[region]
    profile=palette.read_json("res://game/view/framing.json").get(str(room.id),{})
    prop_catalog=palette.read_json("res://assets/art/dressing.json").get("rooms",{})
    total_width=float(room.size[0]);midpoint=total_width*.5
    body_material=ShaderMaterial.new()
    body_material.shader=preload("res://game/view/shaders/foundation.gdshader")
    body_material.set_shader_parameter("tint",Color.from_string({"court":"#263836","garden":"#153c44","tide":"#162d42","choir":"#302333","white":"#2c393b"}[region],Color.SLATE_GRAY))
    body_material.set_shader_parameter("fillet",Color.from_string(str(palette.swatches[style.edge].srgb),Color.GOLD))
    add_sky()
    dress_hall(region)
    add_footing(region)
    add_marks()
    decorate_room()
    for link:Dictionary in world.links:
        var is_a:bool=str(link.a)==str(room.id)
        if not is_a and str(link.b)!=str(room.id):continue
        var here:=forms.point(link.atA if is_a else link.atB)
        add_door(here,link)

func add_sky()->void:
    sky=MeshInstance3D.new();var plate:=QuadMesh.new();plate.size=Vector2(maxf(total_width+22.,47.),24.)
    var shader:=ShaderMaterial.new();shader.shader=preload("res://game/view/shaders/atmosphere.gdshader")
    for pair:Array in [["low","low"],["high","high"],["shaft","shaft"]]:
        shader.set_shader_parameter(pair[0],Color.from_string(style[pair[1]],Color.WHITE))
    shader.set_shader_parameter("offset",float(profile.get("shaft",0.)))
    var key:=str(room.region)
    var zone:Vector2={"court":Vector2(0,0),"garden":Vector2(1,0),"tide":Vector2(0,1),"choir":Vector2(1,1),"white":Vector2(0,2)}[key]
    if str(room.id)=="white.veranda":zone=Vector2(1,2)
    shader.set_shader_parameter("panel",zone)
    shader.set_shader_parameter("horizon_atlas",preload("res://game/view/pigment/horizons.webp"))
    shader.set_shader_parameter("window_shift",float(profile.get("shift",0.))*.035)
    sky.position=Vector3(midpoint,4.,-16.);sky.mesh=plate;sky.material_override=shader;add_child(sky)

func dress_hall(region:String)->void:
    var is_iris:=str(room.id)=="garden.iris"
    var spec:Dictionary=palette.art.regions[region]
    var architecture:=palette.model("greenhouse" if is_iris else str(spec.backdrop),-4,false)
    add_child(architecture)
    var horizon:=float(profile.get("lift",0.))
    architecture.position=Vector3(midpoint+float(profile.get("shift",0.)),-2.72+horizon,-.16)
    var scale_x:=float(profile.get("span",maxf(1.0,total_width/20.)))
    architecture.scale=Vector3(scale_x,float(profile.get("tall",1.)),1.)
    for c:Node in architecture.find_children("*","Node3D",true,false):
        var node:=c as Node3D
        var label:=str(node.name)
        if label=="far_horizon" and region in ["court","white"]:
            # The painted distant neighborhood replaces the cloned silhouette row.
            node.visible=false;continue
        if key_alcove(label,region):
            node.position.y-=.50;node.position.z-=1.65;node.scale=Vector3(.88,.81,1.)
        if label=="mid_landmark" and region=="tide":
            node.position.y+=.70;node.position.z-=1.
            wash_back(node,.50)
        if label=="mid_landmark" and region=="choir":wash_back(node,.59)
        if is_iris and (label in ["platform_L","platform_R","crack"]):
            node.visible=false # aligned working shelves are reinstated below, on the true collider.
        elif label.begins_with("far_") or label.begins_with("mid_") or label.begins_with("garden_"):
            var factor:=.53 if label.begins_with("far_") else (.27 if label.begins_with("mid_") else .09)
            parallax[node]=[node.position,factor/scale_x]

func key_alcove(label:String,region:String)->bool:
    return label=="mid_landmark" and region=="court"

func wash_back(n:Node3D,amount:float)->void:
    # Distant machinery is scenery: reduce its highlights instead of weakening the lit playing edge.
    var stack:Array[Node]=[n]
    while not stack.is_empty():
        var node:=stack.pop_back() as Node
        for child:Node in node.get_children():stack.append(child)
        if node is MeshInstance3D:
            var obj:=node as MeshInstance3D
            if not obj.mesh:continue
            for i:int in obj.mesh.get_surface_count():
                var mat:=obj.get_surface_override_material(i) as ShaderMaterial
                if mat:
                    var copy:=mat.duplicate() as ShaderMaterial
                    var c:Color=mat.get_shader_parameter("tint")
                    copy.set_shader_parameter("tint",c.darkened(1.-amount))
                    obj.set_surface_override_material(i,copy)
    
func add_footing(region:String)->void:
    var spec:Dictionary=palette.art.regions[region]
    var tread:=str(spec.tread)
    var solids:Array=room.solids
    var count:=int(room.floorCount)
    for i:int in solids.size():
        var d:Array=solids[i];var r:=Rect2(float(d[0]),float(d[1]),float(d[2]),float(d[3]))
        var top:=r.end.y;var x:=r.get_center().x
        if str(room.id)=="garden.iris" and (i==0 or i==count-1):
            # Fit the LEFT / RIGHT shelf individually. Its front rim (model y=3) maps to collider.top.
            var source:=palette.model("greenhouse",-2,true)
            var half:=source.find_child("platform_L" if i==0 else "platform_R",true,false) as Node3D
            if half:
                half.owner=null
                half.get_parent().remove_child(half)
                add_child(half)
                var sx:=r.size.x/(10.55-2.5)
                half.scale=Vector3(sx,1.,1.)
                half.position=Vector3(x-(-6.525 if i==0 else 6.525)*sx,top-3.,0)
                if i==count-1:
                    var seam:=source.find_child("crack",true,false) as Node3D
                    if seam:
                        seam.owner=null
                        seam.get_parent().remove_child(seam);add_child(seam)
                        seam.position=half.position;seam.scale=half.scale
            source.free()
        else:
            tile_tread(tread,r,i>=count)
        if i<count:
            var h:=maxf(.08,r.size.y-.22)
            forms.piece(self,"box",Vector3(x,top-.24-h*.5,-.35),Vector3(r.size.x,h,.33),body_material)
            if not (str(room.id)=="garden.iris" and (i==0 or i==count-1)):
                marquetry.face(self,region,r,i+absi(str(room.id).hash()%53))
            if r.size.x>1.3 and palette.quality>0:
                var n:=maxi(1,ceili(r.size.x/2.9))
                for j:int in n:
                    var cx:=r.position.x+(j+.53)*r.size.x/n
                    var dep:=minf(h*.88+.28,1.56)
                    var dx:=.24 if j%2==0 else -.24
                    var mat:=palette.material(style.trim,-2,false)
                    forms.line(self,Vector3(cx-dx,top-.29,-.13),Vector3(cx+dx,top-dep,-.11),.045,mat)
                    if j%2==0 and r.size.x>3.5:
                        forms.line(self,Vector3(cx+dx,top-dep,-.11),Vector3(cx+.54*signf(dx),top-.38,-.13),.033,mat)
                        forms.piece(self,"pearl",Vector3(cx+dx,top-dep,-.075),Vector3(.09,.09,.058),mat)

    marquetry.finish(self)

func tile_tread(id:String,r:Rect2,suspended:bool)->void:
    var pieces:=maxi(1,ceili(r.size.x/(3.8 if suspended else 4.8)))
    var length:=r.size.x/pieces
    for i:int in pieces:
        var t:=palette.model(id,1,true)
        t.position=Vector3(r.position.x+(i+.5)*length,r.end.y,0.)
        t.scale=Vector3(length/2.,.40 if suspended else .80,1.)
        add_child(t)

func add_door(at:Vector2,spec:Dictionary)->void:
    var post:=Node3D.new();add_child(post);post.position=Vector3(at.x,at.y,-.35)
    var metal:=palette.material(style.trim,-1,false)
    var m:=palette.material("opal",1)
    var tip:=palette.material(style.edge,1)
    var secret:=bool(spec.get("secret",false))
    var s:=.76 if secret else 1.
    var side:=1. if at.x<midpoint else -1.
    # An offset pair of staffs marks the doorway in profile. There is NO foreground wall over an exit.
    for j:int in 2:
        var x:=side*(.35+.19*j)
        forms.piece(post,"rail",Vector3(x,.66*s,-.30-j*.10),Vector3(.058,1.33*s,.061),metal)
    forms.line(post,Vector3(side*.35,1.32*s,-.3),Vector3(-side*.28,1.72*s,-.31),.064,metal)
    var lantern:=forms.piece(post,"petal",Vector3(-side*.28,1.60*s,-.29),Vector3(.25,.32*s,.14),tip)
    forms.circle(post,Vector3(-side*.28,1.64*s,-.31),Vector3(.43,.11,.43),metal)
    var keeper:=forms.piece(post,"rail",Vector3(0.,1.23*s,-.28),Vector3(.18,.05,.12),m,-.58*side)
    doors.append({"spec":spec,"light":lantern,"bar":keeper})

func add_marks()->void:
    if room.checkpoint!=null:
        var p:=forms.point(room.checkpoint)
        var hearth:=Node3D.new();hearth.position=Vector3(p.x,p.y,-.23);add_child(hearth)
        forms.piece(hearth,"disk",Vector3(0,.15,0),Vector3(.75,.24,.46),palette.material("bronze",-1))
        forms.piece(hearth,"disk",Vector3(0,.29,0),Vector3(.61,.07,.45),palette.material("brass",-1))
        var flame:=forms.piece(hearth,"petal",Vector3(0,.45,.04),Vector3(.26,.41,.19),palette.material("flame",2),-.18)
        glints.append({"node":flame,"pos":flame.position,"phase":p.x})
    for f:Dictionary in room.features:
        var pos:=forms.point(f.get("at",[]));var kind:=str(f.kind)
        if kind=="moving_platform":continue
        var n:=Node3D.new();n.position=Vector3(pos.x,pos.y,-.18);add_child(n)
        if kind=="npc":
            var id:=str(f.npc); var entry:Dictionary=palette.art.actors[id]
            var model:=palette.model(entry.model,1);n.add_child(model)
            residents.append({"rig":palette.joints(model),"entry":entry,"seed":pos.x});continue
        var m:=palette.material(style.trim,1)
        var lit:=palette.material(style.edge,1)
        match kind:
            "weld_anchor":
                # Paired open jaws: unlike a closed brass handle, the two teeth and the gap
                # show exactly where a horizontal piece can be fused to the edge.
                for side:float in [-1.,1.]:
                    var grip:=palette.material("opal",5)
                    forms.line(n,Vector3(.24*side,-.13,.37),Vector3(.17*side,.026,.40),.048,m)
                    forms.line(n,Vector3(.17*side,.026,.40),Vector3(.063*side,.06,.42),.046,grip)
                    forms.line(n,Vector3(.20*side,-.10,.38),Vector3(.10*side,-.075,.39),.035,lit)
                forms.piece(n,"pearl",Vector3(0.,-.055,.43),Vector3(.075,.072,.054),palette.material("ember",5))
            "draw_hook","flame_socket","heat_seam","route_joint":
                forms.circle(n,Vector3(0,0,.39),Vector3(.52,.11,.52),m)
                forms.piece(n,"pearl",Vector3(0,0,.4),Vector3(.17,.18,.12),palette.material("flame" if kind=="flame_socket" else "opal",3))
                if kind=="draw_hook":forms.line(n,Vector3(0,.20,.29),Vector3(.32,.68,.22),.042,m)
            "suspension":
                forms.line(n,Vector3(.04,1.38,.22),Vector3(0,-.12,.22),.030,m)
                forms.piece(n,"petal",Vector3(0,-.18,.22),Vector3(.25,.39,.07),lit)
            "pit_collector":
                forms.piece(n,"rail",Vector3(0,.085,.20),Vector3(.72,.15,.4),m)
                forms.circle(n,Vector3(0,.25,.07),Vector3(.57,.10,.53),lit)
            "ending_socket","gift_fixture","gift_view":
                forms.piece(n,"disk",Vector3(0,.17,0),Vector3(.88,.34,.47),m)
                forms.circle(n,Vector3(0,.63,0),Vector3(.83,.11,.83),lit)
            "inscription","landmark":
                forms.piece(n,"petal",Vector3(.04,.31,-.26),Vector3(.33,.64,.14),m)
        anchors[str(f.id)]=n
    for g:Dictionary in room.grants:
        var at:=forms.point(g.get("at",[]))
        var socket:=Node3D.new();socket.position=Vector3(at.x,at.y+.53,-.03);add_child(socket)
        forms.circle(socket,Vector3.ZERO,Vector3(.40,.10,.40),palette.material("brass",1))
        forms.piece(socket,"petal",Vector3(0,0,.03),Vector3(.14,.26,.09),palette.material("flame",3))
        anchors[str(g.get("flag",g.id))]=socket

func decorate_room()->void:
    for spec:Dictionary in prop_catalog.get(str(room.id),[]):
        var stem:=str(palette.art.get("props",{}).get(str(spec.prop),""))
        if stem.is_empty():continue
        var n:=palette.model(stem,0,false)
        var x:=float(spec.x)*total_width
        var nearest:=INF;var top:=0.
        for i:int in int(room.floorCount):
            var r:Array=room.solids[i]
            var dist:=absf(x-clampf(x,float(r[0]),float(r[0])+float(r[2])))
            if dist<nearest:
                nearest=dist;top=float(r[1])+float(r[3])
        n.position=Vector3(x,top+float(spec.yOffset),float(spec.z))
        n.scale=Vector3.ONE*float(spec.scale)
        add_child(n)

func animate(camera_x:float,t:float,flags:Dictionary,joints:Dictionary) ->void:
    sky.position.x=midpoint+(camera_x-midpoint)*.70
    for node:Node3D in parallax:
        var lane:Array=parallax[node]
        node.position.x=(lane[0] as Vector3).x+(camera_x-midpoint)*float(lane[1])
    for info:Dictionary in glints:
        var n:=info.node as Node3D
        n.rotation.z=-.16+.08*sin(t*4.8+float(info.phase))
    for resident:Dictionary in residents:
        var d:Dictionary=resident.rig;var e:Dictionary=resident.entry
        var wrist:=d.get(e.anticipate) as Node3D
        if wrist:wrist.rotation.z=.23*sin(t*1.38+resident.seed)
        var head:=d.get("head") as Node3D
        if head:head.rotation.z=.055*sin(t*.71+resident.seed)
    for d:Dictionary in doors:
        var open:=true
        for need:Variant in (d.spec as Dictionary).get("requires",[]):
            if not flags.has(str(need)):open=false
        (d.bar as Node3D).visible=not open
        (d.light as Node3D).rotation.z=(t*.35 if open else .78)
    for key:String in anchors:
        (anchors[key] as Node3D).visible=not (joints.has(key) or flags.has(key))
