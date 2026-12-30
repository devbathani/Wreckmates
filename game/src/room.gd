extends Node
const Battle = preload("res://src/battle.gd")
const VERSION = 4
signal changed
signal effect(info:Array)
var roster := {}
var entrants := {}
var profile := {}
var host := false
var active := false
var mode := "home"
var error := ""
var address := ""
var map := 0
var minutes := 3
var epoch := 0
var battle:Battle
var me := 1
var deadline := 0
var incoming := {}
var sequence := 0
var local_gas := 0
var last_input := {}
var last_action := {}
var last_heard := {}
var awaiting := {}
var ai
var practice:=false

func _ready():
	multiplayer.peer_connected.connect(connected)
	multiplayer.peer_disconnected.connect(disconnected)
	multiplayer.connected_to_server.connect(func():
		me=multiplayer.get_unique_id()
		register.rpc_id(1,VERSION,profile))
	multiplayer.connection_failed.connect(func():leave("Connection failed. Check IP, UDP port and Wi-Fi."))
	multiplayer.server_disconnected.connect(func():leave("Host disconnected or closed the room."))

static func ips() -> Array:
	var addresses = []
	for ip in IP.get_local_addresses():
		if ip.contains(":") or ip.begins_with("127.") or ip.begins_with("169.254."):continue
		addresses.append(ip)
	if addresses.is_empty():addresses.append("127.0.0.1")
	return addresses

static func local_ip(ip:String) -> bool:
	if not ip.is_valid_ip_address() or ip.contains(":"):return false
	var a = ip.split(".")
	return a[0] in ["10","127"] or (a[0]=="192" and a[1]=="168") or (a[0]=="172" and int(a[1]) in range(16,32)) or (a[0]=="169" and a[1]=="254")

func solo():
	host=true
	practice=true
	me=1
	address="Offline"
	roster={1:profile.duplicate(),
		-1:{"name":"Cinder","paint":1,"rim":1,"wing":1,"ready":true},
		-2:{"name":"Indigo","paint":3,"rim":2,"wing":0,"ready":true}}
	roster[1].ready=true
	mode="lobby"
	error=""
	changed.emit()

func create(ip:String,port:int):
	if not local_ip(ip) or port<1024 or port>65535:
		leave("Select a private IPv4 address and port 1024–65535.")
		return
	var peer := ENetMultiplayerPeer.new()
	peer.set_bind_ip(ip)
	if peer.create_server(port,2)!=OK:
		leave("Cannot bind this address. Try another interface or port.")
		return
	multiplayer.multiplayer_peer=peer
	host=true
	active=true
	me=1
	address=ip+":"+str(port)
	roster={1:profile.duplicate()}
	roster[1].ready=true
	mode="lobby"
	error=""
	changed.emit()

func join(endpoint:String):
	var parts = endpoint.strip_edges().split(":")
	if parts.size()!=2 or not local_ip(parts[0]) or not parts[1].is_valid_int() or int(parts[1])<1024 or int(parts[1])>65535:
		leave("Enter a LAN address such as 192.168.1.20:7250.")
		return
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(parts[0],int(parts[1]))!=OK:
		leave("Cannot create the LAN connection.")
		return
	multiplayer.multiplayer_peer=peer
	address=endpoint
	active=true
	mode="joining"
	error=""
	deadline=Time.get_ticks_msec()+8000
	changed.emit()

func leave(reason:String=""):
	if active:
		active=false
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer=OfflineMultiplayerPeer.new()
	host=false
	practice=false
	ai=null
	mode="home"
	error=reason
	roster={}
	entrants={}
	battle=null
	awaiting.clear()
	incoming.clear()
	me=1
	changed.emit()

func connected(id:int):
	if not host:return
	if mode!="lobby" or roster.size()>=3:
		incoming[id]=Time.get_ticks_msec()+1500
		denied.rpc_id(id,"Round already underway or room full.")
		return
	incoming[id]=Time.get_ticks_msec()+6000
	changed.emit()

func disconnected(id:int):
	if not host:return
	incoming.erase(id)
	awaiting.erase(id)
	if not roster.has(id):
		changed.emit()
		return
	error=roster[id].name+" left the room."
	roster.erase(id)
	if battle:battle.drop(id)
	sync_room()

@rpc("any_peer","call_remote","reliable")
func register(version:int,details:Dictionary):
	if not host:return
	var id = multiplayer.get_remote_sender_id()
	if not incoming.has(id):return
	if version!=VERSION or mode!="lobby" or roster.size()>=3:
		denied.rpc_id(id,"Room unavailable. Check version or wait for the lobby.")
		return
	if not details.get("name") is String:return
	for key in ["paint","rim","wing"]:
		if not details.get(key) is int:return
	var nickname:String = details.name.strip_edges().replace("\n"," ").left(14)
	if nickname.is_empty():nickname="Driver"
	roster[id]={"name":nickname,"paint":clampi(details.paint,0,5),"rim":clampi(details.rim,0,2),"wing":clampi(details.wing,0,1),"ready":false}
	incoming.erase(id)
	sync_room()

@rpc("authority","call_remote","reliable")
func denied(reason:String):
	leave(reason)

func sync_room():
	for id in roster:
		if id>1:lobby.rpc_id(id,roster,map,minutes,error)
	changed.emit()

@rpc("authority","call_remote","reliable")
func lobby(players:Dictionary,arena:int,duration:int,note:String):
	roster=players
	map=arena
	minutes=duration
	error=note
	if mode=="joining":mode="lobby"
	if battle:
		for id in battle.cars.keys():
			if not roster.has(id):battle.drop(id)
	changed.emit()

@rpc("any_peer","call_remote","reliable")
func set_ready(value:bool):
	var id = multiplayer.get_remote_sender_id()
	if host and mode=="lobby" and roster.has(id):
		roster[id].ready=value
		sync_room()

func can_start() -> bool:
	if not host or mode!="lobby" or not incoming.is_empty():return false
	for player in roster.values():
		if not player.ready:return false
	return true

func start():
	if not can_start():return
	epoch+=1
	awaiting.clear()
	for id in roster:
		if id>1:awaiting[id]=Time.get_ticks_msec()+15000
	if not practice:
		for id in roster:
			if id!=1:begin.rpc_id(id,epoch,roster,map,minutes)
	begin(epoch,roster,map,minutes)

@rpc("authority","call_local","reliable")
func begin(number:int,drivers:Dictionary,arena:int,duration:int):
	epoch=number
	entrants=drivers.duplicate(true)
	map=arena
	minutes=duration
	mode="battle"
	error=""
	sequence=0
	local_gas=0
	last_action.clear()
	last_input.clear()
	last_heard.clear()
	battle=Battle.new(arena,duration,drivers.keys())
	if practice:ai=preload("res://src/practice.gd").new(battle)
	changed.emit()
	if not host:loaded.rpc_id(1,epoch)

@rpc("any_peer","call_remote","reliable")
func loaded(number:int):
	if host and epoch==number:awaiting.erase(multiplayer.get_remote_sender_id())

func submit(gas:int,turn:int,use:bool,reset:bool,drift:bool=false):
	if mode!="battle":return
	local_gas=gas
	if host:
		battle.input(1,gas,turn,use,reset,drift)
	else:
		sequence+=1
		if sequence%2==0:steer.rpc_id(1,epoch,sequence,gas,turn,drift)
		if use or reset:action.rpc_id(1,epoch,sequence,use,reset)

@rpc("any_peer","call_remote","unreliable_ordered",1)
func steer(number:int,seq:int,gas:int,turn:int,drift:bool):
	var id = multiplayer.get_remote_sender_id()
	if not host or mode!="battle" or number!=epoch or not roster.has(id):return
	if seq<=last_input.get(id,0):return
	last_input[id]=seq
	last_heard[id]=battle.tick
	battle.input(id,gas,turn,false,false,drift)

@rpc("any_peer","call_remote","reliable")
func action(number:int,seq:int,use:bool,reset:bool):
	var id = multiplayer.get_remote_sender_id()
	if not host or mode!="battle" or number!=epoch or not roster.has(id):return
	if seq<=last_action.get(id,0):return
	last_action[id]=seq
	var old = battle.controls[id]
	battle.input(id,old[0],old[1],use,reset,old[4])

@rpc("authority","call_remote","unreliable_ordered",2)
func snapshot(number:int,data:Array):
	if number==epoch and mode=="battle" and data[0]>battle.tick:battle.receive(data)

@rpc("authority","call_local","reliable")
func announce(number:int,data:Array):
	if number==epoch and mode=="battle":effect.emit(data)

@rpc("authority","call_local","reliable")
func results(number:int,final_state:Array,order:Array):
	if number!=epoch or mode!="battle":return
	if not host:battle.receive(final_state)
	battle.scores=order
	mode="results"
	changed.emit()

func rematch():
	if not host or mode!="results":return
	for id in roster:roster[id].ready=id<=1
	if not practice:
		for id in roster:
			if id!=1:back.rpc_id(id,roster)
	back(roster)

@rpc("authority","call_local","reliable")
func back(drivers:Dictionary):
	roster=drivers
	mode="lobby"
	battle=null
	error=""
	changed.emit()

func _physics_process(_delta):
	var now = Time.get_ticks_msec()
	if mode=="joining" and now>deadline:
		leave("Timed out. Check Wi-Fi, port, firewall or room capacity.")
	if not host:return
	for pending in [incoming,awaiting]:
		for id in pending.keys():
			if now>pending[id]:
				multiplayer.multiplayer_peer.disconnect_peer(id)
				disconnected(id)
	if mode!="battle" or not awaiting.is_empty():return
	for id in battle.cars:
		if id!=1 and battle.tick-last_heard.get(id,battle.tick)>30:battle.input(id,0,0,false,false)
	if practice:ai.update(battle)
	battle.step()
	# Only admitted peers participate. Pending connections receive no round data.
	for e in battle.events:
		for id in roster:
			if id>1:announce.rpc_id(id,epoch,e)
		announce(epoch,e)
	battle.events.clear()
	if battle.done:
		for id in roster:
			if id>1:results.rpc_id(id,epoch,battle.state(),battle.scores)
		results(epoch,[],battle.scores)
	elif not practice and roster.size()>1 and battle.tick%3==0:
		var packet=battle.state()
		for id in roster:
			if id>1:snapshot.rpc_id(id,epoch,packet)
