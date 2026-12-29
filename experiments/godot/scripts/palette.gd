extends RefCounted

const CAST: Shader = preload("res://shaders/crucible.gdshader")
const METAL: Shader = preload("res://shaders/metal.gdshader")
var swatches: Dictionary = {}
var cache: Dictionary = {}

func _init(path: String) -> void:
    var file := FileAccess.open(path.path_join("materials.json"), FileAccess.READ)
    if file: swatches = JSON.parse_string(file.get_as_text()) as Dictionary

func _distant(id:String)->bool:
    return id.begins_with("fog_") or id in ["haze_blue","quarry","canopy"]

func get_surface(id: String, depth_band: int) -> ShaderMaterial:
    var key := "%s@%s" % [id, depth_band]
    if cache.has(key): return cache[key] as ShaderMaterial
    var swatch: Dictionary = swatches.get(id,{})
    var mat := ShaderMaterial.new()
    var color := Color.from_string(str(swatch.get("srgb","#caab8d")),Color.WHITE)
    var opaque := float(swatch.get("metallic",0)) > .35 or _distant(id) or id in ["flame","ember","rosemary"]
    mat.shader = METAL if opaque else CAST
    mat.set_shader_parameter("tint",color)
    mat.set_shader_parameter("heat",float(swatch.get("emission",0)))
    if opaque: mat.set_shader_parameter("patina",.9 if _distant(id) else .05)
    else:
        mat.set_shader_parameter("chalk",.73 if id in ["opal","pearl"] else .04)
        mat.render_priority=depth_band
    cache[key]=mat
    return mat

func _apply(node: Node, band: int) -> void:
    if node is MeshInstance3D:
        var actor := node as MeshInstance3D
        if actor.mesh:
            for i: int in actor.mesh.get_surface_count():
                var original := actor.mesh.surface_get_material(i)
                if original: actor.set_surface_override_material(i,get_surface(original.resource_name,band))
    for child: Node in node.get_children(): _apply(child,band)

func load_cast(parent: Node3D, directory: String, id: String, band: int) -> Node3D:
    var doc := GLTFDocument.new()
    var state := GLTFState.new()
    var path:=directory.path_join(id+".glb")
    if doc.append_from_file(path,state)!=OK:
        push_error("Could not load cast kit: "+path)
        return null
    var body:=doc.generate_scene(state) as Node3D
    parent.add_child(body)
    _apply(body,band)
    return body
