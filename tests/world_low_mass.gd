extends SceneTree
# Standard controller input, on both authored optional gauge surfaces.
# Each individual fixture begins at a legal marked start, not a campaign route.
const R=preload("res://game/world/runtime.gd")
const P=preload("res://game/player/controller.gd")
func _initialize() -> void:
	var w=R.load_world();var world=R.new();world.configure(w)
	var failures=[]
	for room in w.rooms:
		if room.id not in ["tide.laundry","garden.herbarium"]:continue
		world.enter(room,{})
		var gauge={}
		for f in room.features:
			if str(f.id).ends_with(".gauge"):gauge=f
		var point=R._v(gauge.at)
		for mass in [1,8]:
			var p=P.new();p.reset(point-Vector2(1.0,0))
			for tick in 78:
				p.step({"move":1.0,"aim":Vector2.RIGHT},world.solids(),world.one_ways(),mass,{})
			var crossed=p.pos.x>point.x+2.85
			if crossed!=(mass==1):failures.append([room.id,mass,point,p.pos])
			print(room.id,": ",mass," pane(s), ground line ends x=",snappedf(p.pos.x,.01)," through=",crossed)
	for f in failures:printerr(f)
	quit(0 if failures.is_empty() else 1)
