extends SceneTree
# Exercise window close while the results sound is playing.
func _initialize():
	run.call_deferred()

func run():
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.testing=true
	game.mixer.muted=false
	game.solo()
	game.room.start()
	game.room.battle.tick=game.room.battle.limit-1
	await game.room.changed
	await process_frame
	if game.room.mode!="results":
		quit(1)
		return
	game.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	if not game.closing or game.room.mode!="home":
		quit(1)
		return
	print("PASS close during results")
	await create_timer(3).timeout
	printerr("FAIL close timed out")
	quit(1)
