extends SceneTree
# Repeatable moving benchmark. Runtime settings remain untouched.
var game
func _initialize():
	run.call_deferred()

func _physics_process(_delta):
	if game and game.room.mode=="battle":
		var tick=game.room.battle.tick
		game.room.submit(1, int(tick%210>139)-int(tick%210<30), tick%83==0, false)
	return false

func run():
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	print("BENCH ",RenderingServer.get_video_adapter_name()," ",root.size)
	for high in [true,false]:
		game.high=high
		game.world.detail(high)
		for index in 3:
			if "--low-docks" in OS.get_cmdline_user_args() and (high or index!=2):continue
			game.room.profile={"name":"Bench","paint":0,"rim":0,"wing":0}
			game.room.solo()
			game.room.map=index
			game.room.start()
			var sim=game.room.battle
			sim.rng.seed=72
			sim.tick=0
			while sim.tick<90:await process_frame
			var samples=PackedFloat64Array()
			var calls=0.0
			var primitives=0.0
			var stalled=0
			var prev=game.world.models[1].car.position
			var start=Time.get_ticks_usec()
			var last=start
			while sim.tick<390:
				await process_frame
				if not game.world.models.has(1):
					printerr("Benchmark interrupted before sample completed")
					quit(1)
					return
				var now=Time.get_ticks_usec()
				samples.append((now-last)/1000.0)
				last=now
				calls+=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
				primitives+=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
				var pos=game.world.models[1].car.position
				if prev==pos and absf(sim.cars[1].v)>1:stalled+=1
				prev=pos
			var n=samples.size()
			samples.sort()
			print("BENCH %s %s  %.1f fps  p95 %.2f ms  p99 %.2f ms  %.0f calls  %.0f prim  duplicate moving poses %.1f%%"%[
				"high" if high else "low",sim.MAPS[index],n*1000000.0/(last-start),
				samples[int(n*.95)],samples[int(n*.99)],calls/n,primitives/n,100.0*stalled/n])
			game.room.leave()
			await process_frame
	for i in 12:await process_frame
	quit()
