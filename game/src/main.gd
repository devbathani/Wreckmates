extends Node

const Room = preload("res://src/room.gd")
const World = preload("res://src/world.gd")
const Battle = preload("res://src/battle.gd")
const WHITE = "f9f7ef"
const GREY = "b5c1ce"
const DARK = "101722"
const RED = "ff582f"
const MINT = "62efcc"
const SAVE = "user://drivers.cfg"
# Settings folder used before the game was renamed.
const OLD_SAVE = "Slipstream 72/drivers.cfg"
const HELP = "W / ↑   Gas      S / ↓   Brake & reverse      A D / ← →   Steer      SHIFT + turn   Drift      SPACE   Power      R   Reset      ESC   Menu"
var room=Room.new()
var world=World.new()
var ui=CanvasLayer.new()
var page:Control
var overlay:Control
var driver={"name":"Driver","paint":0,"rim":0,"wing":0}
var port="7250"
var endpoint=""
var ip=""
var muted=false
var high=true
var paused=false
var radio=preload("res://src/radio.gd").new()
var mixer=preload("res://src/mixer.gd").new()
var normal_font=SystemFont.new()
var bold=SystemFont.new()
var title_font=SystemFont.new()
var hud={}
var toast=""
var until=0
var subpage="main"
var was=""
var last_count=4
var args=OS.get_cmdline_user_args()
var harness
var testing=false
var closing=false
var show_fps=false
var last_hud_tick=-999
var fire=false
var reset=false

func _ready():
	get_tree().auto_accept_quit=false
	normal_font.font_names=["Avenir Next","Arial"]
	normal_font.font_weight=550
	bold.font_names=["Avenir Next","Arial"]
	bold.font_weight=800
	title_font.font_names=["Avenir Next Condensed","Arial"]
	title_font.font_weight=950
	title_font.font_italic=true
	add_child(world)
	room.name="Session"
	add_child(room)
	add_child(ui)
	add_child(mixer)
	add_child(radio)
	testing="--capture" in args or "--practice-check" in args or "--loopback-check" in args
	if not testing:
		var cfg=ConfigFile.new()
		var previous=OS.get_user_data_dir().get_base_dir().path_join(OLD_SAVE)
		if cfg.load(SAVE)==OK or cfg.load(previous)==OK:load_preferences(cfg)
	var ips=Room.ips()
	ip=ips[0]
	for addr in ips:
		if Room.local_ip(addr):
			ip=addr
			break
	mixer.muted=muted
	if DisplayServer.get_name()!="headless":
		radio.set_mix(muted)
		get_window().files_dropped.connect(radio.drop)
	world.detail(high)
	room.changed.connect(refresh)
	room.effect.connect(event)
	refresh()
	if args.size()==3 and args[0]=="--loopback-check" and DisplayServer.get_name()=="headless":
		harness=preload("res://src/loopback.gd").new(room,get_tree(),args.slice(1))
	elif "--capture" in args or "--practice-check" in args:
		var checks=preload("res://src/checks.gd").new()
		add_child(checks)
		checks.launch(self,args)

func _notification(what):
	if what!=NOTIFICATION_WM_CLOSE_REQUEST or closing or not is_node_ready():return
	closing=true
	process_mode=Node.PROCESS_MODE_DISABLED
	room.changed.disconnect(refresh)
	room.leave()
	mixer.stop()
	radio.stop()
	# Let pending audio buffers and queued child deletions finish before teardown.
	get_tree().create_timer(.45).timeout.connect(get_tree().quit)

func load_preferences(cfg:ConfigFile):
	var nickname=cfg.get_value("garage","name","Driver")
	if nickname is String:driver.name=nickname.strip_edges().replace("\n"," ").left(14)
	var max_index={"paint":World.PAINT.size()-1,"rim":World.RIMS.size()-1,"wing":1}
	for key in max_index:
		var choice=cfg.get_value("garage",key,0)
		driver[key]=clampi(choice,0,max_index[key]) if choice is int else 0
	var video=cfg.get_value("settings","high",true)
	var music=cfg.get_value("settings","music",2)
	radio.level=clampi(music,0,2) if music is int else 2
	var silence=cfg.get_value("settings","muted",false)
	high=video if video is bool else true
	muted=silence if silence is bool else false
	var address=cfg.get_value("network","last","")
	var saved_port=cfg.get_value("network","port","7250")
	endpoint=address.left(32) if address is String else ""
	port=saved_port if saved_port is String and saved_port.is_valid_int() else "7250"

func save():
	if testing:return
	var cfg=ConfigFile.new()
	for key in driver:cfg.set_value("garage",key,driver[key])
	cfg.set_value("settings","high",high)
	cfg.set_value("settings","muted",muted)
	cfg.set_value("settings","music",radio.level)
	cfg.set_value("network","last",endpoint)
	cfg.set_value("network","port",port)
	cfg.save(SAVE)

func place(parent,element,x,y,w,h):
	parent.add_child(element)
	element.position=Vector2(x,y)
	element.size=Vector2(w,h)
	return element

func rect(x,y,w,h,color,parent=page):
	var r=ColorRect.new()
	r.color=Color(color)
	r.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return place(parent,r,x,y,w,h)

func text(msg,x,y,w,h,sz,color=WHITE,font=bold,align=HORIZONTAL_ALIGNMENT_LEFT,parent=page):
	# Title faces differ by system. Shrink a wider fallback instead of clipping it.
	if font==title_font:
		while sz>20 and font.get_string_size(msg,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x>w:sz-=1
	var l=Label.new()
	l.text=msg
	l.add_theme_font_override("font",font)
	l.add_theme_font_size_override("font_size",sz)
	l.add_theme_color_override("font_color",Color(color))
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	l.horizontal_alignment=align
	l.clip_text=true
	return place(parent,l,x,y,w,h)

func style(color,border="00000000",width=0):
	var s=StyleBoxFlat.new()
	s.bg_color=Color(color)
	s.border_color=Color(border)
	s.set_border_width_all(width)
	s.set_corner_radius_all(5)
	return s

func button(msg,x,y,w,h,fn,kind=0,parent=page):
	var b=Button.new()
	b.text=msg
	b.focus_mode=Control.FOCUS_NONE
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font",bold)
	b.add_theme_font_size_override("font_size",20 if h>=50 else 16)
	var base=[style("202d3df8","566271",1),style(RED),style("101722bd","bbc4d17f",1)][kind]
	b.add_theme_stylebox_override("normal",base)
	b.add_theme_stylebox_override("hover",style("ff7647" if kind==1 else "384859","d4e5f3",1))
	b.add_theme_stylebox_override("pressed",style("c94422" if kind==1 else "192432"))
	b.add_theme_stylebox_override("disabled",style("303748"))
	b.add_theme_color_override("font_color",Color(WHITE))
	b.pressed.connect(func():mixer.play("clack",-22,1.7))
	b.pressed.connect(fn)
	return place(parent,b,x,y,w,h)

func field(value,hint,x,y,w,limit,fn):
	var line=LineEdit.new()
	line.text=value
	line.placeholder_text=hint
	line.max_length=limit
	line.add_theme_font_override("font",normal_font)
	line.add_theme_font_size_override("font_size",24)
	var base=style("101a28","627181",1)
	base.content_margin_left=15
	line.add_theme_stylebox_override("normal",base)
	line.add_theme_stylebox_override("focus",style("1a2839",RED,2))
	line.text_changed.connect(fn)
	line.text_submitted.connect(func(_value):line.release_focus())
	return place(page,line,x,y,w,56)

func backdrop():
	var grad=Gradient.new()
	grad.offsets=PackedFloat32Array([0,.26,.55,1])
	grad.colors=PackedColorArray([Color("090f19ff"),Color("0b1220f3"),Color("0f162300"),Color("0f162300")])
	var tex=GradientTexture2D.new()
	tex.gradient=grad
	var shade=TextureRect.new()
	shade.texture=tex
	shade.mouse_filter=Control.MOUSE_FILTER_IGNORE
	place(page,shade,0,0,1440,900)
	rect(0,827,1440,73,"0c131ff5")
	text(HELP,44,839,1352,45,18,"e3e8ee",bold,HORIZONTAL_ALIGNMENT_CENTER)
	for i in 3:
		var stripe=rect(76+19*i,51,12,30,[RED,"ff9d39","ffd978"][i])
		stripe.rotation=.33
	text("CLUB   /   LAN COMBAT     v"+ProjectSettings.get_setting("application/config/version"),147,43,370,48,18,WHITE)
	button("MUSIC   "+radio.LEVELS[radio.level].to_upper(),900,42,151,43,toggle_music,2)
	button("AUDIO   "+("OFF" if muted else "ON"),1064,42,145,43,toggle_sound,2)
	button("VIDEO   "+("HIGH" if high else "LOW"),1220,42,151,43,toggle_video,2)

func toggle_music():
	radio.level=(radio.level+1)%radio.LEVELS.size()
	radio.set_mix(muted)
	save()
	if paused:pause_menu()
	else:refresh()

func toggle_sound():
	muted=not muted
	mixer.muted=muted
	radio.set_mix(muted)
	if muted:mixer.stop()
	save()
	if paused:pause_menu()
	else:refresh()

func toggle_video():
	high=not high
	world.detail(high,room)
	save()
	if paused:pause_menu()
	else:refresh()

func refresh():
	if room.mode=="battle" and was=="battle":
		if room.error:notice(room.error)
		return
	if page:
		ui.remove_child(page)
		page.queue_free()
	page=Control.new()
	ui.add_child(page)
	page.size=Vector2(1440,900)
	overlay=null
	paused=false
	hud.clear()
	if room.mode!="battle":
		if was=="battle":mixer.stop()
		world.show_car(driver)
		backdrop()
	if room.mode=="home" and was!="home":subpage="main"
	was=room.mode
	match room.mode:
		"home":home()
		"joining":
			text("CONNECTING",66,223,560,95,78,WHITE,title_font)
			text(room.address,70,333,510,54,26,MINT)
			button("Cancel",70,433,365,58,room.leave)
		"lobby":lobby()
		"battle":
			last_count=4
			last_hud_tick=-999
			fire=false
			reset=false
			toast=""
			world.build(room)
			make_hud()
		"results":
			mixer.play("count",-16,.78)
			results()
	if room.error and room.mode!="battle":
		var l=text(room.error,70,745,505,70,18,"ffb598")
		l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART

func show_sub(value):
	subpage=value
	room.error=""
	refresh()

func home():
	if subpage=="main":
		text("WRECKMATES",60,158,590,143,112,WHITE,title_font)
		rect(70,297,58,6,RED)
		text("ARENA COMBAT    /    3 DRIVERS",70,314,410,42,17,GREY)
		text("DRIVER NAME",70,410,420,30,16,GREY)
		field(driver.name,"Your name",70,449,395,14,func(v):driver.name=v)
		button("Create Room",70,531,395,66,show_sub.bind("host"),1)
		button("Join Room",70,610,395,66,show_sub.bind("join"))
		button("Solo Practice",70,689,247,48,solo,2)
		button("Credits",329,689,136,48,credits,2)
	else:
		var creating=subpage=="host"
		text("HOST ROOM" if creating else "JOIN ROOM",64,164,560,120,83,WHITE,title_font)
		if creating:
			text("LOCAL INTERFACE",70,314,375,30,17,GREY)
			button(ip+"     ›",70,352,404,53,cycle_ip)
			text("UDP PORT",70,426,345,30,17,GREY)
			field(port,"7250",70,466,404,5,func(v):port=v)
		else:
			text("HOST IP AND PORT",70,324,390,30,17,GREY)
			field(endpoint,"192.168.1.20:7250",70,370,410,22,func(v):endpoint=v)
			text("Use the address on your host’s lobby screen.",70,430,515,47,19,GREY,normal_font)
		button("Open Lobby" if creating else "Connect",70,552,404,63,connect_room.bind(creating),1)
		button("Back",70,633,404,49,show_sub.bind("main"),2)
	garage()

func credits():
	var panel=place(page,Control.new(),0,0,1440,900)
	panel.mouse_filter=Control.MOUSE_FILTER_STOP
	rect(0,0,1440,900,"080e1afc",panel)
	text("CREDITS",110,45,850,90,62,WHITE,title_font,HORIZONTAL_ALIGNMENT_LEFT,panel)
	var content=RichTextLabel.new()
	var body=""
	content.add_theme_font_size_override("normal_font_size",21)
	content.selection_enabled=true
	body=FileAccess.get_file_as_string("res://credits.txt")+"\n"+Engine.get_license_text()
	for notice in Engine.get_copyright_info():
		body+="\n"+notice.name+"\n"
		for part in notice.parts:
			body+="\n".join(part.copyright)+"\n"+part.license+"\n"
	var licenses=Engine.get_license_info()
	for key in licenses:body+="\n"+key+"\n"+licenses[key]+"\n"
	content.text=body
	place(panel,content,115,154,1200,669)
	button("Back",1152,63,170,52,panel.queue_free,1,panel)

func garage():
	rect(643,657,728,133,"0c1421eb")
	rect(643,657,6,133,RED)
	text("BODY PAINT",674,677,230,29,15,GREY)
	for i in World.PAINT.size():
		var b=button("",675+i*46,718,36,38,cosmetic.bind("paint",i))
		b.add_theme_stylebox_override("normal",style(World.PAINT[i],WHITE,3 if i==driver.paint else 0))
		b.add_theme_stylebox_override("hover",style(World.PAINT[i],WHITE,2))
	text("WHEELS",972,677,165,29,15,GREY)
	button(["Alloy","Carbon","Gold"][driver.rim]+"   ›",971,713,162,48,cosmetic.bind("rim",(driver.rim+1)%3))
	text("REAR WING",1155,677,176,29,15,GREY)
	button(["Stock","Sport"][driver.wing]+"   ›",1154,713,186,48,cosmetic.bind("wing",1-driver.wing))

func cosmetic(key,val):
	driver[key]=val
	save()
	refresh()

func cycle_ip():
	var ips=Room.ips()
	ip=ips[(ips.find(ip)+1)%ips.size()]
	refresh()

func identify():
	driver.name=driver.name.strip_edges()
	if driver.name.is_empty():driver.name="Driver"
	room.profile=driver.duplicate()
	save()

func connect_room(creating):
	identify()
	if creating:room.create(ip,int(port) if port.is_valid_int() else 0)
	else:room.join(endpoint)

func solo():
	identify()
	room.solo()

func select_map(change):
	room.map=posmod(room.map+change,3)
	room.sync_room()

func lobby():
	var solo_only=room.practice
	text("PRACTICE" if solo_only else "BATTLE LOBBY",64,111,600,112,80,WHITE,title_font)
	text("OPPONENTS" if solo_only else "HOST   /   UDP",71,229,175,35,16,GREY)
	text("2 CPU drivers" if solo_only else room.address,220,225,390,44,24,MINT)
	for i in range(3):
		var y=284+i*57
		rect(70,y,470,49,"182435ed")
		if i<room.roster.size():
			var id=room.roster.keys()[i]
			var d=room.roster[id]
			rect(70,y,7,49,World.PAINT[d.paint])
			text(d.name+("  ·  You" if id==room.me else ""),92,y,265,49,19)
			text("HOST" if id==1 else ("CPU" if id<0 else ("READY" if d.ready else "WAITING")),365,y,154,49,15,MINT if d.ready else GREY,bold,HORIZONTAL_ALIGNMENT_RIGHT)
		else:text("Open slot" if not solo_only else "—",92,y,410,49,17,GREY,normal_font)
	text("ARENA",70,470,260,35,16,GREY)
	text("MINUTES",428,470,114,35,16,GREY)
	if room.host:
		button("‹",70,511,48,54,select_map.bind(-1))
		button("›",333,511,48,54,select_map.bind(1))
		button(str(room.minutes)+"   ›",424,511,116,54,func():
			room.minutes={1:3,3:5,5:10,10:1}[room.minutes]
			room.sync_room())
		var start=button("Start Battle" if room.can_start() else "Waiting for drivers",70,602,470,64,room.start,1)
		start.disabled=not room.can_start()
	else:
		text(str(room.minutes),428,511,100,52,24)
		var ready=room.roster[room.me].ready
		button("Cancel Ready" if ready else "Ready Up",70,602,470,64,func():room.set_ready.rpc_id(1,not ready),1)
	text(Battle.MAPS[room.map],119,509,214,56,24,WHITE,bold,HORIZONTAL_ALIGNMENT_CENTER)
	button("Close Room" if room.host else "Leave Room",70,686,470,48,room.leave,2)
	rect(715,682,645,90,"0c1421ed")
	text("0%d   /   %s"%[room.map+1,Battle.MAPS[room.map].to_upper()],745,694,400,66,32,WHITE,title_font)
	text("MOST KNOCKOUTS",1120,697,215,60,20,MINT,bold,HORIZONTAL_ALIGNMENT_RIGHT)

func clock(ticks:int):
	return "%02d:%02d"%[ceili(ticks/60.0)/60,ceili(ticks/60.0)%60]

func results():
	text("ROUND OVER",63,141,595,120,76,WHITE,title_font)
	text(Battle.MAPS[room.map].to_upper()+"    /    "+str(room.minutes)+(" MINUTE" if room.minutes==1 else " MINUTES"),70,270,480,45,20,MINT)
	rect(70,308,494,32,"0a121fee")
	text("PLAYER",122,310,200,28,15,GREY)
	text("KNOCKOUTS",332,310,126,28,15,GREY,bold,HORIZONTAL_ALIGNMENT_CENTER)
	text("DEATHS",462,310,94,28,15,GREY,bold,HORIZONTAL_ALIGNMENT_CENTER)
	var i=0
	for entry in room.battle.scores:
		var y=340+i*82
		rect(70,y,494,70,"142031ee")
		text("★" if entry[1]==room.battle.scores[0][1] else "·",80,y,36,70,28,RED,title_font,HORIZONTAL_ALIGNMENT_CENTER)
		text(room.entrants[entry[0]].name,122,y,205,70,19).text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		text(str(entry[1]),332,y,126,70,23,MINT,bold,HORIZONTAL_ALIGNMENT_CENTER)
		text(str(entry[2]),462,y,94,70,21,WHITE,bold,HORIZONTAL_ALIGNMENT_CENTER)
		i+=1
	if room.host:button("Rematch in Lobby",70,609,494,63,room.rematch,1)
	else:text("Waiting for host to return to lobby",70,609,530,63,21,GREY)
	button("Leave Room",70,690,494,46,room.leave,2)

func make_scoreboard():
	var rows=room.battle.cars.size()
	rect(35,35,396,42+rows*35,"0a121fee")
	text("PLAYER",53,35,220,36,16,GREY)
	text("KNOCKOUTS",297,35,134,36,16,GREY,bold,HORIZONTAL_ALIGNMENT_CENTER)
	rect(35,70,396,1,"39495b")
	rect(35,71,396,35,"163335")
	rect(35,71,4,35,MINT)
	rect(296,44,1,24+rows*35,"384956")
	hud.scores=[]
	for i in rows:
		var y=71+i*35
		var color=MINT if i==0 else WHITE
		var player=text("",53,y,180 if i==0 else 230,35,20,color)
		player.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		if i==0:
			var width=bold.get_string_size(room.roster[room.me].name,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x
			var x=53+minf(width,180)+10
			rect(x,y+7,43,21,MINT)
			text("YOU",x,y+6,43,22,13,DARK,bold,HORIZONTAL_ALIGNMENT_CENTER)
		var count=text("",297,y,134,35,22,color,bold,HORIZONTAL_ALIGNMENT_CENTER)
		hud.scores.append({"player":player,"count":count})

func make_hud():
	make_scoreboard()
	hud.health=text("",1102,134,301,47,22,WHITE,bold,HORIZONTAL_ALIGNMENT_RIGHT)
	hud.health.add_theme_constant_override("outline_size",6)
	rect(1100,183,305,10,"301e29")
	hud.bar=rect(1100,183,305,10,MINT)
	rect(1101,35,304,91,"0a121fee")
	text(room.roster[room.me].name,1119,42,259,30,19,GREY,bold,HORIZONTAL_ALIGNMENT_RIGHT)
	hud.clock=text("",1122,68,256,52,32,WHITE,bold,HORIZONTAL_ALIGNMENT_RIGHT)
	rect(1082,641,323,181,"0a121fee")
	hud.speed=text("",1092,646,180,95,76,WHITE,title_font,HORIZONTAL_ALIGNMENT_RIGHT)
	text("KM/H",1290,687,110,40,20,GREY)
	rect(1104,745,278,2,"3a4656")
	hud.power=text("",1107,751,193,60,23,MINT)
	text("SPACE",1304,751,96,60,16,GREY)
	hud.info=text("",455,45,530,55,25,WHITE,bold,HORIZONTAL_ALIGNMENT_CENTER)
	hud.centre=text("",190,206,1060,145,87,WHITE,title_font,HORIZONTAL_ALIGNMENT_CENTER)
	hud.notice=text("",304,725,832,67,28,WHITE,bold,HORIZONTAL_ALIGNMENT_CENTER)
	for l in [hud.info,hud.centre,hud.notice]:
		l.add_theme_color_override("font_outline_color",Color("101723"))
		l.add_theme_constant_override("outline_size",8)
	rect(0,847,1440,53,"0c131fe8")
	text(HELP,0,847,1440,53,17,GREY,bold,HORIZONTAL_ALIGNMENT_CENTER)
	hud.performance=text("",48,186,340,40,19,WHITE)
	hud.performance.add_theme_constant_override("outline_size",6)
	hud.hit=rect(0,0,1440,900,"ff300000")

func pause_menu():
	paused=true
	if is_instance_valid(overlay):overlay.queue_free()
	overlay=place(page,Control.new(),0,0,1440,900)
	rect(0,0,1440,900,"080f1aca",overlay)
	text("OPTIONS",480,166,480,115,82,WHITE,title_font,HORIZONTAL_ALIGNMENT_CENTER,overlay)
	text("The battle continues while this menu is open.",385,283,670,50,21,GREY,normal_font,HORIZONTAL_ALIGNMENT_CENTER,overlay)
	button("Resume",517,372,406,64,resume,1,overlay)
	button("Video   "+("High" if high else "Low"),517,456,196,56,toggle_video,0,overlay)
	button("Audio   "+("Off" if muted else "On"),728,456,195,56,toggle_sound,0,overlay)
	button("Music   "+radio.LEVELS[radio.level],517,526,196,56,toggle_music,0,overlay)
	button("Next track   N",728,526,195,56,radio.advance,0,overlay)
	text("Drop MP3, Ogg or WAV files here to play your own music",338,589,764,37,18,GREY,normal_font,HORIZONTAL_ALIGNMENT_CENTER,overlay)
	button("Exit Practice" if room.practice else ("End Room for Everyone" if room.host else "Leave Room"),517,646,406,60,room.leave,2,overlay)

func resume():
	overlay.queue_free()
	paused=false

func _unhandled_key_input(event_data):
	if not event_data.pressed or event_data.echo:return
	match event_data.keycode:
		KEY_ESCAPE:
			if room.mode=="battle":
				if paused:resume()
				else:pause_menu()
			elif room.mode=="joining":room.leave()
			elif room.mode=="home":show_sub("main")
		KEY_N:
			radio.advance()
			if room.mode=="battle":notice(radio.title)
		KEY_F3:
			show_fps=not show_fps
		KEY_F11:
			var win=get_window()
			win.mode=Window.MODE_WINDOWED if win.mode==Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN

func notice(msg):
	toast=msg
	until=Time.get_ticks_msec()+2000

func event(info):
	mixer.event(info,room.me)
	world.burst(info)
	if info[2]==room.me and info[0] in ["Crash","Mine hit","Knocked out"]:
		world.shake=.12 if info[0]=="Crash" else .24
	if info[0] in ["Wall hit","Crash"]:return
	if info[0]=="Knocked out":
		var by=room.entrants[info[3]].name
		notice(by+" knocked out "+room.entrants[info[2]].name)
	elif info[2]==room.me or info[2]==0:notice(info[0])
	elif info[0]=="Respawned":notice(room.entrants[info[2]].name+" returned")
	elif info.size()>3 and info[3]==room.me:notice(info[0])

func _input(e):
	if room.mode=="battle" and not paused and e is InputEventKey and e.pressed and not e.echo:
		var sim=room.battle
		var c=sim.cars[room.me]
		if sim.tick<0 or c.dead:return
		if e.keycode==KEY_SPACE:
			var armed=c.power>0 and c.cool<=sim.tick
			fire=armed
			mixer.play("clack",-14 if armed else -18,1.18 if armed else .63)
			if c.power and not armed:notice("Power is still arming")
			elif not armed:notice("Drive through a ? box to arm up")
		if e.keycode==KEY_R:
			reset=true
			if absf(c.v)>=2:notice("Stop to reset")
			elif c.reset>room.battle.tick:notice("Reset available in %d s"%ceili((c.reset-room.battle.tick)/60.0))

func _physics_process(_dt):
	if harness:
		harness.step()
		return
	if room.mode!="battle":return
	var gas=int(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP))-int(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN))
	var turn=int(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT))-int(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT))
	if paused:room.submit(0,0,false,false)
	else:room.submit(gas,turn,fire,reset,Input.is_key_pressed(KEY_SHIFT))
	fire=false
	reset=false

func _process(dt):
	if room.mode!="battle":return
	world.update(room,dt)
	mixer.update(room,dt)
	var sim=room.battle
	var c=sim.cars[room.me]
	var t=sim.tick
	if t==last_hud_tick:return
	last_hud_tick=t
	hud.performance.text="%d FPS   /   %s"%[Engine.get_frames_per_second(),"HIGH" if high else "LOW"] if show_fps else ""
	var ids=[room.me]
	for id in sim.cars:
		if id!=room.me:ids.append(id)
	for i in hud.scores.size():
		var row=hud.scores[i]
		if i<ids.size():
			var id=ids[i]
			row.player.text=room.roster[id].name
			row.count.text=str(sim.cars[id].kos)
		else:
			row.player.text=""
			row.count.text=""
	hud.clock.text=clock(sim.limit-maxi(0,t))
	hud.health.text="ARMOR    %d"%c.hp
	hud.bar.size.x=c.hp*3.05
	hud.bar.color=Color(MINT if c.hp>40 else RED)
	hud.speed.text=str(roundi(absf(c.v)*3.6))
	hud.power.text=Battle.POWER[c.power].to_upper()
	if c.power>0 and c.cool>t and t>=0:hud.power.text="ARMING  %.1f"%[(c.cool-t)/60.0]
	var effects=PackedStringArray()
	if absf(c.slip)>.14:effects.append("DRIFT")
	for effect in ["saw","slow","protected"]:
		if t>=0 and c[effect]>t:effects.append(("CHAINSAW" if effect=="saw" else effect.to_upper())+" %.1f s"%[(c[effect]-t)/60.0])
	hud.info.text="   ".join(effects)
	hud.notice.text=toast if until>Time.get_ticks_msec() else ""
	hud.hit.color=Color(1,.15,.03,clampf((c.flash-maxi(0,t))/70.0,0,.3))
	var msg=""
	if t<0:
		var sec=ceili(-t/60.0)
		msg=str(sec) if room.awaiting.is_empty() else "LOADING"
		if sec!=last_count and room.awaiting.is_empty():
			last_count=sec
			mixer.play("count",-24,.89+.05*(3-sec))
	elif c.dead>0:msg="RESPAWN   %.1f"%[maxf(0,(c.dead-t)/60.0)]
	elif t<45:msg="FIGHT!"
	hud.centre.text=msg
