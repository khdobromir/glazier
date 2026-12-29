extends RefCounted
# Build the lapidary face of ONE run of floor. Each room uses one batched mesh
# per colour, not separate transparent primitives for every facet.
var batches:Dictionary={}
var materials:Dictionary={}
const SHADER=preload("res://game/view/shaders/marquetry.gdshader")

func surface(name:String,swatch:Color,accent:Color)->void:
    if materials.has(name):return
    var m:=ShaderMaterial.new();m.shader=SHADER
    m.set_shader_parameter("jewel",swatch);m.set_shader_parameter("glow_tint",accent)
    materials[name]=m

func ring_vertex(x:float,y:float,w:float,h:float,sub:Vector2,ring:int,id:int)->Array:
    var inset:float=[1.,.945,.84,.30,.0][ring]
    var z:float=[-.108,-.052,-.015,.043,.057][ring]
    var centered:=sub*inset
    var pos:=Vector3(x+centered.x*w*.5,y+centered.y*h*.5,z+.013*cos(id*1.6+sub.x*1.9+sub.y*.4))
    var slope:float=[1.95,1.05,.34,.21,.08][ring]
    var norm:=Vector3(centered.x*slope+.12*sin(id*2.7),centered.y*slope+.14*cos(id*1.8),1.).normalized()
    var uv:=centered*.5+Vector2(.5,.5)
    var depth:float=[.04,.24,.89,.93,1.][ring]
    return [pos,norm,uv,Color(1.,1.,1.,depth)]

func tri(st:SurfaceTool,a:Array,b:Array,c:Array)->void:
    for vert:Array in [a,c,b]:
        st.set_normal(vert[1]);st.set_uv(vert[2]);st.set_color(vert[3]);st.add_vertex(vert[0])

func slab(key:String,center:Vector2,width:float,height:float,idx:int)->void:
    var st:SurfaceTool
    if not batches.has(key):
        st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);batches[key]=st
    else:st=batches[key]
    var skew:=.11*cos(idx*2.39)
    var cut:=.31+.17*sin(idx*3.55)
    var verts:=[Vector2(-1.+cut,.99),Vector2(.71+skew,1.),Vector2(.97,.70),Vector2(1.,-.66+skew),Vector2(.48+skew,-.97),Vector2(-.65+skew,-1.),Vector2(-.98,-.66),Vector2(-1.,.62+skew)]
    var rings:Array=[]
    for k:int in 5:
        var arr:Array=[]
        for pt:Vector2 in verts:arr.append(ring_vertex(center.x,center.y,width,height,pt,k,idx))
        rings.append(arr)
    for k:int in 3:
        for i:int in verts.size():
            var j:=(i+1)%verts.size()
            tri(st,rings[k][i],rings[k][j],rings[k+1][j]);tri(st,rings[k][i],rings[k+1][j],rings[k+1][i])
    for i:int in verts.size():
        tri(st,rings[3][i],rings[3][(i+1)%verts.size()],rings[4][0])

func face(parent:Node3D,region:String,r:Rect2,seed_index:int)->void:
    if r.size.x<.6 or r.size.y<.65:return
    var choices:Array
    match region:
        "court":choices=["#14555b","#48634f","#aa591d","#23494d","#92501c"]
        "garden":choices=["#15524e","#07565e","#427d70","#9c6829","#214d5f"]
        "tide":choices=["#183863","#277898","#476e83","#274d71","#668d91"]
        "choir":choices=["#481c40","#6a2a3e","#6c3e60","#30263f","#4c365d"]
        _:choices=["#5b7272","#8c9591","#4b5857","#9a8b7b","#5e686b"]
    var hot:=Color.from_string({"court":"#ffaf58","garden":"#70e1dc","tide":"#b3e4ff","choir":"#fd9fb2","white":"#d4ebf3"}.get(region,"#d4ebf3"),Color.WHITE)
    var num:=maxi(1,roundi(r.size.x/1.82));var weights:=PackedFloat32Array();var total:=0.
    for i:int in num:
        var weight:=1.+.26*sin(i*1.78+seed_index);weights.append(weight);total+=weight
    var x:=r.position.x
    for i:int in num:
        var cell_width:=r.size.x*weights[i]/total
        var k:=(i*3+seed_index)%choices.size()
        var name:=region+"_"+str(k)
        surface(name,Color.from_string(choices[k],Color.WHITE),hot)
        var h:=r.size.y-.33-.11*(.5+.5*cos(i*2.77))
        slab(name,Vector2(x+cell_width*.5,r.end.y-.29-h*.5),maxf(.14,cell_width-.076),h,i+seed_index)
        x+=cell_width

func light_at(p:Vector2)->void:
    for m:ShaderMaterial in materials.values():m.set_shader_parameter("fire_position",p)

func finish(parent:Node3D)->void:
    for key:String in batches:
        var st:=batches[key] as SurfaceTool
        var batch:=MeshInstance3D.new();batch.mesh=st.commit();batch.material_override=materials[key]
        batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        parent.add_child(batch)
