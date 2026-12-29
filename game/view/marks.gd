extends RefCounted
# Small fired-in, stable etching. Same vector stamp on the actual chest pane, flying shard
# and later lent material, not a random decoration; one shared mesh per glyph signature.
var meshes:Dictionary={}
var strokes:PackedVector3Array

func line(a:Vector2,b:Vector2,width=.071)->void:
    var n:Vector2=(b-a).orthogonal().normalized()*width*.5
    for v:Vector2 in [a+n,b+n,b-n,a+n,b-n,a-n]:
        strokes.append(Vector3(v.x,v.y,0.))

func path(points:PackedVector2Array,closed:=false)->void:
    for i:int in points.size()-1:line(points[i],points[i+1])
    if closed:line(points[-1],points[0])

func arc(c:Vector2,r:Vector2,start:float,end:float,n:=16)->void:
    var p:=PackedVector2Array()
    for i:int in n+1:
        var a:=lerpf(start,end,float(i)/n);p.append(c+Vector2(cos(a),sin(a))*r)
    path(p)

func stamp(mask:Dictionary)->ArrayMesh:
    var motif:=str(mask.get("motif","seed"));var ct:int=clampi(int(mask.get("notches",1)),1,4)
    var side:=str(mask.get("side",""));var key:="%s/%d/%s"%[motif,ct,side]
    if meshes.has(key):return meshes[key]
    strokes=PackedVector3Array()
    match motif:
        "seed":
            path(PackedVector2Array([Vector2(-.37,-.11),Vector2(-.20,.17),Vector2(.08,.30),Vector2(.36,.20),Vector2(.25,-.13),Vector2(-.12,-.22)]),true)
            line(Vector2(-.26,-.12),Vector2(.24,.18),.045)
        "bubble":arc(Vector2(0,.01),Vector2(.28,.28),0.,TAU);arc(Vector2(-.19,.25),Vector2(.12,.12),0.,TAU,9)
        "diamond":path(PackedVector2Array([Vector2(-.37,.03),Vector2(0,.29),Vector2(.37,.03),Vector2(0,-.25)]),true)
        "arc":arc(Vector2(0,-.13),Vector2(.36,.43),.10,PI-.10,13)
        "groove":line(Vector2(-.34,-.16),Vector2(.31,.28));line(Vector2(-.25,-.28),Vector2(.31,.11),.04)
        "dot":arc(Vector2.ZERO,Vector2(.14,.14),0.,TAU,12);line(Vector2(-.09,0),Vector2(.09,0),.14)
        "cuts":
            for j:int in 3:line(Vector2(-.36+j*.22,-.19),Vector2(-.19+j*.22,.25))
        "crescent":arc(Vector2(.03,.02),Vector2(.30,.27),.65,5.67,18);arc(Vector2(.18,.03),Vector2(.30,.24),1.2,5.10,14)
        _:arc(Vector2.ZERO,Vector2(.25,.25),0.,TAU,6)
    for j:int in ct:
        var x:float=-.34+j*.19 if side!="right" else .34-j*.19
        line(Vector2(x,-.34),Vector2(x+.035,-.44),.06)
    var arrays:=[];arrays.resize(Mesh.ARRAY_MAX)
    var normals:=PackedVector3Array();normals.resize(strokes.size());normals.fill(Vector3.BACK)
    arrays[Mesh.ARRAY_VERTEX]=strokes;arrays[Mesh.ARRAY_NORMAL]=normals
    var g:=ArrayMesh.new();g.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays);meshes[key]=g
    return g

func attach(parent:Node3D,glyph:Dictionary,width:float,local:Vector3)->MeshInstance3D:
    var n:=MeshInstance3D.new();n.mesh=stamp(glyph);n.position=local;n.scale=Vector3.ONE*width
    var m:=StandardMaterial3D.new()
    m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;m.cull_mode=BaseMaterial3D.CULL_DISABLED
    m.albedo_color=Color("#354b48")
    n.material_override=m;n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    parent.add_child(n);return n
