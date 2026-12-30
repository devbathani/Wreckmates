extends SceneTree
const Battle=preload("res://src/battle.gd")
var failures:=0
func check(ok:bool,msg:String):
	if not ok:
		failures+=1
		printerr("FAIL ",msg)

func _init():
	for index in 3:
		var r=Battle.new(index,1,[1,2,3])
		r.rng.seed=72
		var mask=load("res://assets/contact%d.png"%index)
		check(mask.get_size()==Vector2(1024,1024),"Baked road detail map")
		var arena=load("res://assets/arena%d.glb"%index).instantiate()
		var road=arena.find_child("road",true,false)
		check(road!=null and road.mesh.surface_get_material(0).albedo_texture!=null,"Missing asphalt")
		arena.free()
		for pos in r.spawns:check(not r.blocked(pos,2.4),"Blocked spawn")
		for box in r.items:check(not r.blocked(box.p,2.1),"Inaccessible box")
		for i in 3780:
			for id in r.cars:
				r.input(id,1,((i/(115+id*12))%3)-1,i%130==0,false)
			r.step()
			for c in r.cars.values():check(not r.blocked(c.p,.75),"Wall penetration")
		check(r.done and r.tick==3600 and r.scores.size()==3,"Timed results")
		print("Arena ",index," boxes ",r.items.size()," score ",r.scores)
	for level in 2:
		var car=load("res://assets/gt%d.glb"%level).instantiate()
		for part in ["Body","WheelFL","WheelFR","WheelRL","WheelRR"]:
			var mesh=car.find_child(part,true,false)
			check(mesh!=null,part)
			if part=="Body":check(absf(mesh.get_aabb().size.z-4.52)<.02,"Scale")
			else:check(absf(mesh.position.y+mesh.get_aabb().position.y)<.01,"Wheel contact")
		car.free()
	var pickup=Battle.new(1,1,[1,2])
	pickup.tick=9
	var driver=pickup.cars[1]
	var box=pickup.items[0]
	driver.cool=38
	driver.p=box.p-Vector2(2.9,0)
	driver.a=0.0
	pickup.step()
	check(box.at==1510 and driver.power>0 and pickup.events.size()==1,"Empty slot accepts a bumper pickup during cooldown")
	var replica=Battle.new(1,1,[1,2])
	replica.receive(pickup.state())
	check(replica.items[0].at==1510 and replica.cars[1].power==driver.power,"Client sees matching item and deadline")
	for i in 1499:pickup.step()
	check(pickup.tick<box.at and pickup.events.size()==1,"Box remains hidden for 1499 ticks")
	pickup.step()
	check(pickup.tick==box.at and pickup.events.size()==1,"Visible at exactly 25 s, even under a parked car")
	driver.power=0
	pickup.collect(1)
	check(pickup.events.size()==1 and driver.power==0,"Emptying the slot while parked does not consume a box")
	driver.p+=Vector2(10,0)
	pickup.step()
	driver.p=box.p
	pickup.step()
	check(box.at==3012 and pickup.events.size()==2,"Re-entry consumes the returned box")
	for held in Battle.AWARDS:
		var full=Battle.new(1,1,[1,2])
		full.tick=30
		var item=full.items[0]
		full.cars[1].p=item.p
		full.cars[1].power=held
		full.collect(1)
		replica.receive(full.state())
		check(full.events.is_empty() and replica.items[0].at==0 and replica.cars[1].power==held,"Held power and box remain unchanged on host and client")
		full.activate(1)
		full.collect(1)
		check(full.cars[1].power==0 and item.at==0,"Using a held power over a skipped box requires re-entry")
		full.cars[2].p=item.p
		full.collect(2)
		check(full.cars[2].power>0 and item.at==1530,"Skipped box stays available to another driver")
	var sim=Battle.new(0,1,[1,2,3])
	var a=sim.cars[1]
	var b=sim.cars[2]
	sim.tick=0
	a.p=sim.items[0].p
	b.p=a.p
	sim.collect(1)
	sim.collect(2)
	check(a.power>0 and b.power==0 and sim.items[0].at==1500,"Unique pickup")
	a.p=Vector2(-8,0)
	a.a=0.0
	b.p=Vector2.ZERO
	sim.cars[3].p=Vector2(6,0)
	a.power=1
	sim.activate(1)
	a.power=1
	sim.activate(1)
	check(sim.shots.size()==1 and a.power==1,"Cooldown")
	while not b.dead and sim.tick<20:sim.step()
	check(a.kos==1 and b.dead>0 and not sim.cars[3].dead and sim.shots.is_empty(),"Single rocket hit")
	var hit=sim.tick
	check(b.dead==hit+300,"Exact deadline")
	for i in 299:sim.step()
	check(b.dead and sim.tick==hit+299,"Not early")
	sim.step()
	check(not b.dead and b.hp==100 and b.protected>sim.tick and b.p.distance_to(a.p)>10,"Safe respawn")
	b.p=Vector2.ZERO
	sim.cars[3].p=Vector2(7,0)
	a.power=1
	sim.activate(1)
	for i in 8:sim.step()
	check(b.hp==100 and a.kos==1 and sim.shots.is_empty(),"Blocked rocket")
	b.protected=0
	a.cool=0
	for hit_number in 2:
		a.power=Battle.MINE
		a.cool=0
		sim.activate(1)
		b.p=sim.shots[0].p
		sim.resolve_shots()
		if hit_number==0:check(b.hp==40 and b.slow>sim.tick,"First mine slows and damages")
	check(a.kos==2 and b.dead>0,"Second mine eliminates")
	sim.drop(2)
	check(not sim.controls.has(2),"Drop")
	var cover=Battle.new(1,1,[1,2])
	cover.tick=0
	cover.cars[1].p=Vector2(-14,0)
	cover.cars[1].a=0
	cover.cars[1].power=1
	cover.cars[2].p=Vector2(15,0)
	cover.activate(1)
	for i in 30:cover.step()
	check(cover.shots.is_empty() and not cover.cars[2].dead,"Cover absorbs rockets")
	print("Failures ",failures)
	quit(failures)
