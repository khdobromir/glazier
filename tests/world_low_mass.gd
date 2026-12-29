extends SceneTree
# Standard controller input, on both authored optional gauge surfaces.
# Each individual fixture begins at a legal marked start, not a campaign route.
const R=preload("res://game/world/runtime.gd")
const P=preload("res://game/player/controller.gd")
func _initialize() -> void:
	var w=R.load_world();var world=R.new();world.configure(w)
	var failures=[]
	for room in w.rooms:
		if room.boss!=null:
			world.enter(room,{})
			var blocking:Array[Rect2]=world.solids().duplicate()
			blocking.append_array(world.one_ways())
			var probe=P.new()
			if not probe.can_stand(R._v(room.checkpoint),8,blocking):
				failures.append([room.id,"boss checkpoint has no full-body clearance"])
			for reserve in room.stock:
				if not probe.can_stand(R._v(reserve.at),8,blocking):
					failures.append([reserve.id,"finite reserve is under inaccessible slab"])
			for f in room.features:
				if f.kind=="ending_socket" and f.action=="transfer":
					if not probe.can_stand(R._v(f.at),1,blocking):
						failures.append([f.id,"flame cannot assemble in authored end socket"])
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
