extends SceneTree
# Test subprocess: interrupt the actual writer at a named publication boundary,
# terminate this process without normal shutdown, and let the parent reload independently.
const Ledger = preload("res://game/core/ledger.gd")
const Store = preload("res://game/core/save_store.gd")

func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size()!=2: quit(90); return
	var l = Ledger.new()
	l.new_game(JSON.parse_string(FileAccess.get_file_as_string("res://design/world.json")))
	var store = Store.new()
	store.configure(args[0],l)
	var state: Dictionary=store.load_bundle()
	if state.status not in ["ok","recovered"]: quit(91); return
	var result: bool=store.save_bundle(state.resume,state.safe,args[1])
	if result: quit(92); return
	# This marker is emitted only after the actual operation has returned a failed durable
	# acknowledgement. No application cleanup, game save, or graceful Godot exit follows.
	print("GLAZIER-CUT:",args[1])
	var signal_result: Error=OS.kill(OS.get_process_id())
	# Reached only if the OS could not terminate this helper.
	printerr("kill unexpectedly returned ",signal_result)
	quit(93)
