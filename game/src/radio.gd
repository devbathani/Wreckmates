extends AudioStreamPlayer
# Local only. Dropped files are never copied into the project or the LAN roster.
const TRACKS = [
	preload("res://assets/music/CopperCoast.mp3"),
	preload("res://assets/music/NightSignal.mp3")
]
const TITLES = ["Copper Coast","Night Signal"]
const LEVELS = ["Off","Soft","On"]
var level:=2
var silenced:=false
var index:=-1
var local_files:=PackedStringArray()
var title:=""

func _ready():
	finished.connect(advance)

func set_mix(mute:bool):
	silenced=mute
	stream_paused=mute or level==0
	if not stream_paused and stream==null:advance()

func _process(dt):
	if not stream_paused:
		volume_db=move_toward(volume_db,-24.0 if level==1 else -17.0,dt*45.)

func drop(paths:PackedStringArray):
	var accepted=PackedStringArray()
	for path in paths:
		if path.get_extension().to_lower() in ["mp3","ogg","wav"] and FileAccess.file_exists(path):
			accepted.append(path)
	if accepted.is_empty():return
	local_files=accepted
	index=-1
	advance()

func advance():
	var count=local_files.size()+TRACKS.size()
	for i in count:
		index=(index+1)%count
		var next:AudioStream
		if index<local_files.size():
			var path=local_files[index]
			if not FileAccess.file_exists(path):continue
			match path.get_extension().to_lower():
				"mp3":next=AudioStreamMP3.load_from_file(path)
				"ogg":next=AudioStreamOggVorbis.load_from_file(path)
				"wav":next=AudioStreamWAV.load_from_file(path)
			if next==null:continue
			if next is AudioStreamWAV:next.loop_mode=AudioStreamWAV.LOOP_DISABLED
			else:next.loop=false
			title=path.get_file().get_basename().left(24)
		else:
			next=TRACKS[index-local_files.size()]
			title=TITLES[index-local_files.size()]
		stream=next
		volume_db=-46
		play()
		stream_paused=silenced or level==0
		return
