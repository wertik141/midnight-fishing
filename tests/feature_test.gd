extends Node
## Developer automation for walking + localization: run with `-- --featuretest`.

const SHOT_DIR := "res://tests/shots/"


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null:
		print("SHOT FAILED: ", shot_name)
		return
	img.save_png(ProjectSettings.globalize_path(SHOT_DIR + shot_name + ".png"))
	print("SHOT ", shot_name)


func _send_key(keycode: int, physical: int, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.physical_keycode = physical
	ev.pressed = down
	Input.parse_input_event(ev)


func run(main) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SHOT_DIR))
	DisplayServer.window_set_size(Vector2i(1600, 900))
	main.test_mode = true
	var orig_lang: String = str(main.save["settings"].get("language", "en"))
	await _wait(1.0)

	# --- Dock bounds ------------------------------------------------------
	print("BOUND home: ", main._constrain_to_dock(Vector3(0, 0.66, 5.0)))
	print("BOUND far back: ", main._constrain_to_dock(Vector3(0, 0.66, 30.0)))
	print("BOUND side: ", main._constrain_to_dock(Vector3(5.0, 0.66, 5.0)))
	print("BOUND head: ", main._constrain_to_dock(Vector3(2.0, 0.66, -2.5)))
	print("BOUND head front: ", main._constrain_to_dock(Vector3(0, 0.66, -9.0)))
	print("BOUND head side: ", main._constrain_to_dock(Vector3(9.0, 0.66, -2.5)))

	# --- Walking in the real game loop -------------------------------------
	main.start_from_menu()
	await _wait(1.6)
	main.hud.clear_toasts()
	print("WALK start pos: ", main.player_pos, " phase=", main.phase)
	main.test_mode = false
	_send_key(KEY_W, KEY_W, true)
	await _wait(0.8)
	_send_key(KEY_W, KEY_W, false)
	await _wait(0.25)
	print("WALK after W: ", main.player_pos, " (z should drop ~2m)")
	# Cyrillic layout: physical D with Cyrillic keycode should still strafe right.
	_send_key(0x0432, KEY_D, true)
	await _wait(0.9)
	_send_key(0x0432, KEY_D, false)
	await _wait(0.25)
	print("WALK after Cyrillic D: ", main.player_pos, " (x should clamp at 1.02)")
	# Back to the shore end.
	_send_key(KEY_S, KEY_S, true)
	await _wait(2.8)
	_send_key(KEY_S, KEY_S, false)
	await _wait(0.25)
	print("WALK after S: ", main.player_pos, " (z should clamp at 10.1)")
	# Reset to centre and sprint with Shift.
	main._reset_player()
	await _wait(0.1)
	_send_key(KEY_W, KEY_W, true)
	_send_key(KEY_SHIFT, KEY_SHIFT, true)
	await _wait(2.1)
	_send_key(KEY_SHIFT, KEY_SHIFT, false)
	_send_key(KEY_W, KEY_W, false)
	await _wait(0.4)
	print("WALK sprint pos: ", main.player_pos)
	await _shot("walk_sprint")
	main._reset_player()
	main.aim_yaw = 0.0
	main.aim_pitch = -0.08
	main.test_mode = true
	await _wait(0.3)
	print("WALK reset pos: ", main.player_pos)
	# Casting while facing away must be refused.
	main.aim_yaw = PI
	var before_phase: int = main.phase
	main._try_begin_charge()
	await _wait(0.15)
	print("CAST facing away phase: ", main.phase, " (should stay ", before_phase, ")")
	main.aim_yaw = 0.0
	main.hud.clear_toasts()

	# --- Russian localization ----------------------------------------------
	main.set_language("ru")
	await _wait(0.5)
	main.hud.clear_toasts()
	print("LANG now: ", Loc.lang, " loc: ", main.hud.info_loc_label.text, " prompt: ", main.hud.idle_main_label.text)
	await _shot("ru_game_idle")
	main.hud.open_overlay("journal")
	await _wait(0.9)
	await _shot("ru_journal")
	main.hud.close_overlay()
	await _wait(0.25)
	main.hud.open_overlay("shop")
	await _wait(0.6)
	await _shot("ru_shop")
	main.hud.close_overlay()
	await _wait(0.25)
	main.hud.open_overlay("travel")
	await _wait(0.6)
	await _shot("ru_travel")
	main.hud.close_overlay()
	await _wait(0.25)
	main.hud.open_overlay("settings")
	await _wait(0.6)
	# Switch language while the settings panel is open (in-game rebuild path).
	main.hud._on_language_pressed("en")
	await _wait(0.5)
	print("LANG in-overlay -> en: overlay=", main.hud.current_overlay, " visible=", main.hud.overlay_root.visible, " fs=", main.hud.fs_btn.text)
	await _shot("en_settings_ingame")
	main.hud._on_language_pressed("ru")
	await _wait(0.5)
	print("LANG in-overlay -> ru: overlay=", main.hud.current_overlay, " visible=", main.hud.overlay_root.visible, " fs=", main.hud.fs_btn.text)
	await _shot("ru_settings")
	main.hud.close_overlay()
	await _wait(0.25)
	main.hud.open_overlay("pause")
	await _wait(0.5)
	await _shot("ru_pause")
	main.hud.close_overlay()
	await _wait(0.25)
	# Catch showcase in Russian.
	var sp: Dictionary = GameData.SPECIES["catfish"]
	var kg: float = lerpf(float(sp["min_kg"]), float(sp["max_kg"]), 0.72)
	var info: Dictionary = GameData.make_catch_info("catfish", kg, "glowbug", "mistcove", 0.72)
	main.hud.show_catch(info, {"is_new": true, "is_record": true, "prev_best": 0.0})
	await _wait(0.85)
	await _shot("ru_catch")
	main.hud.hide_catch()
	await _wait(0.2)
	# Menu in Russian, and overlays from the menu.
	main.return_to_menu()
	await _wait(1.6)
	await _shot("ru_menu")
	main.hud.open_overlay("journal")
	await _wait(0.9)
	await _shot("ru_journal_menu")
	main.hud.close_overlay()
	await _wait(0.25)
	main.hud.open_overlay("settings")
	await _wait(0.6)
	await _shot("ru_settings_menu")
	main.hud.close_overlay()
	await _wait(0.25)

	# Back to English and confirm the rebuild.
	main.set_language("en")
	await _wait(0.5)
	print("LANG back: ", Loc.lang, " start_btn: ", main.hud.menu_start_btn.text)
	await _shot("en_menu_check")
	if orig_lang != Loc.lang:
		main.set_language(orig_lang)
		await _wait(0.3)
	print("FEATURETEST DONE")
	get_tree().quit()
