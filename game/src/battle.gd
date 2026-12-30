extends RefCounted

# One step per 60 Hz host physics tick. Positions use the XZ plane in metres.
const MAPS = ["Timber Yard", "Red Mesa", "Neon Docks"]
const POWER = ["Empty", "Rocket", "Mine", "Chainsaw"]
const ROCKET = 1
const MINE = 2
const CHAINSAW = 3
const SAW_RADIUS = 2.52
const DRIFT_SPEED = 8.0
const MAX_SLIP = .67
const HZ = 60
const OFFSETS = [-1.15, 0.0, 1.15]
const AWARDS = [ROCKET, MINE, CHAINSAW]
# Both endpoints must agree on this order, independent of dictionary insertion.
const NET_FIELDS = ["p","a","v","power","cool","dead","protected","saw","slow","slip",
	"reset","steer","flash","hp","kos","losses","crash"]
const RULES = {"respawn":300, "immunity":120, "saw":360,
	"slow":60, "cooldown":45, "refill":1500, "mine":900, "shot":135, "reset":480}
const DT = 1.0/HZ
const BASE_SPEED = 33.0
const CAR_RADIUS = 1.05
var bounds:Vector2
var cover:Array[Rect2]=[]
var spawns:=PackedVector2Array()
var limit:int
var tick:=-180
var cars:={}
var previous:={}
var controls:={}
var items:=[]
var shots:=[]
var events:=[]
var scores:=[]
var done:=false
var serial:=0
var rng:=RandomNumberGenerator.new()

func _init(arena:int,minutes:int,drivers:Array):
	rng.randomize()
	limit=clampi(minutes,1,10)*60*HZ
	var layout=preload("res://assets/maps.gd").DATA[arena]
	bounds=Vector2(layout[0],layout[1])
	for b in layout[2]:
		var size=Vector2(b[2],b[3])
		cover.append(Rect2(Vector2(b[0],b[1])-size/2,size))
	for p in layout[3]:spawns.append(Vector2(p[0],p[1]))
	for p in layout[4]:items.append({"p":Vector2(p[0],p[1]),"at":0,"inside":{}})
	for i in drivers.size():
		var id=drivers[i]
		var p=spawns[i]
		cars[id]={"p":p,"a":(-p).angle(),"v":0.0,"power":0,"cool":0,"dead":0,
			"protected":0,"saw":0,"slip":0.0,"slow":0,"reset":0,"steer":0.0,"flash":0,
			"hp":100,"kos":0,"losses":0,"crash":0}
		controls[id]=[0,0,false,false,false]

func drop(id:int):
	previous.erase(id)
	for box in items:box.inside.erase(id)
	cars.erase(id)
	controls.erase(id)
	shots = shots.filter(func(s):return s.owner!=id)

func input(id:int, gas:int, turn:int, use:bool, reset:bool, drift:bool=false):
	if not controls.has(id):return
	if tick<0 or cars[id].dead>0:
		use=false
		reset=false
	var old = controls[id]
	controls[id] = [clampi(gas,-1,1),clampi(turn,-1,1),use or old[2],reset or old[3],drift]

func step():
	if done:return
	tick+=1
	if tick<0:return
	if tick==0:events.append(["FIGHT!",Vector2.ZERO,0])
	if tick>=limit:
		done=true
		for id in cars:scores.append([id,cars[id].kos,cars[id].losses])
		scores.sort_custom(func(a,b):return a[1]>b[1])
		return
	for id in cars:
		var c=cars[id]
		previous[id]=Vector3(c.p.x,c.p.y,c.a)
		var cmd=controls[id]
		var fire:bool=cmd[2]
		var reset:bool=cmd[3]
		cmd[2]=false
		cmd[3]=false
		if c.dead>0:
			if tick>=c.dead:
				spawn(id)
				events.append(["Respawned",c.p,id])
			continue
		if reset and tick>=c.reset and absf(c.v)<2.0:
			spawn(id)
			continue
		if fire:activate(id)
		drive(id,c,cmd)
	contact()
	for id in cars:collect(id)
	resolve_shots()

func drive(id:int,c:Dictionary,cmd:Array):
	var cap:=13.0 if c.slow>tick else BASE_SPEED
	var target:=cap if cmd[0]>0 else (-minf(14.0,cap) if cmd[0]<0 else 0.0)
	var accel:=10.0 if cmd[0]==0 else (36.0 if c.v*cmd[0]<0 or c.v>cap else 19.0)
	# The tyres lose lateral grip during a handbrake turn. The velocity
	# direction trails the chassis, then progressively realigns on release.
	var drift:bool=cmd[4] and cmd[1]!=0 and c.v>=DRIFT_SPEED and c.slow<=tick
	if drift:
		target=minf(target,25.0)
		accel=14.0 if cmd[0]>=0 else 32.0
	c.v=move_toward(c.v,target,accel*DT)
	c.steer=move_toward(c.steer,cmd[1],9*DT)
	var steering:=lerpf(2.6,1.72,minf(absf(c.v)/34,1))
	if absf(c.v)<2:steering=1.45
	var slip_target:float=MAX_SLIP*c.steer*clampf(c.v/17.,.45,1.) if drift else 0.0
	c.slip=move_toward(c.slip,slip_target,DT*(minf(2.25,absf(c.steer)*steering*1.14) if drift else 2.05))
	if drift:steering*=1.32
	c.a=wrapf(c.a+c.steer*(-1 if c.v<-.5 else 1)*steering*DT,-PI,PI)
	c.p+=Vector2.from_angle(c.a-c.slip)*c.v*DT
	constrain(id,c)

func blocked(p:Vector2,radius:float=0.0) -> bool:
	if absf(p.x)>bounds.x-radius or absf(p.y)>bounds.y-radius:return true
	for b in cover:
		if b.grow(radius).has_point(p):return true
	return false

func crash(id:int,strength:float):
	var c=cars[id]
	if strength>4 and c.crash<=tick:
		c.crash=tick+22
		events.append(["Crash",c.p,id,strength])

# Three discs along the car's length give it a rounded footprint.
func constrain(id:int,c:Dictionary):
	var f:=Vector2.from_angle(c.a)
	var edge:=bounds-Vector2.ONE*CAR_RADIUS
	for offset in OFFSETS:
		var p:Vector2=c.p+f*offset
		var q:=p.clamp(-edge,edge)
		for b in cover:
			var d:=q-q.clamp(b.position,b.end)
			if d.is_zero_approx():
				# A contact impulse can push the disc centre inside the rectangle.
				# Project to the nearest exterior face, even when the normal is zero.
				var gap=q-b.get_center()
				var left=b.size*.5-gap.abs()
				if left.x<left.y:
					q.x=b.end.x+CAR_RADIUS if gap.x>=0 else b.position.x-CAR_RADIUS
				else:
					q.y=b.end.y+CAR_RADIUS if gap.y>=0 else b.position.y-CAR_RADIUS
			elif d.length_squared()<CAR_RADIUS*CAR_RADIUS:
				q+=d.normalized()*(CAR_RADIUS-d.length())
		if p.distance_squared_to(q)<.000001:continue
		var n:Vector2=(q-p).normalized()
		c.p+=q-p
		var incoming:float=-f.dot(n)*c.v
		if incoming>0:
			crash(id,incoming)
			if incoming>absf(c.v)*.81:
				c.v*=-.23
				c.slip=0.0
			else:
				c.v*=.91
				c.a=lerp_angle(c.a,f.slide(n).angle(),.32)

func contact():
	var ids=cars.keys()
	for i in ids.size():
		var a=cars[ids[i]]
		if a.dead:continue
		for j in range(i+1,ids.size()):
			var b=cars[ids[j]]
			if a.dead:break
			if b.dead or a.p.distance_squared_to(b.p)>36:continue
			var fa=Vector2.from_angle(a.a)
			var fb=Vector2.from_angle(b.a)
			# Resolve both blades from the same tick so a head-on duel is fair.
			var cut_b:bool=a.saw>tick and b.protected<=tick and in_reach(a.p,b.p,fb)
			var cut_a:bool=b.saw>tick and a.protected<=tick and in_reach(b.p,a.p,fa)
			if cut_b:eliminate(ids[j],ids[i])
			if cut_a:eliminate(ids[i],ids[j])
			if cut_b or cut_a:continue
			var delta:Vector2=a.p-b.p
			for x in OFFSETS:
				for z in OFFSETS:
					var d:Vector2=a.p+fa*x-b.p-fb*z
					if d.length_squared()<delta.length_squared():delta=d
			if delta.length()>2.1:continue
			var n=delta.normalized() if delta.length()>.001 else Vector2.RIGHT
			var shift=n*(2.101-delta.length())*.5
			a.p+=shift
			b.p-=shift
			var speed:float=(fb*b.v-fa*a.v).dot(n)
			if speed>0:
				a.v+=n.dot(fa)*speed*.58
				b.v-=n.dot(fb)*speed*.58
				crash(ids[i],speed)
				crash(ids[j],speed)
			constrain(ids[i],a)
			constrain(ids[j],b)

func in_reach(origin:Vector2,centre:Vector2,forward:Vector2) -> bool:
	var closest=Geometry2D.get_closest_point_to_segment(origin,centre-forward*1.15,centre+forward*1.15)
	return origin.distance_to(closest)<=SAW_RADIUS+CAR_RADIUS and is_inf(obstruction(origin,closest))

func eliminate(victim:int,attacker:int):
	var c=cars[victim]
	if c.dead or c.protected>tick:return
	c.hp=0
	c.dead=tick+RULES.respawn
	c.power=0
	c.v=0.0
	c.slip=0.0
	c.saw=0
	c.slow=0
	c.losses+=1
	cars[attacker].kos+=1
	events.append(["Knocked out",c.p,victim,attacker])

func spawn(id:int):
	var c=cars[id]
	var best:=-1.0
	for p in spawns:
		var gap:=1000.0
		for other in cars:
			var r=cars[other]
			if other==id or r.dead:continue
			var ahead:Vector2=r.p+Vector2.from_angle(r.a)*r.v*.6
			gap=minf(gap,p.distance_to(Geometry2D.get_closest_point_to_segment(p,r.p,ahead)))
		for s in shots:gap=minf(gap,p.distance_to(s.p))
		if gap>best:
			best=gap
			c.p=p
	c.a=(-c.p).angle()
	c.v=0.0
	c.steer=0.0
	c.slip=0.0
	c.saw=0
	if c.dead:
		c.hp=100
		c.protected=tick+RULES.immunity
	c.dead=0
	c.reset=tick+RULES.reset

func collect(id:int):
	var c=cars[id]
	var forward:=Vector2.from_angle(c.a)
	for box in items:
		var offset:Vector2=box.p-c.p
		var touching=not c.dead and absf(offset.dot(forward))<=3.02 and absf(offset.dot(forward.orthogonal()))<=1.78
		if not touching:
			box.inside.erase(id)
			continue
		# Contact is edge-triggered. A parked car cannot farm a returning box.
		if box.inside.has(id):continue
		box.inside[id]=true
		# Track entry even when full. Firing while parked here isn't a new pickup.
		if c.power!=0 or box.at>tick:continue
		box.at=tick+RULES.refill
		c.power=AWARDS[rng.randi_range(0,AWARDS.size()-1)]
		events.append(["Picked up "+POWER[c.power],box.p,id])

func obstruction(start:Vector2,end:Vector2,margin:float=0.0) -> float:
	var from_3d=Vector3(start.x,0,start.y)
	var to_3d=Vector3(end.x,0,end.y)
	var nearest:=INF
	for b in cover:
		var bounds_2d=b.grow(margin)
		var box=AABB(Vector3(bounds_2d.position.x,-1,bounds_2d.position.y),
			Vector3(bounds_2d.size.x,2,bounds_2d.size.y))
		var hit=box.intersects_segment(from_3d,to_3d)
		if hit!=null:nearest=minf(nearest,from_3d.distance_to(hit))
	return nearest

func aim(id:int) -> Vector2:
	var c=cars[id]
	var forward:=Vector2.from_angle(c.a)
	var dir:=forward
	var best:=.15
	for other in cars:
		var target=cars[other]
		if other==id or target.dead:continue
		var d:Vector2=target.p-c.p
		var diff:=absf(forward.angle_to(d))
		if diff>=best or d.length()>72:continue
		if is_inf(obstruction(c.p,target.p,.18)):
			best=diff
			dir=d.normalized()
	return dir

func activate(id:int):
	var c=cars[id]
	if not c.power or c.cool>tick or c.dead:return
	var power:int=c.power
	c.power=0
	c.cool=tick+RULES.cooldown
	events.append([POWER[power]+" deployed",c.p,id])
	match power:
		CHAINSAW:c.saw=tick+RULES.saw
		_:
			serial+=1
			var mine:=power==MINE
			var dir:=Vector2.from_angle(c.a) if mine else aim(id)
			var p:Vector2=c.p-dir*2.7 if mine else c.p
			if mine and blocked(p,.6):p=c.p
			shots.append({"id":serial,"p":p,"dir":dir,"kind":power,"owner":id,
				"end":tick+(RULES.mine if mine else RULES.shot)})

func resolve_shots():
	for i in range(shots.size()-1,-1,-1):
		var s=shots[i]
		if s.end<=tick:
			shots.remove_at(i)
			continue
		var start:Vector2=s.p
		var mine:bool=s.kind==MINE
		if not mine:
			# Sweep the launch distance too, so firing against cover cannot skip it.
			var launch=1.1 if s.end-tick==RULES.shot else 0.0
			s.p+=s.dir*(1.5+launch)
		var wall:=INF if mine else obstruction(start,s.p,.18)
		var nearest:=wall
		var victim:=0 # ENet IDs are positive, practice opponents are negative.
		for id in cars:
			var target=cars[id]
			if id==s.owner or target.dead:continue
			var forward=Vector2.from_angle(target.a)
			for offset in OFFSETS:
				var centre:Vector2=target.p+forward*offset
				var radius=CAR_RADIUS+(.71 if mine else .18)
				var distance:=0.0
				if start.distance_squared_to(centre)>radius*radius:
					if mine:continue
					var fraction=Geometry2D.segment_intersects_circle(start,s.p,centre,radius)
					if fraction<0:continue
					distance=start.distance_to(s.p)*fraction
				if distance<nearest:
					victim=id
					nearest=distance
		if victim==0:
			if not is_inf(wall) or blocked(s.p,.18):
				events.append(["Wall hit",s.p,s.owner])
				shots.remove_at(i)
			continue
		shots.remove_at(i)
		var c=cars[victim]
		if c.protected>tick:
			events.append(["Blocked",c.p,victim,s.owner])
			continue
		c.flash=tick+20
		if mine:
			c.hp-=60
			c.v*=.12
			c.slow=tick+RULES.slow
			c.slip=0.0
			if c.hp>0:
				events.append(["Mine hit",c.p,victim,s.owner])
				continue
		eliminate(victim,s.owner)

# Keep arena geometry local. Each box replicates only its host deadline.
func state() -> Array:
	var stock := PackedInt32Array()
	for box in items:stock.append(box.at)
	var battlers := {}
	for id in cars:
		var fields=[]
		for key in NET_FIELDS:fields.append(cars[id][key])
		battlers[id]=fields
	var ammo := []
	for s in shots:ammo.append([s.id,s.p,s.dir,s.kind,s.owner])
	return [tick,battlers,stock,ammo]

func receive(packet:Array):
	tick = packet[0]
	for id in packet[1]:
		if not cars.has(id):continue
		for i in NET_FIELDS.size():cars[id][NET_FIELDS[i]]=packet[1][id][i]
	for i in items.size():items[i].at=packet[2][i]
	shots.clear()
	for s in packet[3]:
		if not cars.has(s[4]):continue
		shots.append({"id":s[0],"p":s[1],"dir":s[2],"kind":s[3],"owner":s[4]})
