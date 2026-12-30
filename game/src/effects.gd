extends RefCounted
# One mesh for the entire moving chain, shared by all drivers.
var chain:Mesh
var noise:NoiseTexture2D
var plume_shader=preload("res://src/plume.gdshader")

func _init():
	noise=NoiseTexture2D.new()
	noise.width=128
	noise.height=128
	noise.seamless=true
	var field=FastNoiseLite.new()
	field.frequency=.057
	field.fractal_octaves=4
	noise.noise=field
	chain=make_chain()

func segment(builder:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3,color:Color):
	builder.set_color(color)
	for vertex in [a,b,c]:builder.add_vertex(vertex)
	if c!=d:
		for vertex in [a,c,d]:builder.add_vertex(vertex)

func make_chain():
	var mesh=SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim=preload("res://src/battle.gd").SAW_RADIUS
	for i in 48:
		var angle=i*TAU/48
		var u=Vector3(cos(angle),0,sin(angle))
		var v=Vector3(cos(angle+TAU/48),0,sin(angle+TAU/48))
		var top=Vector3.UP*.095
		var steel=Color("bec6cc") if i%2 else Color("67737b")
		var accent=Color("ff6409") if i%16<4 else Color("232934")
		segment(mesh,u*2.15,v*2.15,v*2.35,u*2.35,accent)
		var left=u.lerp(v,.13)
		var right=u.lerp(v,.85)
		segment(mesh,left*2.19+top*.24,right*2.19+top*.24,right*2.31+top*.24,left*2.31+top*.24,steel)
		segment(mesh,u*2.35,v*2.35,v*2.35-top,u*2.35-top,steel)
		segment(mesh,u*2.18,v*2.18,v*2.18+top,u*2.18+top,Color("fb590b"))
		# Raked steel cutters with a bright bevel and contrasting drive links.
		var tip=u.lerp(v,.77).normalized()*rim
		segment(mesh,u*2.28,v*2.28,tip+top*.52,tip+top*.52,steel)
		segment(mesh,tip+top*.52,v*2.28,v*2.28-top,tip-top*.47,accent)
	mesh.generate_normals()
	var material=StandardMaterial3D.new()
	material.vertex_color_use_as_albedo=true
	material.metallic=.48
	material.roughness=.32
	material.cull_mode=BaseMaterial3D.CULL_DISABLED
	material.emission_enabled=true
	material.emission=Color("ee5410")
	material.emission_energy_multiplier=.073
	mesh.set_material(material)
	return mesh.commit()

func attach_chain(car:Node3D):
	var saw=MeshInstance3D.new()
	saw.mesh=chain
	saw.position.y=.62
	saw.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	saw.visible=false
	car.add_child(saw)
	return saw

# World-space particles retain their point of emission as the car drives away.
func plume(parent:Node3D,pos:Vector3,kind:String,high:bool):
	var drift=kind=="drift"
	var fire=kind=="fire"
	var cloud=CPUParticles3D.new()
	cloud.emitting=false
	cloud.one_shot=not drift
	cloud.local_coords=false
	cloud.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cloud.amount=(54 if high else 26) if drift else (24 if high else 11)
	cloud.lifetime=.84 if drift else (.53 if fire else 2.25)
	cloud.explosiveness=0.0 if drift else .83
	cloud.lifetime_randomness=.36
	cloud.direction=Vector3.UP
	cloud.spread=46 if drift else 84
	cloud.gravity=Vector3(.35,1.35 if drift else 2.25,.12)
	cloud.initial_velocity_min=.56 if drift else 1.3
	cloud.initial_velocity_max=1.25 if drift else (6.9 if fire else 3.2)
	cloud.damping_min=.24
	cloud.damping_max=.8 if drift else 3.6
	cloud.scale_amount_min=1.12 if drift else 1.75
	cloud.scale_amount_max=2.12 if drift else (4.1 if fire else 4.55)
	var size=Curve.new()
	size.add_point(Vector2(0,.34 if drift else .22))
	size.add_point(Vector2(.24,.58))
	size.add_point(Vector2(1,1))
	cloud.scale_amount_curve=size
	var tint=Gradient.new()
	tint.offsets=PackedFloat32Array([0,.12,.48,1])
	if drift:
		tint.colors=PackedColorArray([Color("ccd3db00"),Color("e2e4e966"),Color("b4bbc036"),Color("9d9fa000")])
	elif fire:
		tint.colors=PackedColorArray([Color("fff4c2ff"),Color("ffbf51ff"),Color("ff5f12da"),Color("6e2c1500")])
	else:
		tint.colors=PackedColorArray([Color("46261900"),Color("443730c7"),Color("45444394"),Color("9c9b9400")])
	cloud.color_ramp=tint
	var mat=ShaderMaterial.new()
	mat.shader=plume_shader
	mat.set_shader_parameter("turbulence",noise)
	mat.set_shader_parameter("mode",1 if fire else (0 if drift else 2))
	mat.render_priority=2 if fire else 0
	var quad=QuadMesh.new()
	quad.material=mat
	cloud.mesh=quad
	parent.add_child(cloud)
	cloud.position=pos
	if not drift:
		cloud.finished.connect(cloud.queue_free)
		cloud.emitting=true
	return cloud

func explosion(level:Node3D,centre:Vector3,high:bool):
	plume(level,centre,"fire",high)
	plume(level,centre,"smoke",high)
	var flash=OmniLight3D.new()
	flash.light_color=Color("ff9b45")
	flash.omni_range=14
	flash.light_energy=0
	level.add_child(flash)
	flash.position=centre+Vector3.UP*.6
	var tw=flash.create_tween()
	tw.tween_property(flash,"light_energy",14.,.07)
	tw.tween_property(flash,"light_energy",0.,.62).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(flash.queue_free)
