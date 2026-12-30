extends SceneTree
const Battle=preload("res://src/battle.gd")
const Room=preload("res://src/room.gd")
var failures=0

func expect(ok:bool,description:String):
	print("PASS " if ok else "FAIL ",description)
	if not ok:failures+=1

func _init():
	var sim=Battle.new(0,1,[1,2])
	var a=sim.cars[1]
	var b=sim.cars[2]
	a.power=Battle.ROCKET
	sim.input(1,0,0,true,true)
	for i in 180:sim.step()
	expect(a.reset==0 and a.power==Battle.ROCKET,"No reset or weapon actions queued through countdown")
	a.p=Vector2(1,0)
	a.v=15.
	a.slow=sim.tick+100
	sim.input(1,-1,0,false,false)
	for i in 90:sim.step()
	expect(a.v>=-13.0,"Mine speed cap applies in reverse")
	b.p=Vector2(4,0)
	sim.items[0].inside[2]=true
	sim.drop(2)
	expect(not sim.items[0].inside.has(2),"No stale pickup contact after disconnect")
	sim=Battle.new(1,1,[1,2])
	sim.tick=100
	a=sim.cars[1]
	b=sim.cars[2]
	a.p=Vector2(9.99,6)
	a.a=PI/2
	sim.constrain(1,a)
	expect(not sim.blocked(a.p,1.0),"Correct a car pushed inside cover")
	a.p=Vector2(-18,0)
	a.a=0.0
	b.p=Vector2(-15,0)
	a.power=Battle.ROCKET
	sim.activate(1)
	sim.resolve_shots()
	var msg=sim.state()
	var replica=Battle.new(1,1,[1,2])
	var local=replica.cars[1]
	local.erase("v")
	local.v=0.
	replica.receive(msg)
	expect(local.v==a.v and local.kos==1 and local.p==a.p,"Snapshot order independent of dictionary insertion")
	sim=Battle.new(0,1,[1,2])
	sim.tick=10
	a=sim.cars[1]
	b=sim.cars[2]
	a.p=Vector2(-12,0)
	a.a=0.0
	b.p=Vector2(0,1.85)
	b.a=0.
	a.power=Battle.ROCKET
	sim.activate(1)
	for i in 12:sim.resolve_shots()
	expect(b.dead==0,"A projectile clearing a car's side is a miss")
	sim=Battle.new(0,1,[1,2])
	sim.tick=10
	a=sim.cars[1]
	b=sim.cars[2]
	a.p=Vector2.ZERO
	a.a=0.0
	b.p=Vector2(6,0)
	b.a=0.
	a.power=Battle.ROCKET
	sim.activate(1)
	sim.resolve_shots()
	sim.resolve_shots()
	expect(b.dead>0,"A rocket contacting the rear bumper registers")
	sim=Battle.new(0,1,[1,2])
	sim.tick=10
	a=sim.cars[1]
	a.p=Vector2(0,0)
	a.v=0.
	sim.input(1,0,0,false,true)
	sim.step()
	expect(a.reset>10 and a.protected<=10,"Manual reset cannot grant spawn protection")
	expect(not Room.local_ip("8.8.8.8") and Room.local_ip("192.168.0.2"),"Private IPv4 joins only")
	for bot in [-1,-2]:
		sim=Battle.new(0,1,[1,bot])
		sim.tick=10
		a=sim.cars[1]
		a.p=Vector2(-10,0)
		a.a=0.
		b=sim.cars[bot]
		b.p=Vector2(-4,0)
		b.a=0.
		a.power=Battle.ROCKET
		sim.activate(1)
		replica=Battle.new(0,1,[1,bot])
		replica.receive(sim.state())
		replica.drop(1)
		expect(replica.shots.is_empty(),"Disconnect removes active shots on replicas")
		for i in 6:
			sim.step()
			if b.dead:break
		expect(b.dead==sim.tick+300 and a.kos==1,"Practice opponent %d can be eliminated"%bot)
		for i in 299:sim.step()
		expect(b.dead>0 and b.hp==0,"Eliminated car waits the full five seconds")
		sim.step()
		expect(b.dead==0 and b.hp==100 and b.protected>sim.tick,"Practice car returns with protection")
	expect(Battle.AWARDS==[Battle.ROCKET,Battle.MINE,Battle.CHAINSAW],"Only the three requested powers")
	sim=Battle.new(0,1,[1,2])
	sim.tick=100
	a=sim.cars[1]
	b=sim.cars[2]
	a.p=Vector2(-12.,0.)
	a.v=21.
	a.a=0.
	sim.input(1,1,1,false,false,true)
	for i in 18:sim.step()
	expect(a.slip>.5 and a.a>a.slip,"Drift builds a sustained slip angle")
	a.power=Battle.CHAINSAW
	sim.activate(1)
	replica=Battle.new(0,1,[1,2])
	replica.receive(sim.state())
	expect(replica.cars[1].slip==a.slip and replica.cars[1].saw==sim.tick+360,"Replicate active blade and drift")
	sim.input(1,1,0,false,false,false)
	for i in 24:sim.step()
	expect(a.slip==0.,"Grip recovers after Shift release")
	a.a=0.
	b.a=0.
	b.p=a.p+Vector2(0,3.7)
	sim.contact()
	expect(not b.dead,"Near miss outside the teeth")
	b.p=a.p+Vector2(0,3.4)
	b.protected=sim.tick+1
	sim.contact()
	expect(not b.dead,"Respawn protection blocks chainsaw")
	b.protected=0
	sim.contact()
	sim.contact()
	expect(a.kos==1 and b.losses==1 and b.dead==sim.tick+300,"One side contact grants exactly one KO")
	b.dead=0
	b.saw=sim.tick+1
	sim.contact()
	expect(a.dead and b.dead and a.kos==2 and b.kos==1,"Simultaneous active saws trade KOs")
	sim=Battle.new(0,1,[1,2])
	sim.tick=1
	a=sim.cars[1]
	a.power=Battle.CHAINSAW
	sim.activate(1)
	for i in 360:sim.step()
	sim.cars[2].p=a.p+Vector2(3,0)
	sim.contact()
	expect(not sim.cars[2].dead,"Saw expires after six seconds")
	print("REGRESSION failures ",failures)
	quit(failures)
