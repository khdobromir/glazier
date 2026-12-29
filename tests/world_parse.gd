extends SceneTree
const RoomRuntime = preload("res://game/world/runtime.gd")
func _initialize() -> void:
	var w=RoomRuntime.load_world();var r=RoomRuntime.new();r.configure(w)
	if w.get("rooms",[]).size()!=47:quit(1);return
	var n=0
	for room in w.rooms:
		r.enter(room,{})
		r.step(Vector2(4,0),Rect2(3.7,0,.6,1.45),[],1./60)
		var data=r.view()
		if data.has("actors"):n+=1
	print("Production room loader + one fixed tick: ",n," rooms.")
	quit(0 if n==47 else 1)
