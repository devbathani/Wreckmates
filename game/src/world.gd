extends Node3D
const PAINT = ["ff481c","ffc431","21c6bf","2875fa","f1ede1","b557fa"]
const RIMS = ["e5e4dc","282936","db994b"]
const MODELS = [preload("res://assets/gt0.glb"),preload("res://assets/gt1.glb")]
const ARENAS = [preload("res://assets/arena0.glb"),preload("res://assets/arena1.glb"),preload("res://assets/arena2.glb")]
const HORIZONS = [.885,.86,.935]
const GLOW = ["ffffff","ff5222","ffd53c","33ffef","ff3f74","57acff"]
var effects=preload("res://src/effects.gd").new()
var camera:Camera3D
var light:DirectionalLight3D
var level:Node3D
var models := {}
var boxes := []
var ammo := {}
var preview:Node3D
var quality := true
var timer := 0.0
var follow_angle := 0.0
var last_epoch := -1
var showroom := false
var last_tick := -999
var age := 0.0
var shake:=0.0
var theme:=0
var panorama:Texture2D
var probe:ReflectionProbe
var decals:MultiMesh
var stamp:=0
var streak_time:=0.0
var cam_dist:=8.2
const SHADOW=preload("res://assets/gt_shadow.glb")
const CONTACTS=[preload("res://assets/contact0.png"),preload("res://assets/contact1.png"),preload("res://assets/contact2.png")]
var previous_preview:=[]
var pavement:ShaderMaterial
var pickup_material=ShaderMaterial.new()
const ROUGH=preload("res://assets/pavement_rough.png")
const NORMAL=preload("res://assets/pavement_nor_gl.png")

func _ready():
	pickup_material.shader=preload("res://src/pickup.gdshader")
	camera=Camera3D.new()
	add_child(camera)
	camera.current=true
	camera.far=740
	camera.near=.08
	light=DirectionalLight3D.new()
	add_child(light)
	light.directional_shadow_max_distance=86
	light.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	light.directional_shadow_split_1=.3
	light.directional_shadow_blend_splits=true
	light.shadow_bias=.028
	light.shadow_normal_bias=1.35
	light.shadow_blur=1.4
	light.light_angular_distance=.72
	light.shadow_enabled=true

func detail(high:bool,room=null):
	quality=high
	if room and room.mode=="battle" and level:
		# Rebind car LODs, lamps and shadow meshes without touching match state.
		last_epoch=-1
		build(room)
	if is_instance_valid(probe):probe.visible=high
	if pavement:pavement.set_shader_parameter("detailed",high)
	if camera.environment:camera.environment.glow_enabled=high
	light.shadow_enabled=high
	get_viewport().scaling_3d_scale=1.0 if high else .72
	get_viewport().msaa_3d=Viewport.MSAA_2X if high else Viewport.MSAA_DISABLED

func scenery(idx:int,garage:bool):
	if level:
		remove_child(level)
		level.queue_free()
	models.clear()
	ammo.clear()
	boxes.clear()
	level=Node3D.new()
	add_child(level)
	showroom=garage
	theme=idx
	shake=0
	cam_dist=8.2
	decals=MultiMesh.new()
	decals.transform_format=MultiMesh.TRANSFORM_3D
	decals.instance_count=380
	decals.visible_instance_count=0
	decals.mesh=PlaneMesh.new()
	decals.mesh.size=Vector2(.19,.87)
	decals.mesh.material=material("1b1922")
	var marks=MultiMeshInstance3D.new()
	marks.multimesh=decals
	marks.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	level.add_child(marks)
	stamp=0
	probe=ReflectionProbe.new()
	probe.size=Vector3(190,50,160)
	probe.position=Vector3(0,6,0)
	probe.box_projection=true
	probe.intensity=.45
	probe.visible=quality
	probe.enable_shadows=false
	probe.cull_mask=1
	level.add_child(probe)
	var sky=ShaderMaterial.new()
	sky.shader=preload("res://src/horizon.gdshader")
	panorama=[preload("res://assets/alpine.png"),preload("res://assets/buttes.png"),preload("res://assets/harbor.png")][idx]
	sky.set_shader_parameter("panorama",panorama)
	sky.set_shader_parameter("horizon",HORIZONS[idx])
	sky.set_shader_parameter("gain",[1.02,1.18,.88][idx])
	sky.set_shader_parameter("upper",[Vector3(.12,.28,.56),Vector3(.12,.31,.37),Vector3(.004,.01,.055)][idx])
	var env=Environment.new()
	env.background_mode=Environment.BG_SKY
	env.sky=Sky.new()
	env.sky.sky_material=sky
	env.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy=[.96,.98,1.02][idx]
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure=1.14 if idx==2 else .99
	env.adjustment_enabled=true
	env.adjustment_contrast=[1.05,1.04,1.03][idx]
	env.adjustment_saturation=[.91,.89,.96][idx]
	env.adjustment_brightness=1.02
	env.glow_enabled=quality
	env.glow_intensity=.52 if idx==2 else .27
	env.glow_bloom=.05
	env.glow_hdr_threshold=1.2
	env.fog_enabled=true
	env.fog_light_color=Color(["b3cbe0","ffc293","8f82ee"][idx])
	env.fog_density=.0035 if garage else .0016
	env.fog_sky_affect=.03
	# Per-channel grade in display space: cool shade and a soft highlight shoulder.
	var grade=GradientTexture1D.new()
	grade.width=256
	grade.gradient=Gradient.new()
	grade.gradient.offsets=PackedFloat32Array([0,.18,.52,.84,1])
	grade.gradient.colors=PackedColorArray([
		Color("050711"),
		Color(["282e36","302932","232c40"][idx]),
		Color(["84888a","8c827a","7d86a1"][idx]),
		Color(["dedad0","e6d6c8","d9d9e4"][idx]),
		Color("fffdf8")])
	env.adjustment_color_correction=grade
	camera.environment=env
	light.rotation_degrees=Vector3(-28 if idx==1 else -42,-142 if garage else -36,0)
	light.light_energy=1.51 if idx!=2 else .84
	light.light_color=Color(["fff6e2","ffdeb1","a8c7ff"][idx])
	var arena=ARENAS[idx].instantiate()
	level.add_child(arena)
	for part in arena.find_children("*","MeshInstance3D"):
		if part.name=="rock_detail":
			part.visible=quality
			# The garage never sees the outcrops behind its active camera.
			if garage:part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m=part.mesh.surface_get_material(0)
		if m:
			if part.name in ["road","fff1ce","ffb51d","b7a588","bbb5a7","ababab"]:
				part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if m.albedo_texture:
				var mat=ShaderMaterial.new()
				mat.shader=preload("res://src/pavement.gdshader")
				mat.set_shader_parameter("color_map",m.albedo_texture)
				mat.set_shader_parameter("normal_map",NORMAL)
				mat.set_shader_parameter("rough_map",ROUGH)
				mat.set_shader_parameter("tint",Color(["a6b0bc","b4aeab","81839f"][idx]))
				mat.set_shader_parameter("sediment",Color(["aa9476","d89962","555660"][idx]))
				mat.set_shader_parameter("wet",.62 if idx==2 else .08)
				var layout=preload("res://assets/maps.gd").DATA[idx]
				mat.set_shader_parameter("span",Vector2(layout[0],layout[1])*2)
				mat.set_shader_parameter("contacts",CONTACTS[idx])
				mat.set_shader_parameter("detailed",quality)
				pavement=mat
				part.material_override=mat
			elif part.name=="ababab":
				var fence=ShaderMaterial.new()
				fence.shader=preload("res://src/fence.gdshader")
				part.material_override=fence
				part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			elif part.name in ["ffffed","58d6ed","ff9f69"]:
				m=m.duplicate()
				part.material_override=m
				m.emission_enabled=true
				m.emission=m.albedo_color
				m.emission_energy_multiplier=2.4
			elif part.name not in ["fff1ce","ffb51d","f4eada","ffedc4"]:
				var weather=ShaderMaterial.new()
				weather.shader=preload("res://src/surface.gdshader")
				var kind=0
				if part.name=="916544":kind=1
				if part.name in ["b95128","rock_detail"]:kind=2
				if part.name in ["ae3237","1b5473","cc7725","1c7169"]:kind=3
				if part.name in ["919191","868686"]:kind=4
				weather.set_shader_parameter("kind",kind)
				weather.set_shader_parameter("stone_theme",idx if quality else -1)
				weather.set_shader_parameter("atlas",preload("res://assets/surfaces.png"))
				weather.set_shader_parameter("base",m.albedo_color)
				weather.set_shader_parameter("grain",ROUGH)
				part.material_override=weather

func material(color:String,emit:bool=false):
	var mat=StandardMaterial3D.new()
	mat.albedo_color=Color(color)
	if emit:
		mat.emission_enabled=true
		mat.emission=Color(color)
		mat.emission_energy_multiplier=1.7
	return mat

func block(parent,pos:Vector3,size:Vector3,color:String,emit:bool=false):
	var mesh=MeshInstance3D.new()
	mesh.mesh=BoxMesh.new()
	mesh.mesh.size=size
	mesh.material_override=material(color,emit)
	parent.add_child(mesh)
	mesh.position=pos
	return mesh

func label(parent,text:String,pos:Vector3,scale_px:float,tint:String="ffffff"):
	var node=Label3D.new()
	node.font_size=80
	node.text=text
	node.modulate=Color(tint)
	node.pixel_size=scale_px
	node.outline_size=8
	node.no_depth_test=false
	parent.add_child(node)
	node.position=pos
	return node

func xyz(p:Vector2,height:float=0.0) -> Vector3:
	return Vector3(p.x,height,p.y)

func yaw(a:float) -> float:
	return -PI/2-a

func vehicle(data:Dictionary,lod:int):
	var car=Node3D.new()
	level.add_child(car)
	var shape=MODELS[lod].instantiate()
	car.add_child(shape)
	var wheels=[]
	var shell=shape.find_child("Body",true,false)
	var brake_lenses=[]
	var panels=shape.find_children("*","MeshInstance3D")
	if quality:
		var caster=SHADOW.instantiate()
		car.add_child(caster)
		for shadow in caster.find_children("*","MeshInstance3D"):
			shadow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			shadow.layers=2
	for part in panels:
		part.layers=2
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if part.name.begins_with("Wheel"):
			var pivot=Node3D.new()
			shape.add_child(pivot)
			pivot.position=part.position
			part.reparent(pivot,false)
			part.position=Vector3.ZERO
			wheels.append([pivot,part.name.begins_with("WheelF")])
		for i in part.mesh.get_surface_count():
			var mat=part.mesh.surface_get_material(i)
			if mat.resource_name in ["GT_paint","GT_alloy","GT_red_glass","GT_headlights","GT_glass","GT_chrome"]:
				if quality and mat.resource_name in ["GT_paint","GT_glass"]:
					var lacquer=ShaderMaterial.new()
					var glass=mat.resource_name=="GT_glass"
					lacquer.shader=preload("res://src/coachwork.gdshader")
					lacquer.set_shader_parameter("glass",glass)
					lacquer.set_shader_parameter("lacquer",Color("152334" if glass else PAINT[data.paint]))
					lacquer.set_shader_parameter("sky_gain",1.16 if theme==2 else .9)
					lacquer.set_shader_parameter("panorama",panorama)
					lacquer.set_shader_parameter("horizon",HORIZONS[theme])
					part.set_surface_override_material(i,lacquer)
					continue
				var custom=mat.duplicate()
				match mat.resource_name:
					"GT_paint":
						custom.albedo_color=Color(PAINT[data.paint])
						custom.metallic=.51
						custom.roughness=.225
						custom.clearcoat_enabled=true
						custom.clearcoat=.65
						custom.clearcoat_roughness=.14
					"GT_alloy":custom.albedo_color=Color(RIMS[data.rim])
					"GT_glass":
						custom.albedo_color=Color("142333")
						custom.roughness=.095
						custom.metallic=.4
						custom.clearcoat_enabled=true
						custom.clearcoat=.76
					"GT_chrome":custom.metallic=.84
					_:
						custom.emission_enabled=true
						custom.emission=custom.albedo_color
						custom.emission_energy_multiplier=.32 if mat.resource_name=="GT_red_glass" else .58
				if mat.resource_name=="GT_red_glass":brake_lenses.append(custom)
				part.set_surface_override_material(i,custom)
	if data.wing:
		for x in [-.53,.53]:panels.append(block(car,Vector3(x,.94,1.93),Vector3(.05,.27,.14),"22222a"))
		var wing=block(car,Vector3(0,1.08,1.93),Vector3(1.88,.06,.32),"252637")
		wing.rotation.x=-.12
		panels.append(wing)
	var shade=MeshInstance3D.new()
	shade.mesh=PlaneMesh.new()
	shade.mesh.size=Vector2(2.94,6.15)
	shade.material_override=ShaderMaterial.new()
	shade.material_override.shader=preload("res://src/contact.gdshader")
	car.add_child(shade)
	shade.position.y=.041
	var tail:OmniLight3D
	if theme==2 and quality:
		var lamp=SpotLight3D.new()
		lamp.spot_range=26
		lamp.spot_angle=31
		lamp.light_color=Color("ffeab8")
		lamp.light_energy=2.6
		lamp.spot_attenuation=1.1
		car.add_child(lamp)
		lamp.position=Vector3(-.57,.73,-2.32)
		var right=lamp.duplicate()
		car.add_child(right)
		right.position.x=.57
		lamp.rotation.x=-.115
		right.rotation.x=-.115
		tail=OmniLight3D.new()
		tail.omni_range=3.7
		tail.light_energy=1.6
		tail.light_color=Color("ff1905")
		car.add_child(tail)
		tail.position=Vector3(0,.61,2.42)
	shade.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shimmer=ShaderMaterial.new()
	shimmer.shader=preload("res://src/respawn.gdshader")
	var smoke=[]
	if not showroom:
		for side in [-.75,.75]:
			smoke.append(effects.plume(car,Vector3(side,.16,1.33),"drift",quality))
	return {"car":car,"wheels":wheels,"panels":panels,"shimmer":shimmer,"protected":false,"saw":effects.attach_chain(car),
		"smoke":smoke,"roll":0.0,"tail":tail,"lenses":brake_lenses,"shell":shell,"last_v":0.0,"braking":false}

func show_car(profile:Dictionary):
	var appearance=[profile.paint,profile.rim,profile.wing,quality]
	if showroom and previous_preview==appearance and is_instance_valid(preview):return
	previous_preview=appearance
	if not showroom:
		scenery(1,true)
		camera.fov=31
		camera.h_offset=-1.77
		camera.v_offset=-.29
		var fill=OmniLight3D.new()
		fill.light_color=Color("bad6ff")
		fill.light_energy=2.5
		fill.omni_range=8
		level.add_child(fill)
		fill.position=Vector3(8,4.2,25)
	if is_instance_valid(preview):preview.queue_free()
	preview=vehicle(profile,0 if quality else 1).car
	preview.position=Vector3(6,0,29)
	# Keep the garage clear of the central rock formations.
	camera.position=Vector3(.8,1.68,22.1)
	camera.look_at(Vector3(6,.76,29))

func build(room):
	if not showroom and last_epoch==room.epoch and level:return
	last_epoch=room.epoch
	scenery(room.map,false)
	camera.h_offset=0
	camera.v_offset=0
	camera.fov=68
	var sim=room.battle
	for side in [-1,1]:
		var signpost=Node3D.new()
		level.add_child(signpost)
		signpost.position=Vector3(0,0,side*sim.bounds.y)
		if side==1:signpost.rotation.y=PI
		block(signpost,Vector3(0,4.1,0),Vector3(24,4,.48),"13212e")
		block(signpost,Vector3(0,6.18,0),Vector3(24,.18,.5),"ff4c25",true)
		label(signpost,"WRECKMATES",Vector3(0,4.1,.27),.023)
	for item in sim.items:
		var box=block(level,xyz(item.p,1.1),Vector3(1.35,1.35,1.35),"ff9c03")
		box.material_override=pickup_material
		box.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		boxes.append(box)
	for id in sim.cars:
		var model=vehicle(room.roster[id],0 if quality and id==room.me else 1)
		models[id]=model
		model.car.position=xyz(sim.cars[id].p)
		model.car.rotation.y=yaw(sim.cars[id].a)
		if id!=room.me:
			var tag=label(model.car,room.roster[id].name,Vector3(0,2.3,0),.006)
			tag.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	follow_angle=sim.cars[room.me].a
	last_tick=-999
	update(room,0)

func update(room,dt:float):
	timer+=dt
	streak_time+=dt
	if showroom or room.battle==null:return
	var sim=room.battle
	var elapsed_ticks=maxi(1,sim.tick-last_tick)
	var new_tick=sim.tick!=last_tick
	if new_tick:
		age=0
		last_tick=sim.tick
	age=minf(age+dt,.06)
	for id in models:
		var model=models[id]
		if not sim.cars.has(id):
			model.car.hide()
			for tire in model.smoke:tire.emitting=false
			continue
		var c=sim.cars[id]
		var car=model.car
		car.visible=c.dead==0
		var target=xyz(c.p)
		var mine=id==room.me
		var heading=c.a
		if room.host and sim.previous.has(id):
			var prev=sim.previous[id]
			var p=Vector2(prev.x,prev.y)
			if p.distance_squared_to(c.p)<9 and c.dead==0:
				var fraction=Engine.get_physics_interpolation_fraction()
				target=xyz(p.lerp(c.p,fraction))
				heading=lerp_angle(prev.z,c.a,fraction)
		if not room.host and mine:target+=xyz(Vector2.from_angle(c.a-c.slip)*c.v*age)
		var blend=1.0 if room.host or dt==0 or car.position.distance_to(target)>6 else 1-exp(-dt*(39 if mine else 18))
		car.position=car.position.lerp(target,blend)
		car.rotation.y=lerp_angle(car.rotation.y,yaw(heading),blend)
		if new_tick:
			model.braking=absf(c.v)>1 and absf(c.v)<absf(model.last_v)-.28*elapsed_ticks
			model.last_v=c.v
			for lens in model.lenses:lens.emission_energy_multiplier=2.1 if model.braking else .32
			if model.tail:model.tail.light_energy=3.5 if model.braking else 1.25
		var lean=clampf(c.v/32.0,-1,1)*c.steer
		var shell=model.shell
		if shell:
			shell.rotation.z=lerpf(shell.rotation.z,.038*lean,1-exp(-dt*8))
			shell.rotation.x=lerpf(shell.rotation.x,-.017 if model.braking else 0.,1-exp(-dt*12))
		var protected_now=not c.dead and c.protected>maxi(0,sim.tick)
		if model.protected!=protected_now:
			model.protected=protected_now
			for part in model.panels:
				part.material_overlay=model.shimmer if protected_now else null
		if protected_now:
			model.shimmer.set_shader_parameter("seconds_left",float(c.protected-sim.tick)/sim.HZ)
		model.roll-=dt*c.v/.327
		for w in model.wheels:w[0].rotation=Vector3(model.roll,-c.steer*.32+c.slip*.78 if w[1] else 0.0,0)
		model.saw.visible=c.saw>maxi(0,sim.tick) and not c.dead
		if model.saw.visible:
			# Negative Y rotation is clockwise when viewed from above.
			model.saw.rotation.y=-fmod(timer*5.8,TAU)
		var sliding=not c.dead and absf(c.slip)>.14 and c.v>5
		for tire in model.smoke:tire.emitting=sliding
		if quality and sliding and streak_time>.023:
			for side in [-.72,.72]:
				var p=car.to_global(Vector3(side,.032,1.25))
				decals.set_instance_transform(stamp%380,Transform3D(car.basis.rotated(Vector3.UP,c.slip),p))
				stamp+=1
			decals.visible_instance_count=mini(stamp,380)
		if mine:
			follow_angle=lerp_angle(follow_angle,heading-c.slip*.76,1-exp(-dt*10))
			var dir=xyz(Vector2.from_angle(follow_angle))
			var distance=8.2
			for j in range(1,18):
				if sim.blocked(Vector2(car.position.x-dir.x*j*.5,car.position.z-dir.z*j*.5),.35):
					distance=maxf(.2,j*.5-.6)
					break
			cam_dist=minf(distance,cam_dist+dt*16)
			distance=cam_dist
			camera.position=car.position-dir*distance+Vector3.UP*(4.3+(8.2-distance)*.38)
			camera.look_at(car.position+dir*(5.4*distance/8.2)+Vector3.UP*.62)
			shake=move_toward(shake,0,dt*1.1)
			camera.position+=Vector3(sin(timer*91),cos(timer*132),0)*shake
			camera.fov=lerpf(camera.fov,65+absf(c.v)*.28,minf(1,dt*5))
	if streak_time>.023:streak_time=0
	for i in boxes.size():
		var box=boxes[i]
		box.visible=sim.items[i].at<=maxi(0,sim.tick)
		if not box.visible:continue
		box.position.y=1.03+.12*sin(timer*3+i)
		box.rotation.y=timer*1.7
	var live={}
	for shot in sim.shots:
		live[shot.id]=true
		if not ammo.has(shot.id):
			ammo[shot.id]=projectile(shot.kind,shot.kind==sim.MINE)
		var pos=shot.p
		if shot.kind!=sim.MINE:
			var speed=90
			var phase=(Engine.get_physics_interpolation_fraction()-1)/60. if room.host else age
			var smooth=pos+shot.dir*speed*phase
			if not sim.blocked(smooth,.18):pos=smooth
		ammo[shot.id].position=xyz(pos,.26 if shot.kind==sim.MINE else .86)
		ammo[shot.id].rotation.y=yaw(shot.dir.angle())
	for id in ammo.keys():
		if not live.has(id):
			ammo[id].queue_free()
			ammo.erase(id)

func cylinder(parent,top,bottom,h,color,lit=false):
	var node=MeshInstance3D.new()
	node.mesh=CylinderMesh.new()
	node.mesh.top_radius=top
	node.mesh.bottom_radius=bottom
	node.mesh.height=h
	node.mesh.radial_segments=16
	node.material_override=material(color,lit)
	parent.add_child(node)
	return node

func projectile(kind:int,mine:bool):
	var body=Node3D.new()
	level.add_child(body)
	if mine:
		cylinder(body,.61,.75,.36,"242735")
		cylinder(body,.66,.69,.084,"ff3021",true).position.y=.06
		cylinder(body,.32,.43,.15,"ff4d30",true).position.y=.21
	else:
		var shell=cylinder(body,.18,.18,1.28,"434953")
		shell.rotation.x=-PI/2
		cylinder(shell,.012,.18,.54,GLOW[kind],true).position.y=.9
		cylinder(shell,.145,.025,1.3,GLOW[kind],true).position.y=-1.27
		for i in 4:
			var wing=block(shell,Vector3(.23,-.48,0).rotated(Vector3.UP,i*PI*.5),Vector3(.23,.39,.045),"bbb8aa")
			wing.rotation.y=i*PI*.5
		if quality:
			var ember=OmniLight3D.new()
			ember.light_color=Color(GLOW[kind])
			ember.omni_range=4
			ember.light_energy=2
			body.add_child(ember)
	return body

func burst(info:Array):
	if showroom or info[0]=="FIGHT!":return
	var heavy=info[0] in ["Knocked out","Mine hit","Wall hit"]
	if info[0]=="Knocked out":
		effects.explosion(level,xyz(info[1],.85),quality)
	elif heavy and quality:
		var flare=OmniLight3D.new()
		flare.light_color=Color("ff9140")
		flare.omni_range=12
		flare.light_energy=10
		level.add_child(flare)
		flare.position=xyz(info[1],1.6)
		var tw=flare.create_tween()
		tw.tween_property(flare,"light_energy",0,.39)
		tw.tween_callback(flare.queue_free)
	var spark=GPUParticles3D.new()
	spark.one_shot=true
	spark.amount=(50 if heavy else 16) if quality else 8
	spark.lifetime=.57
	spark.explosiveness=.97
	var mat=ParticleProcessMaterial.new()
	mat.direction=Vector3.UP
	mat.spread=110
	mat.initial_velocity_min=3
	mat.initial_velocity_max=10
	mat.gravity=Vector3(0,-16,0)
	mat.particle_flag_align_y=true
	spark.process_material=mat
	var mesh=BoxMesh.new()
	mesh.size=Vector3(.026,.098,.024) if not heavy else Vector3(.055,.22,.05)
	spark.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.material=material("ff9c23" if heavy or info[0]=="Crash" else "78ffed",true)
	spark.draw_pass_1=mesh
	level.add_child(spark)
	spark.position=xyz(info[1],.92)
	spark.finished.connect(spark.queue_free)
	spark.emitting=true
