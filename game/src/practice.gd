extends RefCounted
# Offline opponents use the same inputs and host rules as human drivers.
const CELL=3.0
var graph=AStarGrid2D.new()
var brains={}

func _init(sim):
	var half=Vector2i(sim.bounds/CELL)
	graph.region=Rect2i(-half,half*2+Vector2i.ONE)
	graph.cell_size=Vector2.ONE*CELL
	graph.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	graph.update()
	for x in range(-half.x,half.x+1):
		for z in range(-half.y,half.y+1):
			graph.set_point_solid(Vector2i(x,z),sim.blocked(Vector2(x,z)*CELL,3.3))
	for id in [-1,-2]:
		brains[id]={"next":0,"waypoint":Vector2.ZERO,"last":sim.cars[id].p,"check":100,"reverse":0}

func cell(p:Vector2):
	var centre=Vector2i((p/CELL).round())
	for radius in 4:
		for x in range(-radius,radius+1):
			for z in range(-radius,radius+1):
				var spot=centre+Vector2i(x,z)
				if graph.is_in_boundsv(spot) and not graph.is_point_solid(spot):return spot
	return centre

func update(sim):
	if sim.tick<0:return
	for id in brains:
		var c=sim.cars[id]
		var brain=brains[id]
		if c.dead:continue
		if sim.tick>brain.check:
			if brain.last.distance_to(c.p)<2.2:brain.reverse=sim.tick+36
			brain.check=sim.tick+110
			brain.last=c.p
		if sim.tick<brain.reverse:
			sim.input(id,-1,1,false,false)
			continue
		var target=Vector2.ZERO
		var dist=INF
		for other in sim.cars:
			if other==id or sim.cars[other].dead:continue
			var p=sim.cars[other].p
			var d=c.p.distance_to(p)
			if d<dist:
				dist=d
				target=p
		if not c.power and c.saw<=sim.tick:
			var near=INF
			for box in sim.items:
				if box.at>sim.tick:continue
				var d=c.p.distance_to(box.p)
				if d<near:
					near=d
					target=box.p
		if sim.tick>=brain.next:
			brain.next=sim.tick+10
			var path=graph.get_point_path(cell(c.p),cell(target))
			brain.waypoint=target if path.size()<4 else path[3]
		var diff=wrapf((brain.waypoint-c.p).angle()-c.a,-PI,PI)
		var turn=int(signf(diff)) if absf(diff)>.07 else 0
		var speed=19 if absf(diff)<.55 else (8 if absf(diff)<1.1 else 0)
		var shoot=false
		match c.power:
			sim.ROCKET:
				var lined_up=absf(wrapf((target-c.p).angle()-c.a,-PI,PI))<.11
				shoot=dist<53 and lined_up and is_inf(sim.obstruction(c.p,target,.18))
			sim.MINE:shoot=dist<22 or sim.tick%180==0
			sim.CHAINSAW:shoot=dist<25 and sim.tick>=c.saw
		sim.input(id,int(c.v<speed),turn,shoot,false,c.v>16 and absf(diff)>.76)
