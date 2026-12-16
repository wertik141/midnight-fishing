extends Node
## Headless fight balance simulator. Run with:  -- --fightsim


func run(main) -> void:
	main.test_mode = true
	await get_tree().process_frame
	await get_tree().process_frame
	# Stop the live game loop from ticking while we simulate fights frame by frame.
	main.set_process(false)
	main.world.set_process(false)
	main.hud.set_process(false)
	main.phase = main.Phase.IDLE
	main._abort_line_state(false)
	main.audio.set_process(false)
	var dt := 1.0 / 60.0
	var ids: Array = GameData.SPECIES.keys()
	print("=== FIGHT SIMULATION (balanced policy) ===")
	for sid in ids:
		for norm in [0.25, 0.65, 0.92]:
			var res: Dictionary = _simulate(main, sid, norm, "bamboo", "balanced", dt)
			print("%-10s norm=%.2f bamboo   : %-6s t=%5.1fs tension=%.2f dist=%.1f stamina=%.2f reason=%s" % [sid, norm, "WIN" if res["win"] else "LOSE", res["time"], res["tension"], res["dist"], res["stamina"], res["reason"]])
	print("=== ROD PROGRESSION (norm=0.8) ===")
	for sid in ["carp", "catfish", "eel", "sturgeon", "koi", "leviathan"]:
		for rid in ["bamboo", "carbon", "storm", "phantom"]:
			var res2: Dictionary = _simulate(main, sid, 0.8, rid, "balanced", dt)
			print("%-10s %-8s : %-6s t=%5.1fs tension=%.2f dist=%.1f stamina=%.2f reason=%s" % [sid, rid, "WIN" if res2["win"] else "LOSE", res2["time"], res2["tension"], res2["dist"], res2["stamina"], res2["reason"]])
	print("=== POLICY SANITY (norm=0.6, bamboo) ===")
	for sid in ["perch", "pike", "carp"]:
		var r1: Dictionary = _simulate(main, sid, 0.6, "bamboo", "always", dt)
		var r2: Dictionary = _simulate(main, sid, 0.6, "bamboo", "never", dt)
		print("%-10s always-hold: %-4s t=%4.1fs reason=%s | never-reel: %-4s t=%4.1fs reason=%s" % [sid, "WIN" if r1["win"] else "LOSE", r1["time"], r1["reason"], "WIN" if r2["win"] else "LOSE", r2["time"], r2["reason"]])
	# Edge: landing setup uses camera; that's fine. Quit.
	print("SIM DONE")
	get_tree().quit()


func _simulate(main, sid: String, norm: float, rod_id: String, policy: String, dt: float) -> Dictionary:
	var sp: Dictionary = GameData.SPECIES[sid]
	var kg: float = lerpf(float(sp["min_kg"]), float(sp["max_kg"]), norm)
	var info: Dictionary = GameData.make_catch_info(sid, kg, "worm", "pinewood", norm)
	main.current_rod = rod_id
	main.rod_def = GameData.RODS[rod_id]
	main.phase = main.Phase.IDLE
	main._abort_line_state(false)
	main.cast_target = Vector3(0.5, 0.0, -16.0)
	main.pending_fish = info
	main.phase = main.Phase.BITE
	main.last_escape_kind = ""
	main._strike()
	var win := false
	var reason := "timeout"
	var t := 0.0
	var steps := int(150.0 / dt)
	for i in range(steps):
		if main.phase != main.Phase.FIGHTING:
			break
		var f: Dictionary = main.fight
		var down := false
		var tension: float = float(f["tension"])
		var surging: bool = bool(f["surge_active"]) and float(f["stamina"]) > 0.0
		match policy:
			"always":
				down = true
			"never":
				down = false
			_:
				# Balanced angler: reel below the danger zone, ease off in the red and during surges,
				# but take up slack if the line goes quiet.
				down = (not surging) and tension < 0.86
				if tension < 0.1:
					down = true
		main._update_fight(dt, down)
		t += dt
	if main.phase == main.Phase.LANDING:
		win = true
		reason = "landed"
		main.phase = main.Phase.LANDING
	elif main.last_escape_kind != "":
		reason = main.last_escape_kind
	elif main.phase == main.Phase.FIGHTING:
		reason = "timeout(st=%.2f,d=%.1f)" % [float(main.fight.get("stamina", 0.0)), float(main.fight.get("dist", 0.0))]
	var out := {
		"win": win, "reason": reason, "time": t,
		"tension": float(main.fight.get("tension", 0.0)) if not main.fight.is_empty() else 0.0,
		"dist": float(main.fight.get("dist", 0.0)) if not main.fight.is_empty() else 0.0,
		"stamina": float(main.fight.get("stamina", 0.0)) if not main.fight.is_empty() else 0.0,
	}
	# Reset state for the next trial. Free landing fish / jump actors immediately.
	main._clear_jump_actor()
	main._clear_landing_fish()
	main.fight.clear()
	main.phase = main.Phase.IDLE
	main._abort_line_state(false)
	return out
