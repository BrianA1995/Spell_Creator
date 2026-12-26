extends Node
## Songs and sound effects (rendered by pixel-yak into assets/sound).
var _music := AudioStreamPlayer.new()
var _pool: Array[AudioStreamPlayer] = []
var _last := {}
var song := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n in ["Music", "Sfx"]:
		if AudioServer.get_bus_index(n) < 0: AudioServer.add_bus(); AudioServer.set_bus_name(AudioServer.bus_count - 1, n)
	_music.bus = "Music"; add_child(_music)
	for i in 16: var a := AudioStreamPlayer.new(); a.bus = "Sfx"; add_child(a); _pool.append(a)
	volumes()

func volumes() -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), linear_to_db(maxf(0.0001, Save.p.set.music * 0.55)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Sfx"), linear_to_db(maxf(0.0001, Save.p.set.sfx * 0.8)))

func music(id: String) -> void:
	if id == song: return
	song = id
	var s: AudioStreamWAV = load("res://assets/sound/song_%s.wav" % id)
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD; s.loop_begin = 0; s.loop_end = int(s.get_length() * s.mix_rate)
	_music.stream = s; _music.play()

func play(id: String, pitch := 1.0) -> void:
	var t := Time.get_ticks_msec()
	if t - _last.get(id, -999) < 45: return # the same sound many times at once is only louder
	_last[id] = t
	for a in _pool:
		if not a.playing: a.stream = load("res://assets/sound/%s.wav" % id); a.pitch_scale = pitch * randf_range(0.95, 1.05); a.play(); return
