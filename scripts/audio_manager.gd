class_name AudioManager
extends Node
## Owns music, ambience and a pooled set of one-shot sound effects.

var music_players: Array = []
var ambience_player: AudioStreamPlayer
var sfx_players: Array = []
var streams: Dictionary = {}
var music_name := ""
var ambience_name := ""
var music_slider := 0.65
var sfx_slider := 0.8
var ambience_slider := 0.75
var _sfx_next := 0
var _fade_speed := 1.6


func _ready() -> void:
	_preload()
	for i in range(2):
		var p := AudioStreamPlayer.new()
		p.volume_db = -80.0
		add_child(p)
		music_players.append(p)
	ambience_player = AudioStreamPlayer.new()
	ambience_player.volume_db = -80.0
	add_child(ambience_player)
	for i in range(12):
		var s := AudioStreamPlayer.new()
		add_child(s)
		sfx_players.append(s)
	set_process(true)


func _preload() -> void:
	var names := [
		"amb_pinewood", "amb_mistcove", "amb_emberpier", "music_menu", "music_play",
		"sfx_cast", "sfx_splash", "sfx_splash_big", "sfx_bite", "sfx_strike",
		"sfx_reel_tick", "sfx_reel_drag", "sfx_line_snap", "sfx_catch", "sfx_quest",
		"sfx_coin", "sfx_ui", "sfx_fail", "sfx_jump", "sfx_ripple", "sfx_levelup",
	]
	for n in names:
		var path := "res://assets/audio/%s.wav" % n
		if ResourceLoader.exists(path):
			var st = load(path)
			if st is AudioStreamWAV:
				if n.begins_with("music_") or n.begins_with("amb_"):
					st.loop_mode = AudioStreamWAV.LOOP_FORWARD
					st.loop_begin = 0
					st.loop_end = int(round(st.get_length() * float(st.mix_rate)))
			streams[n] = st


func apply_settings(settings: Dictionary) -> void:
	music_slider = float(settings.get("music", 0.65))
	sfx_slider = float(settings.get("sfx", 0.8))
	ambience_slider = float(settings.get("ambience", 0.75))
	_update_ambience_volume()
	for p in sfx_players:
		p.volume_db = _sfx_db(0.0) if sfx_slider > 0.001 else -80.0


func _music_linear(slider: float) -> float:
	return pow(clampf(slider, 0.0, 1.0), 1.25) * 0.72


func _amb_linear(slider: float) -> float:
	return pow(clampf(slider, 0.0, 1.0), 1.2) * 0.88


func _sfx_linear(slider: float) -> float:
	return pow(clampf(slider, 0.0, 1.0), 1.1)


func _to_db(v: float) -> float:
	return -80.0 if v <= 0.0005 else linear_to_db(v)


func _sfx_db(offset_db: float = 0.0, gain: float = 1.0) -> float:
	return _to_db(_sfx_linear(sfx_slider) * gain) + offset_db


func play_music(track: String) -> void:
	if track == music_name:
		return
	music_name = track
	# Find a free player for the new track and fade the old one.
	var new_index := 0
	if music_players.size() > 1 and music_players[0].playing:
		new_index = 1
	var p: AudioStreamPlayer = music_players[new_index]
	if track == "" or not streams.has("music_" + track):
		p.stop()
		return
	p.stream = streams["music_" + track]
	p.volume_db = -80.0
	p.set_meta("level", 0.0)
	p.play()


## Locations without a dedicated ambience bed borrow the closest existing one.
const AMBIENCE_FALLBACK := {
	"sunken": "pinewood", "swamp": "mistcove", "fjord": "emberpier", "lighthouse": "mistcove",
	"caves": "mistcove", "frozen": "pinewood", "abyss": "emberpier",
}


func play_ambience(loc_id: String) -> void:
	var key := "amb_" + loc_id
	if not streams.has(key):
		var fb: String = str(AMBIENCE_FALLBACK.get(loc_id, "pinewood"))
		key = "amb_" + fb
	if key == ambience_name:
		return
	ambience_name = key
	if not streams.has(key):
		ambience_player.stop()
		return
	ambience_player.stream = streams[key]
	ambience_player.volume_db = -80.0
	ambience_player.set_meta("level", 0.0)
	ambience_player.play()


func stop_ambience() -> void:
	ambience_name = ""
	ambience_player.stop()


func play(sfx: String, offset_db: float = 0.0, pitch: float = 1.0, pitch_var: float = 0.0, gain: float = 1.0) -> void:
	var key := "sfx_" + sfx
	if not streams.has(key) or sfx_slider <= 0.001:
		return
	var p: AudioStreamPlayer = sfx_players[_sfx_next % sfx_players.size()]
	_sfx_next += 1
	p.stream = streams[key]
	p.volume_db = _sfx_db(offset_db, gain)
	p.pitch_scale = maxf(0.2, pitch + randf_range(-pitch_var, pitch_var))
	p.play()


func _update_ambience_volume() -> void:
	if ambience_player and ambience_player.playing:
		ambience_player.volume_db = _to_db(_amb_linear(ambience_slider) * float(ambience_player.get_meta("level", 1.0)))


func _process(delta: float) -> void:
	# Fade music players toward their targets.
	for i in range(music_players.size()):
		var p: AudioStreamPlayer = music_players[i]
		var level: float = float(p.get_meta("level", 0.0))
		var target := 1.0 if (p.playing and i == _active_music_index()) else 0.0
		level = move_toward(level, target, delta * _fade_speed)
		p.set_meta("level", level)
		p.volume_db = _to_db(_music_linear(music_slider) * level)
		if level <= 0.001 and target == 0.0 and p.playing:
			p.stop()
	if ambience_player.playing:
		var lvl: float = float(ambience_player.get_meta("level", 0.0))
		lvl = move_toward(lvl, 1.0, delta * 0.8)
		ambience_player.set_meta("level", lvl)
		ambience_player.volume_db = _to_db(_amb_linear(ambience_slider) * lvl)


func _active_music_index() -> int:
	if music_name == "" or not streams.has("music_" + music_name):
		return -1
	for i in range(music_players.size()):
		if music_players[i].playing and music_players[i].stream == streams["music_" + music_name]:
			return i
	return -1
