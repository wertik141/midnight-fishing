extends Node
## Developer automation harness. Run the game with:  -- --autotest
## Captures screenshots of every screen and smoke-tests the whole gameplay loop.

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


func _main() -> Node:
	return get_tree().current_scene


func run(main, arg: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SHOT_DIR))
	DisplayServer.window_set_size(Vector2i(1600, 900))
	main.test_mode = true
	var only_menu := arg.contains("menu")
	await _wait(1.8)
	await _shot("menu")
	if only_menu:
		get_tree().quit()
		return

	# Catch showcase previews for a range of species (tests the 3D studio).
	for sid_v in ["perch", "pike", "carp", "catfish", "sturgeon", "koi", "leviathan"]:
		var sid: String = sid_v
		var sp: Dictionary = GameData.SPECIES[sid]
		var kg: float = lerpf(float(sp["min_kg"]), float(sp["max_kg"]), 0.72)
		var info: Dictionary = GameData.make_catch_info(sid, kg, "glowbug", "mistcove", 0.72)
		main.hud.show_catch(info, {"is_new": true, "is_record": true, "prev_best": 0.0})
		await _wait(0.85)
		await _shot("catch_" + sid)
		main.hud.hide_catch()
		await _wait(0.2)

	# Overlays from the main menu
	main.hud.open_overlay("journal")
	await _wait(0.9)
	await _shot("journal")
	main.hud.close_overlay()
	await _wait(0.25)

	main.hud.open_overlay("shop")
	await _wait(0.6)
	await _shot("shop")
	main.hud.close_overlay()
	await _wait(0.25)

	main.hud.open_overlay("travel")
	await _wait(0.6)
	await _shot("travel")
	main.hud.close_overlay()
	await _wait(0.25)

	main.hud.open_overlay("settings")
	await _wait(0.6)
	await _shot("settings")
	main.hud.close_overlay()
	await _wait(0.25)

	# Start fishing
	main.start_from_menu()
	for ti in range(6):
		await _wait(0.4)
		print("TRACK ", ti, " phase=", main.phase, " lmb=", Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT), " mode=", Input.get_mouse_mode(), " yaw=%.3f pitch=%.3f" % [main.aim_yaw, main.aim_pitch], " charge=%.2f" % main.cast_charge, " lock=%.2f grace=%.2f" % [main.cast_lock_timer, main.mouse_grace])
	print("PHASE after start: ", main.phase)
	await _shot("game_idle")

	# Charging
	main._try_begin_charge()
	await _wait(0.15)
	main.cast_charge = 0.72
	main.hud.update_charge(0.72)
	await _wait(0.12)
	print("PHASE charging: ", main.phase)
	await _shot("game_charging")

	# Casting
	main._begin_cast()
	await _wait(0.42)
	await _shot("game_casting")
	await _wait(0.85)
	print("PHASE waiting: ", main.phase)
	await _shot("game_waiting")

	# Force a bite and strike
	main._begin_bite()
	await _wait(0.28)
	print("PHASE bite: ", main.phase)
	await _shot("game_bite")
	main._strike()
	await _wait(0.8)
	print("PHASE fighting: ", main.phase, " fight keys: ", main.fight.keys())
	await _shot("game_fight")

	# Start landing manually
	if main.phase == main.Phase.FIGHTING:
		main._begin_landing()
	await _wait(0.45)
	await _shot("game_landing")
	await _wait(1.15)
	print("PHASE showcase: ", main.phase)
	await _shot("game_catch")
	if main.phase == main.Phase.SHOWCASE:
		main.resolve_catch(true)
	await _wait(1.3)
	print("PHASE after catch: ", main.phase)
	await _shot("game_after_catch")

	# In-game overlays
	main.hud.open_overlay("journal")
	await _wait(0.9)
	await _shot("journal_ingame")
	main.hud.close_overlay()
	await _wait(0.3)
	main.hud.open_overlay("shop")
	await _wait(0.6)
	await _shot("shop_ingame")
	main.hud.close_overlay()
	await _wait(0.3)
	main.hud.open_overlay("pause")
	await _wait(0.5)
	await _shot("pause")
	main.hud.close_overlay()
	await _wait(0.3)

	# Travel to Mistveil Cove
	main.travel_to("mistcove")
	await _wait(2.4)
	print("PHASE after travel: ", main.phase, " location: ", main.current_location)
	await _shot("game_mistcove")

	# Travel to Emberfall Pier
	main.travel_to("emberpier")
	await _wait(2.4)
	await _shot("game_emberpier")

	# Back to Pinewood and finish
	main.travel_to("pinewood")
	await _wait(2.2)
	print("AUTOTEST DONE")
	get_tree().quit()
