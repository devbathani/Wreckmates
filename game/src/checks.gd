extends Node
# Opt-in checks run against the same scene and input handling as the release.
var game
var args:PackedStringArray

func launch(scene,options):
	game=scene
	args=options
	game.set_physics_process(false)
	var task="capture" if "--capture" in args else "practice_check"
	if args.find("--"+task.replace("_","-"))+1>=args.size():
		get_tree().quit(1)
		return
	call_deferred(task)

var staging=false

func _physics_process(_dt):
	if staging:return
	if game.room.mode!="battle":return
	var tick=game.room.battle.tick
	var turn=0
	if "--practice-check" in args:
		turn=int(tick%240>180)
		if tick==72 or (tick>100 and tick%91==0 and game.room.battle.cars[1].power):
			var key=InputEventKey.new()
			key.keycode=KEY_SPACE
			key.pressed=true
			game._input(key)
	game.room.submit(1,turn,game.fire,false,turn!=0)
	game.fire=false

# Capture the actual viewport.
func capture():
	var path=args[args.find("--capture")+1]
	if "--low" in args:
		game.high=false
		game.world.detail(false)
		game.refresh()
	for stage in ["garage","lobby","pine","mesa","docks","drift","blast","respawn","pause","results","credits"]:
		match stage:
			"lobby":game.solo()
			"pine","mesa","docks":
				game.room.map=["pine","mesa","docks"].find(stage)
				if game.room.mode=="battle":
					game.room.mode="lobby"
					game.refresh()
				game.room.start()
				# Show both the starting position and first uncollected box.
				staging=true
				game.room.battle.tick=0
				for frame in 4:await get_tree().process_frame
				await RenderingServer.frame_post_draw
				if get_viewport().get_texture().get_image().save_png(path+"/"+stage+"-start.png")!=OK:
					get_tree().quit(1)
					return
				staging=false
				game.room.battle.tick=60
			"drift":
				staging=true
				var sim=game.room.battle
				var c=sim.cars[1]
				c.p=Vector2(-16,43)
				c.a=-PI/2
				c.v=23.
				c.power=sim.CHAINSAW
				game.room.submit(1,1,true,false,true)
				for i in 40:await get_tree().physics_frame
				await RenderingServer.frame_post_draw
				if get_viewport().get_texture().get_image().save_png(path+"/drift.png")!=OK or c.saw<=sim.tick or c.slip<.2:
					get_tree().quit(1)
					return
				game.room.set_physics_process(false)
				continue
			"blast":
				var sim=game.room.battle
				var c=sim.cars[1]
				var target=sim.cars[-1]
				target.p=c.p+Vector2.from_angle(c.a-c.slip)*3.25
				target.protected=0
				target.dead=0
				sim.contact()
				for info in sim.events:game.event(info)
				sim.events.clear()
				game.last_hud_tick=-999
				await get_tree().create_timer(.19).timeout
				await RenderingServer.frame_post_draw
				if get_viewport().get_texture().get_image().save_png(path+"/blast.png")!=OK or not target.dead:
					get_tree().quit(1)
					return
				game.room.set_physics_process(true)
				staging=false
				continue
			"respawn":
				var sim=game.room.battle
				sim.eliminate(1,-1)
				sim.tick=sim.cars[1].dead-1
				await get_tree().physics_frame
				for frame in 24:await get_tree().physics_frame
				await RenderingServer.frame_post_draw
				if not game.world.models[1].protected or get_viewport().get_texture().get_image().save_png(path+"/respawn.png")!=OK:
					get_tree().quit(1)
					return
				continue
			"credits":
				game.room.leave()
				game.credits()
			"pause":game.pause_menu()
			"results":
				game.room.battle.tick=game.room.battle.limit-1
				await game.room.changed
		for frame in 40:await get_tree().process_frame
		var start=Time.get_ticks_usec()
		for frame in 80:await get_tree().process_frame
		print(stage," fps ",80000000.0/(Time.get_ticks_usec()-start)," calls ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," primitives ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		await RenderingServer.frame_post_draw
		if get_viewport().get_texture().get_image().save_png(path+"/"+stage+".png")!=OK:
			get_tree().quit(1)
			return
	game.room.leave()
	game.radio.stop()
	game.mixer.stop()
	await get_tree().create_timer(.45).timeout
	get_tree().quit()

# Packaged integration check. Uses real inputs and runs a whole minute of play.
func practice_check():
	var path=args[args.find("--practice-check")+1]
	var recorder=AudioEffectRecord.new()
	AudioServer.add_bus_effect(0,recorder)
	recorder.set_recording_active(true)
	game.solo()
	game.room.minutes=1
	game.room.map=1
	game.room.start()
	game.room.battle.rng.seed=72
	var start=Time.get_ticks_usec()
	var frame=Engine.get_process_frames()
	var armed=false
	var used=false
	var recorded=false
	var hidden=false
	var returned=false
	while game.room.mode=="battle":
		await get_tree().process_frame
		var sim=game.room.battle
		if game.room.mode!="battle":break
		if sim.tick<0:continue
		if sim.tick<72 and sim.cars[1].power>0:armed=true
		if sim.tick>72 and sim.cars[1].cool>sim.tick:used=true
		if sim.items[0].at>sim.tick and not game.world.boxes[0].visible:hidden=true
		if hidden and sim.items[0].at<=sim.tick and game.world.boxes[0].visible:returned=true
		if sim.tick>700 and recorder.is_recording_active():
			recorder.set_recording_active(false)
			var wav=recorder.get_recording()
			if wav:recorded=wav.save_to_wav(path+"/audio-check")==OK and wav.data.size()>10000
	var fps=(Engine.get_process_frames()-frame)*1000000.0/(Time.get_ticks_usec()-start)
	print("Practice fps ",fps," pickup ",armed," hidden ",hidden," returned ",returned," used ",used," scores ",game.room.battle.scores)
	AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
	var passed=recorded and armed and used and hidden and returned and game.room.battle.scores.size()==3
	game.room.rematch()
	passed=passed and game.room.can_start()
	game.room.start()
	passed=passed and game.room.battle.cars[1].kos==0 and game.room.battle.tick<0
	game.room.leave()
	game.mixer.stop()
	game.radio.stop()
	await get_tree().create_timer(.45).timeout
	print("Practice check ", "PASS" if passed else "FAIL")
	get_tree().quit(0 if passed else 1)
