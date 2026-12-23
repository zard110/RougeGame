extends Node

# All sources authored at -4 dBFS. Fixed polyphony leaves headroom even when
# music and all five voices coincide at full volume.
const SFX := ["ui_move","ui_accept","cast","recall","slash","dash","shoot",
	"skill","hit","hurt","break","boom","phase","death","heal","clear","choice","win","loss"]
var music := AudioStreamPlayer.new()
var voices:Array[AudioStreamPlayer] = []
var streams := {}
var current := ""
var frame_stamp := {}
var cursor := 0

func _ready() -> void:
	add_child(music)
	for i in 5:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		voices.append(voice)
	for id in SFX:
		streams[id] = load("res://audio/"+id+".wav")
	for id in ["title","battle","boss"]:
		var track:AudioStreamOggVorbis = load("res://audio/"+id+".ogg")
		track.loop = true
		streams[id] = track
	set_volumes(.65,.8)

func set_volumes(music_volume:float,sfx_volume:float) -> void:
	music.volume_linear = clampf(music_volume,0,1)*.43
	for voice in voices:
		voice.volume_linear = clampf(sfx_volume,0,1)*.17

func play_music(track:String) -> void:
	if track==current or not streams.has(track):
		return
	current = track
	music.stream = streams[track]
	music.play()

func play_sfx(id:String) -> void:
	if id not in SFX:
		return
	var frame := Engine.get_physics_frames()
	if frame_stamp.get(id,-1)==frame:
		return
	frame_stamp[id] = frame
	for i in voices.size():
		if not voices[(cursor+i)%voices.size()].playing:
			cursor = (cursor+i)%voices.size()
			break
	var voice := voices[cursor]
	voice.stream = streams[id]
	voice.play()
	cursor = (cursor+1)%voices.size()


func stop_all() -> void:
	music.stop()
	music.stream = null
	for voice in voices:
		voice.stop()
		voice.stream = null
	current = ""

func _exit_tree() -> void:
	stop_all()
	streams.clear()
	# The mixer services stop requests on its own thread. Drain its last buffer.
	OS.delay_msec(75)
