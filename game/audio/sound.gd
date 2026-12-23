extends Node

const SFX := ["ui_move","ui_accept","cast","recall","slash","dash","shoot",
	"skill","hit","hurt","break","boom","phase","death","heal","clear","choice","win","loss"]
const TRACKS := {"title":"theme","battle":"road_theme","mill":"mill_theme","sky":"sky_theme","boss":"duel"}
const TAKES := {
	"hit":[["hit",1.0],["hit_alt",1.0],["hit_heavy",1.0]],
	"slash":[["slash",1.04],["slash_alt",1.08],["slash",.92]],
	"cast":[["cast",1.01],["cast",.92],["cast",1.05],["cast",.96]],
	"recall":[["recall",.97],["recall_alt",1.0],["recall_short",.91]]
}
const CROSSFADE := .72
const RECOVERY := .18
var music := AudioStreamPlayer.new()
var previous := AudioStreamPlayer.new()
var voices:Array[AudioStreamPlayer] = []
var streams := {}
var current := ""
var frame_stamp := {}
var cursor := 0
var sequence := {}
var music_level := .0
var blend := 1.0
var duck := .0
var silent_headless := false

func _ready() -> void:
	# The dummy mixer can outlive a short headless test tree.
	silent_headless = (DisplayServer.get_name()=="headless"
		and AudioServer.get_driver_name()=="Dummy"
		and Engine.get_write_movie_path().is_empty())
	# Keep the long scores compressed on Web. Short effects use Web Audio
	# samples so mixing latency doesn't depend on the game's frame rate.
	if OS.has_feature("web"):
		music.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		previous.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	add_child(music)
	add_child(previous)
	for i in 6:
		var voice := AudioStreamPlayer.new()
		if OS.has_feature("web"): voice.playback_type = AudioServer.PLAYBACK_TYPE_SAMPLE
		add_child(voice)
		voices.append(voice)
	var samples := SFX.duplicate()
	for takes in TAKES.values():
		for take in takes:
			if take[0] not in samples: samples.append(take[0])
	for id in samples:
		streams[id] = load("res://audio/"+id+".wav")
	for id in TRACKS.values():
		if streams.has(id): continue
		var track:AudioStreamOggVorbis = load("res://audio/"+id+".ogg")
		track.loop = true
		streams[id] = track
	set_volumes(.65,.8)
	set_process(false)

func set_volumes(music_volume:float,sfx_volume:float) -> void:
	# Six voices and the two complementary music gains share peak headroom.
	music_level = clampf(music_volume,0,1)*.36
	for voice in voices:
		voice.volume_linear = clampf(sfx_volume,0,1)*.18
	_levels()

func _levels() -> void:
	var level := music_level*(1.0-.29*duck)
	var mix := smoothstep(0,1,blend)
	music.volume_linear = level*mix
	previous.volume_linear = level*(1.0-mix)

func _process(dt:float) -> void:
	blend = minf(1.0,blend+dt/CROSSFADE)
	duck = maxf(0.0,duck-dt/RECOVERY)
	_levels()
	if blend>=1.0:
		if previous.stream:
			previous.stop()
			previous.stream = null
		if duck<=0.0: set_process(false)

func play_music(track:String) -> void:
	if not TRACKS.has(track): return
	var next:String = TRACKS[track]
	if next==current: return
	current = next
	if silent_headless: return
	# When returning to the menu midway through a transition, reverse the
	# existing fade and keep both playback positions intact.
	if previous.stream==streams[next] and previous.playing:
		var temp := music
		music = previous
		previous = temp
		blend = 1.0-blend
	else:
		if music.playing and blend>=.5:
			var temp := music
			music = previous
			previous = temp
		music.stop()
		music.stream = streams[next]
		blend = 0.0 if previous.playing else 1.0
		_levels()
		music.play()
	set_process(true)

func play_sfx(id:String) -> void:
	if silent_headless or id not in SFX: return
	var frame := Engine.get_physics_frames()
	if frame_stamp.get(id,-1)==frame: return
	frame_stamp[id] = frame
	# Reserve the last voice for the actual hit, even on a crowded kill frame.
	var voice := voices[-1]
	if id!="hit":
		var count := voices.size()-1
		for i in count:
			if not voices[(cursor+i)%count].playing:
				cursor = (cursor+i)%count
				break
		voice = voices[cursor]
		cursor = (cursor+1)%count
	if id in ["hit","break","hurt"] and voice.volume_linear>0.0:
		duck = 1.0
		_levels()
		set_process(true)
	var sample := id
	voice.pitch_scale = 1.0
	if TAKES.has(id):
		var i:int = sequence.get(id,0)
		var take:Array = TAKES[id][i]
		sample = take[0]
		voice.pitch_scale = take[1]
		sequence[id] = (i+1)%TAKES[id].size()
	voice.stream = streams[sample]
	voice.play()

func stop_all() -> void:
	set_process(false)
	for player in voices+[music,previous]:
		player.stop()
		player.stream = null
	current = ""
	blend = 1.0
	duck = 0.0

func _exit_tree() -> void:
	stop_all()
	streams.clear()
	if not silent_headless and not OS.has_feature("web"):
		OS.delay_msec(75)
