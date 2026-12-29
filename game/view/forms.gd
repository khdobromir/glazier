extends RefCounted
# A few reusable volumes. These are ornaments/markers; authoritative rectangles
# and first/last collision coordinates always come from the simulation.
var geometries:Dictionary={}

func geom(id:String)->PrimitiveMesh:
    if geometries.has(id):return geometries[id]
    var g:PrimitiveMesh
    match id:
        "rail","disk":
            var m:=CylinderMesh.new()
            m.top_radius=.5;m.bottom_radius=.5;m.height=1.;m.radial_segments=12;m.rings=1;g=m
        "pearl":
            var m:=SphereMesh.new()
            m.radius=.5;m.height=1.;m.radial_segments=14;m.rings=5;g=m
        "petal":
            var m:=PrismMesh.new()
            m.size=Vector3.ONE;m.left_to_right=.22;g=m
        "ring":
            var m:=TorusMesh.new()
            m.inner_radius=.40;m.outer_radius=.5;m.rings=24;m.ring_segments=7;g=m
        _:
            var m:=BoxMesh.new();m.size=Vector3.ONE;g=m
    geometries[id]=g
    return g

func piece(parent:Node3D,id:String,p:Vector3,s:Vector3,mat:Material,angle:=0.)->MeshInstance3D:
    var node:=MeshInstance3D.new();node.mesh=geom(id);node.material_override=mat
    node.position=p;node.scale=s;node.rotation.z=angle
    node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    parent.add_child(node)
    return node

func line(parent:Node3D,a:Vector3,b:Vector3,r:float,mat:Material)->MeshInstance3D:
    var d:=b-a
    return piece(parent,"rail",(a+b)*.5,Vector3(r,d.length(),r),mat,-atan2(d.x,d.y))

func circle(parent:Node3D,p:Vector3,s:Vector3,mat:Material)->MeshInstance3D:
    var n:=piece(parent,"ring",p,s,mat)
    n.rotation.x=PI*.5;return n

func point(v:Variant)->Vector2:
    if v is Vector2:return v
    if v is Array and v.size()>=2:return Vector2(float(v[0]),float(v[1]))
    return Vector2.ZERO
