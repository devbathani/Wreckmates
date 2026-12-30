extends SceneTree
var room=preload("res://src/room.gd").new()
var harness
func _initialize():
	setup.call_deferred()

func setup():
	root.add_child(room)
	harness=preload("res://src/loopback.gd").new(room,self,OS.get_cmdline_user_args())

func _physics_process(_delta):
	if harness:harness.step()
	return false
