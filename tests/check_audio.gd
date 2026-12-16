extends SceneTree

func _init() -> void:
	for n in ["music_menu", "music_play", "amb_pinewood", "amb_mistcove", "amb_emberpier", "sfx_cast", "sfx_catch"]:
		var s = load("res://assets/audio/%s.wav" % n)
		if s == null:
			print(n, " MISSING")
			continue
		print("%s  len=%.2f  mix_rate=%d  stereo=%s  format=%s  loop_end_default=%d" % [n, s.get_length(), s.mix_rate, str(s.stereo), str(s.format), s.loop_end])
	quit()
