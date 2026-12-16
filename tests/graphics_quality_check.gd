extends SceneTree
## Verifies the Low / Medium / High graphics presets, their persistence and the settings UI.
## Run: Godot --headless --path . --script res://tests/graphics_quality_check.gd

var failures: Array = []


func _check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)
		print("FAIL: ", msg)


func _initialize() -> void:
	_run.call_deferred()


func _all_lights_shadowless(world) -> bool:
	for n in world.find_children("*", "Light3D", true, false):
		if (n as Light3D).shadow_enabled:
			return false
	return true


func _run() -> void:
	var fresh: Dictionary = GameData.new_save()
	_check(str(fresh["settings"]["quality"]) == "high", "new save defaults to high quality")

	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var world = main.world
	main.set_graphics_quality("high")
	await process_frame
	_check(world.graphic_quality == "high", "high preset applies")
	_check(world.env.glow_enabled and world.env.fog_enabled, "high keeps glow and fog")
	_check(world.moon_light.shadow_enabled, "high keeps moonlight shadows")
	_check(is_equal_approx(main.get_viewport().scaling_3d_scale, 1.0), "high uses native 3D scale")
	_check(is_equal_approx(world.moon_light.directional_shadow_max_distance, 48.0), "high shadow distance 48 m")

	# --- Low preset ---------------------------------------------------------
	main.set_graphics_quality("low")
	await process_frame
	_check(world.graphic_quality == "low", "low applied to world")
	_check(not world.env.glow_enabled, "low disables glow")
	_check(not world.env.fog_enabled, "low disables fog")
	_check(not world.env.ssao_enabled and not world.env.ssr_enabled, "low keeps SSAO/SSR off")
	_check(_all_lights_shadowless(world), "low disables shadows on every light")
	_check(is_equal_approx(main.get_viewport().scaling_3d_scale, 0.8), "low scales 3D to 0.8")
	_check(is_equal_approx(float(world.water_mat.get_shader_parameter("effect_quality")), 0.0), "low simplifies water shader")
	_check(world._water_mesh.subdivide_width == 24, "low reduces water mesh detail")
	_check(world.mist_particles == null or not world.mist_particles.visible, "low hides mist")
	var low_fireflies: int = world.firefly_particles.amount if world.firefly_particles != null else 0
	var stored: Dictionary = SaveManager.load_save()
	_check(str(stored["settings"]["quality"]) == "low", "low quality persisted to save file")

	# --- Medium preset ------------------------------------------------------
	main.set_graphics_quality("medium")
	await process_frame
	_check(world.graphic_quality == "medium", "medium applied to world")
	_check(world.env.glow_enabled and world.env.fog_enabled, "medium keeps glow and soft fog")
	_check(is_equal_approx(world.env.glow_intensity, 0.58), "medium softens glow")
	_check(world.moon_light.shadow_enabled, "medium keeps moonlight shadows")
	_check(is_equal_approx(world.moon_light.directional_shadow_max_distance, 30.0), "medium shortens shadow distance")
	_check(is_equal_approx(main.get_viewport().scaling_3d_scale, 1.0), "medium keeps native 3D scale")
	_check(is_equal_approx(float(world.water_mat.get_shader_parameter("effect_quality")), 1.0), "medium keeps full water shader")
	_check(world._water_mesh.subdivide_width == 48, "medium reduces water mesh detail")
	if world.firefly_particles != null:
		var base := int(world.firefly_particles.get_meta("base_amount"))
		_check(world.firefly_particles.amount < base, "medium reduces particle counts")
	_check(world.firefly_particles == null or world.firefly_particles.amount >= 0, "medium fireflies valid")

	# --- Back to High -------------------------------------------------------
	main.set_graphics_quality("high")
	await process_frame
	_check(world.graphic_quality == "high", "high re-applied")
	_check(world.env.glow_enabled and world.moon_light.shadow_enabled, "high restores glow and shadows")
	_check(is_equal_approx(world.env.glow_intensity, 0.85), "high restores glow intensity")
	_check(is_equal_approx(main.get_viewport().scaling_3d_scale, 1.0), "high restores native 3D scale")
	_check(world._water_mesh.subdivide_width == 96, "high restores water mesh detail")
	if world.firefly_particles != null:
		_check(world.firefly_particles.amount == int(world.firefly_particles.get_meta("base_amount")), "high restores particle counts")
	_check(low_fireflies <= (world.firefly_particles.amount if world.firefly_particles != null else 0), "low has no more fireflies than high")

	# Invalid value is rejected and old save files fall back to high.
	main.set_graphics_quality("ultra")
	_check(str(main.save["settings"]["quality"]) == "high", "invalid quality ignored")
	var legacy: Dictionary = GameData.new_save()
	legacy["settings"].erase("quality")
	SaveManager._validate(legacy)
	_check(str(legacy["settings"]["quality"]) == "high", "legacy saves gain high default")
	var bogus: Dictionary = GameData.new_save()
	bogus["settings"]["quality"] = "ultra"
	SaveManager._validate(bogus)
	_check(str(bogus["settings"]["quality"]) == "high", "validation normalizes unknown quality")
	for lid in GameData.LOCATION_ORDER:
		world.set_graphic_quality("low")
		world.apply_location(lid)
		await process_frame
		_check(world.graphic_quality == "low" and _all_lights_shadowless(world), "low survives location rebuild: " + lid)
	world.set_graphic_quality("high")

	# --- Localized settings UI ---------------------------------------------
	main.set_language("ru")
	main.hud.open_overlay("settings")
	await process_frame
	var labels: Array = main.hud.overlay_panel.find_children("*", "Label", true, false)
	var found_quality := false
	for l in labels:
		if (l as Label).text == "КАЧЕСТВО ГРАФИКИ":
			found_quality = true
	_check(found_quality, "RU settings show localized graphics quality label")
	_check(Loc.t("Low") == "НИЗКОЕ" and Loc.t("Medium") == "СРЕДНЕЕ" and Loc.t("High") == "ВЫСОКОЕ", "RU quality names localized")
	var buttons: Array = main.hud.overlay_panel.find_children("*", "Button", true, false)
	var btn_texts: Array = []
	for b in buttons:
		btn_texts.append((b as Button).text)
	_check("СРЕДНЕЕ" in btn_texts and "НИЗКОЕ" in btn_texts, "RU quality buttons rendered")
	_check("ВЫСОКОЕ" in btn_texts, "active RU quality button rendered")
	main.hud.close_overlay()
	await process_frame
	main.set_language("en")
	main.hud.open_overlay("settings")
	await process_frame
	buttons = main.hud.overlay_panel.find_children("*", "Button", true, false)
	btn_texts.clear()
	for b in buttons:
		btn_texts.append((b as Button).text)
	_check("LOW" in btn_texts and "MEDIUM" in btn_texts and "HIGH" in btn_texts, "EN quality buttons rendered")
	# Clicking a non-active quality button switches and persists it.
	var medium_btn: Button = null
	for b in buttons:
		if (b as Button).text == "MEDIUM":
			medium_btn = b
	_check(medium_btn != null, "medium button present")
	if medium_btn != null:
		medium_btn.pressed.emit()
		await process_frame
		_check(str(main.save["settings"]["quality"]) == "medium", "clicking MEDIUM saves preset")
		_check(str(SaveManager.load_save()["settings"]["quality"]) == "medium", "clicked preset persisted")
	main.hud.close_overlay()
	main.set_graphics_quality("high")

	if failures.is_empty():
		print("GRAPHICS QUALITY CHECK OK")
	else:
		print("GRAPHICS QUALITY CHECK FAILED: ", failures.size())
	quit(1 if not failures.is_empty() else 0)
