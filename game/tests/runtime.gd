extends SceneTree
# Exercise the actual scene without changing the driver's saved preferences.
var failures:=0

func check(ok:bool,description:String):
	print("PASS " if ok else "FAIL ",description)
	if not ok:failures+=1

func _initialize():
	run.call_deferred()

func run():
	var baseline=AudioServer.get_bus_effect_count(0)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.testing=true
	var cfg=ConfigFile.new()
	cfg.set_value("garage","paint",9999)
	cfg.set_value("garage","rim",-3)
	cfg.set_value("garage","wing","wrong")
	cfg.set_value("settings","muted","invalid")
	cfg.set_value("network","port",[])
	game.load_preferences(cfg)
	check(game.driver.paint==5 and game.driver.rim==0 and game.driver.wing==0 and game.port=="7250" and not game.muted,"Malformed preferences recover")
	game.mixer.muted=false
	var music=game.radio
	music.level=2
	music.set_mix(false)
	check(music.playing and music.stream.get_length()>89,"Built-in music playback")
	music._process(1.)
	check(is_equal_approx(music.volume_db,-17.),"Music starts at the quieter On level")
	music.level=1
	music._process(1.)
	check(is_equal_approx(music.volume_db,-24.),"Soft music stays quieter than On")
	music.advance()
	check(music.title=="Night Signal" and music.stream.get_length()>95,"Next song")
	music.drop(PackedStringArray([ProjectSettings.globalize_path("res://assets/music/CopperCoast.mp3"),ProjectSettings.globalize_path("res://assets/fx/count.wav")]))
	check(music.title=="CopperCoast" and music.playing,"Local MP3 playlist")
	music.advance()
	check(music.title=="count" and music.playing,"Local WAV playback")
	music.level=0
	music.set_mix(false)
	check(music.stream_paused,"Independent music mute")
	music.stop()
	game.world.detail(true)
	game.solo()
	game.room.map=2
	game.room.start()
	var sim=game.room.battle
	var world=game.world
	var model=world.models[1]
	game._process(0.)
	var row=game.hud.scores[0]
	check(row.player.text==game.room.roster[1].name and row.count.text=="0","Local name and knockouts use separate columns")
	var shadow=model.car.find_child("Shadow",true,false)
	check(shadow!=null and shadow.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and shadow.mesh.get_faces().size()<=3000,"Dedicated car shadow at most 1000 triangles")
	check(model.wheels.size()==4 and model.shell!=null and not model.lenses.is_empty(),"Wheel pivots, shell and brake lenses")
	check(world.level.find_child("rock_detail",true,false).visible,"High detail rock batch visible")
	check(world.camera.environment.adjustment_color_correction!=null and world.light.shadow_enabled,"Grading and dynamic shadows on High")
	sim.tick=101
	sim.cars[1].power=sim.ROCKET
	game.pause_menu()
	game.toggle_video()
	check(not world.level.find_child("rock_detail",true,false).visible,"Low culls rock batch")
	check(not world.quality and not world.light.shadow_enabled and world.models[1].tail==null,"Low removes dynamic shadows and rear lights immediately")
	game.toggle_video()
	check(world.models[1].tail!=null and game.room.battle==sim and sim.cars[1].power==sim.ROCKET and sim.tick==101,"High restores lights and preserves the match")
	game.resume()
	var mixer=game.mixer
	mixer.event(["Crash",Vector2(50,30),-1,12.0],1)
	var before=mixer.get_child_count()
	mixer.event(["Crash",Vector2.ZERO,1,12.0],1)
	check(mixer.get_child_count()==before+2,"Remote collision cannot silence both layers of a local impact")
	var key=InputEventKey.new()
	key.keycode=KEY_SPACE
	key.pressed=true
	game._input(key)
	game._physics_process(0.)
	sim.step()
	mixer.update(game.room,.016)
	check(sim.cars[1].power==0 and mixer.flybys.size()==1,"Space triggers rocket and spatial flight sound")
	sim.shots.clear()
	mixer.update(game.room,.016)
	check(mixer.flybys.is_empty(),"Rocket flight sound stops on removal")
	var voices=mixer.get_child_count()
	var top_speed=int(sim.BASE_SPEED)
	var smooth=true
	sim.cars[1].v=0.
	mixer.update(game.room,.2)
	for speed in range(1,top_speed+1)+range(top_speed-1,-1,-1):
		var accelerating=speed>sim.cars[1].v
		sim.cars[1].v=float(speed)
		var previous=mixer.layers.drive.pitch_scale
		mixer.update(game.room,.2)
		var change=mixer.layers.drive.pitch_scale-previous
		if (accelerating and change<=0) or (not accelerating and change>=0):
			smooth=false
	check(smooth and mixer.get_child_count()==voices,"Acceleration and braking change pitch without gear sounds")
	sim.cars[1].power=sim.CHAINSAW
	sim.cars[1].cool=0
	sim.cars[1].v=20.
	for code in [KEY_SHIFT,KEY_D]:
		var press=InputEventKey.new()
		press.keycode=code
		press.pressed=true
		Input.parse_input_event(press)
	Input.flush_buffered_events()
	game._input(key)
	for i in 15:
		game._physics_process(0.)
		sim.step()
		world.update(game.room,.016)
		mixer.update(game.room,.016)
	var live=world.models[1]
	check(live.smoke[0].emitting and live.smoke[1].emitting and sim.cars[1].slip>.2,"Shift plus steering generates tyre smoke")
	check(live.saw.visible and live.saw.rotation.y<0 and mixer.saws.has(1),"Active clockwise chain and spatial motor")
	for code in [KEY_SHIFT,KEY_D]:
		var release=InputEventKey.new()
		release.keycode=code
		Input.parse_input_event(release)
	Input.flush_buffered_events()
	sim.eliminate(1,-1)
	world.update(game.room,.016)
	mixer.update(game.room,.016)
	check(not live.saw.visible and not live.smoke[0].emitting and mixer.saws.is_empty(),"Knockout clears active effects")
	sim.tick=sim.cars[1].dead-1
	sim.step()
	world.update(game.room,.016)
	check(live.shell.material_overlay==live.shimmer and world.models[-1].shell.material_overlay==null,"Blue shimmer is isolated to the respawned car")
	sim.tick=sim.cars[1].protected-1
	world.update(game.room,.016)
	check(live.protected and live.shimmer.get_shader_parameter("seconds_left")>0.,"Shimmer lasts through the final protected tick")
	sim.step()
	world.update(game.room,.016)
	check(live.shell.material_overlay==null and not live.protected,"Original paint returns when protection ends")
	game.toggle_sound()
	check(mixer.muted and is_equal_approx(mixer.rpm,.8) and mixer.motors.is_empty() and not mixer.layers.drive.playing,"Mute stops voices and resets telemetry")
	game.room.leave()
	game.queue_free()
	# Give a busy audio thread time to release stopped voices before exit.
	await create_timer(1.0).timeout
	check(AudioServer.get_bus_effect_count(0)==baseline,"Mixer leaves master effects unchanged on exit")
	print("Runtime failures ",failures)
	quit(failures)
