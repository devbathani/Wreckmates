extends RefCounted
# Local harness only. Uses the same room as the packaged game.
var room
var tree:SceneTree
var role:int
var phase=0
var started=0
var frames=0
var ticks=0
var picked=false
var first_power=0
var skipped_box=false
var returned=false
var saw_ko=false
var saw_return=false
var shooter=0
var fired=false
var deployed=false
var verified_saw=false
func _init(session,scene:SceneTree,args:PackedStringArray):
	room=session
	tree=scene
	role=int(args[0])
	var port=int(args[1])
	room.profile={"name":"Test"+str(role),"paint":role,"wing":1,"rim":1}
	if role==1:
		room.create("127.0.0.1",port)
		room.map=0
		room.minutes=1
	else:room.join("127.0.0.1:"+str(port))
	started=Time.get_ticks_msec()

func finish(message:String):
	# Stop simulation input and allow deferred frees and the audio thread to drain.
	started=0
	if room.mode!="home":room.leave()
	print("PASS ",message)
	tree.create_timer(.5).timeout.connect(tree.quit)

func check_rematch():
	var sim=room.battle
	if room.epoch!=2 or room.map!=1 or (sim.tick<0 and (sim.cars[room.me].kos!=0 or sim.cars[room.me].losses!=0)):
		printerr("Rematch state mismatch ",role)
		tree.quit(1)
		return
	var driver=sim.cars[shooter]
	if sim.tick<0:
		if role==1:
			driver.p=Vector2(-17,17)
			driver.a=0.0
			driver.v=18.0
			driver.power=sim.CHAINSAW
			sim.cars[1].p=Vector2(-6,17)
		return
	if role==2:
		room.submit(1,1,not deployed,false,true)
		deployed=true
	if not verified_saw and driver.slip>.18 and driver.saw>sim.tick and driver.kos==1 and sim.cars[1].dead:
		verified_saw=true
		print("Rematch synchronized guest drift, rotating chainsaw and knockout")
	if sim.tick>80 and not verified_saw:
		printerr("Check failed: missing guest drift or chainsaw hit ",role)
		tree.quit(1)
		return
	if role==3:
		if sim.tick>=85:finish("client quit during rematch")
	elif sim.cars.size()==2 and room.roster.size()==2:
		if phase==3:
			print("Rematch confirmed on Red Mesa, guest departed")
			phase=4
		if role==1 and sim.tick>150:finish("host saw departure")

func step():
	if not started:return false
	if Time.get_ticks_msec()-started>68000:
		printerr("Timeout ",role," ",room.mode," ",phase," ",ticks)
		tree.quit(1)
	match room.mode:
		"lobby":
			if role!=1 and phase==0:
				room.set_ready.rpc_id(1,true)
				phase=1
			if room.host and room.roster.size()==3 and room.can_start() and phase==0:
				print("Three drivers ready")
				room.start()
				phase=1
			if phase==2:
				if role!=1:
					room.set_ready.rpc_id(1,true)
					phase=3
				elif room.can_start():
					room.map=1
					room.sync_room()
					room.start()
					phase=3
		"battle":
			if phase>=3:
				check_rematch()
				return false
			var r=room.battle
			if r.cars.size()!=3 or room.entrants.size()!=3 or room.minutes!=1:
				printerr("Check failed ",role," phase ",phase," ticks ",ticks," box ",picked," return ",returned," knockout ",saw_ko," respawn ",saw_return)
				tree.quit(1)
				return false
			ticks=r.tick
			for id in r.cars:
				if room.roster[id].paint==2:shooter=id
			if role==1 and ticks<0:
				r.cars[shooter].p=Vector2(-12,0)
				r.cars[shooter].a=0.0
				r.cars[shooter].power=1
				r.cars[1].p=Vector2.ZERO
				for id in r.cars:
					if id!=1 and id!=shooter:r.cars[id].p=r.items[0].p
			if ticks>=0 and ticks<1500 and r.items[0].at==1500:
				for id in r.cars:
					if id==1 or id==shooter:continue
					var collector=r.cars[id]
					if not picked and collector.power>0:
						first_power=collector.power
						picked=true
					# Cross a second live box with a full slot, after the rocket test.
					if role==1 and ticks>=90 and ticks<100:collector.p=r.items[1].p
					if ticks>=110 and ticks<180 and collector.p.distance_to(r.items[1].p)<1.0:
						skipped_box=picked and collector.power==first_power and r.items[1].at==0
			if ticks>=1500 and r.items[0].at==1500:returned=true
			if role==2 and ticks>=10 and not fired:
				room.submit(0,0,true,false)
				room.action.rpc_id(1,room.epoch,room.sequence,true,false)
				fired=true
			else:room.submit(int(ticks>1510),int(ticks>1540),false,false)
			if r.cars[1].dead and r.cars[shooter].kos==1:saw_ko=true
			if saw_ko and not r.cars[1].dead and r.cars[1].hp==100:saw_return=true
			if role==1 and ticks>1610:r.limit=ticks+1
		"results":
			if room.battle.scores.size()!=3 or ticks<500 or not skipped_box or not returned or not saw_return or room.battle.scores[0][0]!=shooter or room.battle.scores[0][1]!=1:
				printerr("Check failed ",role," phase ",phase," ticks ",ticks," box ",picked," skipped ",skipped_box," return ",returned," knockout ",saw_ko," respawn ",saw_return)
				tree.quit(1)
				return false
			if phase!=2:print("RESULTS ",room.battle.scores," held power preserved, second box available, first box returned, knockout + respawn verified")
			phase=2
			if role==1:
				frames+=1
				if frames>60:
					frames=0
					room.rematch()
		"home":
			if role==2 and phase==4 and "Host" in room.error:
				finish("host loss during rematch")
			else:
				printerr("Unexpected exit: ",room.error)
				tree.quit(1)
	return false
