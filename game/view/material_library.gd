extends RefCounted
# GLBs are imported as PackedScenes for an offline export. A raw-GLB fallback also
# supports opening a fresh source tree before running the editor import command.
const ROOT := "res://assets/art/generated/"
const CAST=preload("res://game/view/shaders/crucible.gdshader")
const SOLID_CAST=preload("res://game/view/shaders/body_cast.gdshader")
const METAL=preload("res://game/view/shaders/metal.gdshader")
var art:Dictionary
var swatches:Dictionary
var models:Dictionary={}
var materials:Dictionary={}
var quality:=1
var silhouette:ShaderMaterial
var floor_materials:Array[ShaderMaterial]=[]
var fire:=Vector2(-200,-200)

func read_json(path:String)->Dictionary:
    var file:=FileAccess.open(path,FileAccess.READ)
    if not file:return {}
    return JSON.parse_string(file.get_as_text()) as Dictionary

func _init()->void:
    art=read_json("res://assets/art/manifest.json")
    swatches=read_json(ROOT+"materials.json")

func material(id:String,band:int=2,glass:bool=true)->ShaderMaterial:
    var key:="%s/%d/%d/%d"%[id,band,int(glass),quality]
    if materials.has(key):return materials[key]
    var desc:Dictionary=swatches.get(id,{})
    var color:=Color.from_string(str(desc.get("srgb","#dda657")),Color.WHITE)
    var matte:=id.begins_with("fog_") or id in ["haze_blue","quarry","canopy"]
    var opaque:=matte or float(desc.get("metallic",0))>.35 or id in ["flame","ember","rosemary"]
    var m:=ShaderMaterial.new()
    var refract:=glass and not opaque and quality>0 and (band>=1 or quality>=2)
    m.shader=METAL if opaque else (CAST if refract else SOLID_CAST)
    m.set_shader_parameter("tint",color);m.set_shader_parameter("heat",float(desc.get("emission",0)))
    if band in [3,7]:
        m.set_shader_parameter("actor_rim",.96)
        if band==7:m.set_shader_parameter("heat",.13+float(desc.get("emission",0)))
        if quality>0 and not opaque:
            if not silhouette:
                silhouette=ShaderMaterial.new()
                silhouette.shader=preload("res://game/view/shaders/edge.gdshader")
            m.next_pass=silhouette
    if opaque:m.set_shader_parameter("patina",.90 if matte else .04)
    else:
        m.set_shader_parameter("chalk",.75 if id in ["opal","pearl"] else .035)
        if refract:m.render_priority=band
    if not opaque and band==1:
        m.set_shader_parameter("fire_position",fire);floor_materials.append(m)
    materials[key]=m
    return m

func light_at(pos:Vector2)->bool:
    if pos.distance_squared_to(fire)<.0025:return false
    fire=pos
    for m:ShaderMaterial in floor_materials:m.set_shader_parameter("fire_position",fire)
    return true

func dress(node:Node,band:int,glass:bool=true)->void:
    if node is MeshInstance3D:
        var object:=node as MeshInstance3D
        if object.mesh:
            for i:int in object.mesh.get_surface_count():
                var original:=object.mesh.surface_get_material(i)
                if original:object.set_surface_override_material(i,material(original.resource_name,band,glass))
    for child:Node in node.get_children():dress(child,band,glass)

func model(id:String,band:int=2,glass:bool=true)->Node3D:
    var path:=ROOT+id+".glb"
    var instance:Node3D
    if not models.has(id):
        var packed:PackedScene
        if ResourceLoader.exists(path,"PackedScene"):packed=load(path) as PackedScene
        if not packed and FileAccess.file_exists(path):
            var doc:=GLTFDocument.new()
            var state:=GLTFState.new()
            if doc.append_from_file(path,state)==OK:
                var source:=doc.generate_scene(state)
                packed=PackedScene.new()
                packed.pack(source)
                source.free()
        if not packed:push_error("Missing glass cast: "+path)
        models[id]=packed
    var template:=models[id] as PackedScene
    if template:
        instance=template.instantiate() as Node3D
        dress(instance,band,glass)
    else:instance=Node3D.new() # Error has already been reported: leave the rest of the room playable.
    return instance

static func joints(node:Node3D)->Dictionary:
    var dict:Dictionary={}
    for c:Node in node.find_children("*","Node3D",true,false):dict[str(c.name)]=c
    return dict

func accent(glass:String)->String:
    return {"amber":"amber_cast","copper":"honey","emerald":"jade_cast","jade":"jade_cast","cobalt":"cobalt_cast","ruby":"ruby_cast","opal":"opal","clear":"pearl","amethyst":"amethyst","white":"opal"}.get(glass,"honey")
