extends SceneTree
func _init():
	var failed=false
	for arena in 3:
		var sim=preload("res://src/battle.gd").new(arena,1,[1,-1,-2])
		sim.rng.seed=72
		var bots=preload("res://src/practice.gd").new(sim)
		var collected=0
		var shots=0
		for i in range(3780):
			bots.update(sim)
			sim.step()
			for e in sim.events:
				if e[0].begins_with("Picked up"):collected+=1
				if e[0].ends_with("deployed"):shots+=1
			sim.events.clear()
		print("Arena ",arena," collected ",collected," fired ",shots," scores ",sim.scores)
		if not sim.done or collected<3 or shots<2:failed=true
	quit(int(failed))
