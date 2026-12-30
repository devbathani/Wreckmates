extends Node
# Runtime mix. Loop gain follows telemetry. Reserve voice capacity for the local driver.
var clips={}
var layers={}
var muted=false
var countdown=-1
var last_local_crash=-1000
var last_remote_crash=-1000
var saws={}
var flybys={}
var limiter=AudioEffectLimiter.new()
var rpm=.8
var load_factor=0.0
var motors={}

func _ready():
	for key in ["idle","drive","air","skid","ping","clack","thump","crunch","bang","zap","count","launch","blast","saw","pickup","bump","bump_heavy"]:
		clips[key]=load("res://assets/fx/"+key+".wav")
	for key in ["idle","drive","air","skid"]:
		var player=AudioStreamPlayer.new()
		add_child(player)
		player.stream=clips[key]
		player.volume_db=-70
		layers[key]=player
	limiter.ceiling_db=-1
	AudioServer.add_bus_effect(0,limiter)

func _exit_tree():
	for index in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0,index)==limiter:
			AudioServer.remove_bus_effect(0,index)
			break

func stop():
	for child in get_children():
		child.stop()
		if not layers.values().has(child):child.queue_free()
	motors.clear()
	flybys.clear()
	saws.clear()
	last_local_crash=-1000
	last_remote_crash=-1000
	rpm=.8
	load_factor=0.0
	for layer in layers.values():
		layer.volume_db=-70
		layer.pitch_scale=1.0
	countdown=-1

func play(key:String,db:float=-12,pitch:float=1.0,pos=null):
	if muted or get_child_count()>=(42 if pos==null else 32):return
	var player
	if pos!=null:
		player=AudioStreamPlayer3D.new()
		player.unit_size=12
		player.max_distance=120
		player.position=Vector3(pos.x,1,pos.y)
	else:player=AudioStreamPlayer.new()
	add_child(player)
	player.stream=clips[key]
	player.volume_db=db
	player.pitch_scale=pitch
	player.finished.connect(player.queue_free)
	player.play()

func mix(key:String,db:float,pitch:float,dt:float):
	var player=layers[key]
	if not player.playing:player.play()
	player.volume_db=move_toward(player.volume_db,db,180*dt)
	player.pitch_scale=lerpf(player.pitch_scale,pitch,minf(dt*13,1))

# Keep a spatial wind voice attached to each live rocket. The closing
# velocity controls the pitch so a passing rocket drops in pitch.
func update_flybys(sim,listener):
	if sim.shots.is_empty() and flybys.is_empty():return
	var live={}
	for shot in sim.shots:
		if shot.kind!=sim.ROCKET:continue
		live[shot.id]=true
		if not flybys.has(shot.id):
			var wind=AudioStreamPlayer3D.new()
			wind.stream=clips.air
			wind.unit_size=8
			wind.max_distance=50
			wind.volume_db=-17
			add_child(wind)
			flybys[shot.id]=wind
		var voice=flybys[shot.id]
		var closing=shot.dir.dot(shot.p.direction_to(listener))
		voice.pitch_scale=1.76+.39*closing
		voice.position=Vector3(shot.p.x,.86,shot.p.y)
		if not voice.playing:voice.play()
	for id in flybys.keys():
		if not live.has(id):
			flybys[id].queue_free()
			flybys.erase(id)

func update_saws(sim,dt):
	for id in saws.keys():
		if not sim.cars.has(id) or sim.cars[id].saw<=sim.tick:
			saws[id].queue_free()
			saws.erase(id)
	if sim.tick<0:return
	for id in sim.cars:
		var c=sim.cars[id]
		if c.saw<=sim.tick:continue
		if not saws.has(id):
			var motor=AudioStreamPlayer3D.new()
			motor.stream=clips.saw
			motor.max_distance=45
			motor.unit_size=10
			motor.volume_db=-45
			add_child(motor)
			saws[id]=motor
		var saw=saws[id]
		saw.position=Vector3(c.p.x,.7,c.p.y)
		saw.pitch_scale=2.05+sin(sim.tick*.41)*.06
		saw.volume_db=move_toward(saw.volume_db,-19,dt*130)
		if not saw.playing:saw.play()

func update(room,dt):
	if muted:return
	var sim=room.battle
	var c=sim.cars[room.me]
	var v=absf(c.v)
	var sec=ceili((sim.limit-sim.tick)/60.0)
	if sec<11 and countdown!=sec:
		play("count",-26,.85 if sec>3 else 1.02)
	countdown=sec
	var rev=clampf(v/sim.BASE_SPEED,0,1)
	rpm=lerpf(rpm,.76+.48*rev,minf(1,dt*6))
	var gas=room.local_gas*c.v>0
	load_factor=move_toward(load_factor,1.0 if gas else .0,dt*4)
	var sliding=absf(c.slip)>.12 or (c.v>5 and room.local_gas<0)
	mix("idle",-65 if c.dead else -13-minf(v*.8,20),.93+minf(v/40,.3),dt)
	mix("drive",-65 if c.dead else clampf(-35+v*2.2,-35,-16+load_factor*3),rpm,dt)
	mix("air",-65 if c.dead else minf(-56+v,-30),.64+v*.017,dt)
	mix("skid",-28+absf(c.slip)*9 if sliding and not c.dead else -68,.59+v*.008,dt)
	update_saws(sim,dt)
	update_flybys(sim,c.p)
	for id in motors.keys():
		if not sim.cars.has(id):
			motors[id].queue_free()
			motors.erase(id)
	for id in sim.cars:
		if id==room.me:continue
		var rival=sim.cars[id]
		if not motors.has(id):
			var motor=AudioStreamPlayer3D.new()
			add_child(motor)
			motor.stream=clips.drive
			motor.unit_size=10
			motor.max_distance=85
			motor.play()
			motors[id]=motor
		var m=motors[id]
		m.position=Vector3(rival.p.x,.8,rival.p.y)
		m.volume_db=-70 if rival.dead else -19+minf(absf(rival.v)*.2,5)
		m.pitch_scale=.76+minf(absf(rival.v)*.0145,.48)

func event(info,me):
	var local=info[2]==me
	var pos=null if local else info[1]
	var pitch=randf_range(.94,1.07)
	var label=info[0]
	if label.begins_with("Picked up"):
		play("pickup",-13,1.0,pos)
	elif label.ends_with("deployed"):
		var sample={"Rocket":"launch","Mine":"thump","Chainsaw":"clack"}[label.get_slice(" ",0)]
		play(sample,-9,pitch,pos)
	elif label=="Crash":
		var now=Time.get_ticks_msec()
		if local:
			if now-last_local_crash<95:return
			last_local_crash=now
		else:
			if now-last_remote_crash<95 or now-last_local_crash<95:return
			last_remote_crash=now
		# Rubbing along a wall repeats often, so light contact stays quiet.
		var db=clampf(-17+info[3]*.5,-15,-3)
		play("bump",db,pitch,pos)
		if info[3]>9:play("bump_heavy",db-2,pitch,pos)
	elif label=="FIGHT!":play("count",-18,1.18)
	elif label=="Respawned":
		play("clack",-19,1.15,pos)
		play("ping",-20,.86,pos)
	else:
		if info.size()>3 and info[3]==me:play("count",-19,1.32)
		match label:
			"Wall hit":play("bang",-15,1.22,info[1])
			"Blocked":play("zap",-11,1.44,pos)
			"Mine hit":play("bang",-8,1.28,pos)
			"Knocked out":
				play("blast",-10,pitch,pos)
				play("crunch",-23,pitch*.82,pos)
