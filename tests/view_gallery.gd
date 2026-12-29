extends SceneTree
# Presentation validation only. Fixtures deliberately use production content, room and actor IDs;
# these frames are not evidence of a playthrough. Actual game/session uses precisely the same view API.
const View=preload("res://game/view/view.gd")
var view:View
var world:Dictionary
var sequence:Array=[]
var i:=0
var frame:=0
var current:Dictionary={}
var output:=""
var gallery:=false
var checks:=0
var failures:=PackedStringArray()
var room_table:Dictionary={}

func flag(key:String,fall:String)->String:
    for arg:String in OS.get_cmdline_user_args():
        if arg.begins_with("--"+key+"="):return arg.substr(key.length()+3)
    return fall

func _initialize()->void:
    call_deferred("_start")

func _start()->void:
    world=JSON.parse_string(FileAccess.get_file_as_string("res://design/world.json")) as Dictionary
    for r:Dictionary in world.rooms:room_table[str(r.id)]=r
    view=View.new();root.add_child(view);view.setup(world)
    output=flag("out","")
    gallery=not output.is_empty()
    if gallery:
        DirAccess.make_dir_recursive_absolute(output)
        sequence=["court.hearth","garden.iris","tide.gallery","choir.bell","white.die","court.bench"]
    else:sequence=room_table.keys()
    view.set_quality(int(flag("quality","1")))
    process_frame.connect(_render)

func verify(test:bool,n:String)->void:
    checks+=1
    if not test:failures.append(n)

func setup_frame()->void:
    var id:=str(sequence[i]);var room:Dictionary=room_table[id];view.enter_room(room)
    var pos:=Vector2(float(room.spawn[0]),float(room.spawn[1]))
    var at:=pos
    if gallery:
        var x:=float(room.size[0])*.29
        if id=="garden.iris":x=5.8
        var floor_y:float=0.
        for j:int in int(room.floorCount):
            var r:Array=room.solids[j]
            if x>=float(r[0]) and x<=float(r[0])+float(r[2]):floor_y=float(r[1])+float(r[3])
        at=Vector2(x,floor_y)
    var body:Array=[]
    for b:Dictionary in world.initialPlates:
        var rec:=b.duplicate();rec.kind="body";body.append(rec)
        if id=="court.bench":break
    var props:Array=[]
    for s:Dictionary in room.stock:
        var p:=s.duplicate();p.kind="loose";p.xy=Vector2(s.at[0],s.at[1]);props.append(p)
    var enemies:Array=[]
    for en:Dictionary in room.encounters:
        var type:=str(en.enemy);var pp:=Vector2(float(en.at[0]),float(en.at[1]))
        var h:float=float(view.palette.art.actors[type].bounds[1][1])
        enemies.append({"id":en.id,"type":type,"pos":pp,"facing":-1.,"pose":"tell","progress":.43,"rect":Rect2(pp-Vector2(.44,0),Vector2(.88,h)),"phase":1})
    if room.boss:
        var type:=str(room.boss.id if room.boss is Dictionary else room.boss)
        if view.palette.art.actors.has(type):
            var pp:=Vector2(float(room.size[0])*.69,0.)
            enemies.append({"id":type,"type":type,"pos":pp,"facing":-1.,"pose":"attack","progress":.28,"boss":true,"rect":Rect2(pp-Vector2(.9,0),Vector2(1.8,2.4)),"phase":2})
    current={"player":{"pos":at,"vel":Vector2.ZERO,"facing":1.,"grounded":true,"pose":"idle","mass":body.size(),"body":body},"actors":enemies,"plates":props,"flags":{},"joints":{}}
    view.render_frame(current,1./60.)
    verify(view.hall.total_width==float(room.size[0]),id+" dimensions")
    verify(view.performers.player.rig.size()>=24,id+" hero rig")
    var chest:=view.performers.player.rig.get("plate_7") as Node3D
    verify(chest!=null and chest.visible==(body.size()==8),id+" plate 7 visible")
    verify(view.performers.cast.size()==enemies.size(),id+" actor instances")
    verify(view.objects.cache.size()==props.size(),id+" prop count")
    verify(view.hall.doors.size()>=1,id+" door marker")
    var xy:=view.screen_to_world(view.camera.unproject_position(Vector3(at.x,at.y,0)))
    verify(at.distance_to(xy)<.003,id+" projection roundtrip")

func _render()->void:
    if frame==0:setup_frame()
    else:view.render_frame(current,1./60.)
    frame+=1
    if frame<(3 if gallery else 2):return
    if gallery:
        await RenderingServer.frame_post_draw
        var img:=root.get_texture().get_image()
        if img==null or img.is_empty():failures.append("empty image")
        else:img.save_png(output.path_join(str(sequence[i])+".png"))
    i+=1;frame=0
    if i<sequence.size():return
    process_frame.disconnect(_render)
    print("VIEW ",checks-failures.size(),"/",checks," checks; ",sequence.size()," room snapshots; failures ",failures)
    view.queue_free()
    quit(0 if failures.is_empty() else 1)
