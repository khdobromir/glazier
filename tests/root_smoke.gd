extends SceneTree
## Main-scene smoke with the normal menu action and InputMap. Run in isolated XDG data.
var errors:=0
func check(c:bool,label:String)->void:
	if not c:
		printerr("FAIL: ",label);errors+=1

func _initialize()->void:
	call_deferred("_run")

func frames(n:int)->void:
	for i:int in range(n):
		await physics_frame
		await process_frame

func press(action:String,n:int=1)->void:
	Input.action_press(action)
	await frames(n)
	Input.action_release(action)
	await frames(2)

func _run()->void:
	var app:Node=load("res://game/main.tscn").instantiate()
	root.add_child(app)
	await frames(10)
	check(app.mode=="menu","menu visible")
	app.ui.action.emit("new",true)
	await frames(4)
	check(app.mode=="game","New starts the same main scene")
	check(app.session.room_id=="court.hearth","starting location")
	check(app.session.ledger.body_count()==8,"eight initial plates")
	check(app.session.save_error.is_empty(),"safe snapshot persisted")
	var old:Vector2=app.session.player.pos
	await press("move_right",40)
	check(app.session.player.pos.x>old.x+1.5,"actual movement input")
	var y:float=app.session.player.pos.y
	await press("jump",10)
	check(app.session.player.pos.y>y+.4,"jump rises visibly")
	await frames(70)
	check(app.session.player.grounded,"jump lands")
	await press("pause")
	check(app.mode=="pause","pause input")
	var ticks:int=app.session.active_ticks
	await frames(20)
	check(app.session.active_ticks==ticks,"pause freezes sim")
	app.ui.action.emit("resume",null)
	await frames(3)
	check(app.mode=="game","resume returns")
	app.session.save()
	check(app.session.save_error.is_empty(),"valid save after play")
	var saved:Dictionary=app.session.load_available()
	check(saved.status=="ok","resume file readable")
	app.ui.action.emit("menu",null)
	await frames(3)
	app.ui.action.emit("continue",null)
	await frames(3)
	check(app.mode=="game","continue actual UI")
	check(app.session.room_id=="court.hearth","resume location")
	app.audio.reset_session()
	OS.delay_msec(150)
	await process_frame
	app.queue_free()
	await frames(5)
	print("ROOT_SMOKE ", "PASS" if errors==0 else "FAIL", " failures=",errors)
	quit(errors)
