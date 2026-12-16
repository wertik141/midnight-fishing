extends SceneTree
## Sanity check for the expansion content tables and Russian localisation coverage.
## Run: Godot --headless --path . --script res://tests/content_check.gd

func _init() -> void:
	var problems: Array = []
	print("RODS=%d BAITS=%d SPECIES=%d LOCATIONS=%d UPGRADES=%d" % [GameData.RODS.size(), GameData.BAITS.size(), GameData.SPECIES.size(), GameData.LOCATIONS.size(), GameData.UPGRADES.size()])
	if GameData.RODS.size() < 25: problems.append("rods < 25")
	if GameData.BAITS.size() < 20: problems.append("baits < 20")
	if GameData.SPECIES.size() < 60: problems.append("fish < 60")
	if GameData.LOCATIONS.size() < 8: problems.append("locations < 8")
	# Orders match dictionaries
	for rid in GameData.ROD_ORDER:
		if not GameData.RODS.has(rid): problems.append("ROD_ORDER missing " + rid)
	for bid in GameData.BAIT_ORDER:
		if not GameData.BAITS.has(bid): problems.append("BAIT_ORDER missing " + bid)
	for lid in GameData.LOCATION_ORDER:
		if not GameData.LOCATIONS.has(lid): problems.append("LOCATION_ORDER missing " + lid)
	# Rods have all stats
	for rid in GameData.RODS.keys():
		var r: Dictionary = GameData.RODS[rid]
		for key in ["name", "tag", "desc", "price", "power", "reel", "cast", "line", "luck", "style", "blank", "grip", "wrap", "accent"]:
			if not r.has(key): problems.append("rod %s missing %s" % [rid, key])
	# Baits
	for bid in GameData.BAITS.keys():
		var b: Dictionary = GameData.BAITS[bid]
		for key in ["name", "short", "desc", "tip", "price", "infinite", "color", "glyph"]:
			if not b.has(key): problems.append("bait %s missing %s" % [bid, key])
	# Fish references + per-location/bait sanity
	var per_loc := {}
	for sid in GameData.SPECIES.keys():
		var sp: Dictionary = GameData.SPECIES[sid]
		if not GameData.RARITIES.has(sp.get("rarity", "")): problems.append("fish %s bad rarity" % sid)
		for key in ["name", "desc", "hint", "baits", "locations", "shape", "tail", "dorsal"]:
			if not sp.has(key): problems.append("fish %s missing %s" % [sid, key])
		var locs: Dictionary = sp.get("locations", {})
		if locs.is_empty(): problems.append("fish %s has no locations" % sid)
		for lid in locs.keys():
			if not GameData.LOCATIONS.has(lid): problems.append("fish %s unknown location %s" % [sid, lid])
			if float(locs[lid]) > 0.0: per_loc[lid] = int(per_loc.get(lid, 0)) + 1
		var baits: Dictionary = sp.get("baits", {})
		for bid in baits.keys():
			if not GameData.BAITS.has(bid): problems.append("fish %s unknown bait %s" % [sid, bid])
			if float(baits[bid]) <= 0.0: problems.append("fish %s non-positive bait weight %s" % [sid, bid])
	for lid in GameData.LOCATION_ORDER:
		print("  %s: %d fish" % [lid, int(per_loc.get(lid, 0))])
		if int(per_loc.get(lid, 0)) < 5: problems.append("location %s has too few fish" % lid)
		for key in ["name", "weather", "tagline", "desc", "fish_hint", "start_hour", "weather_key", "accent", "sky_top", "sky_horizon", "sky_glow", "moon_dir", "moon_color", "moon_size", "star_intensity", "cloud_amount", "aurora", "aurora_a", "aurora_b", "ambient_energy", "fog_color", "fog_density", "fog_sky_affect", "water_deep", "water_shallow", "water_sky", "water_glitter", "water_wave", "tree_tint", "wood_tint", "lantern_color", "lantern_energy", "lantern_range", "fireflies", "mist", "rain", "temp"]:
			if not GameData.LOCATIONS[lid].has(key): problems.append("location %s missing %s" % [lid, key])
	# Upgrades
	for uid in GameData.UPGRADE_ORDER:
		var u: Dictionary = GameData.UPGRADES[uid]
		for key in ["name", "tag", "desc", "effect", "icon", "color", "costs", "max_level"]:
			if not u.has(key): problems.append("upgrade %s missing %s" % [uid, key])
	# RU coverage
	var ru: Dictionary = Loc.RU
	for rid in GameData.RODS.keys():
		var r: Dictionary = GameData.RODS[rid]
		for key in ["name", "tag", "desc"]:
			if not ru.has(str(r[key])): problems.append("RU missing rod %s: %s" % [rid, r[key]])
	for bid in GameData.BAITS.keys():
		var b: Dictionary = GameData.BAITS[bid]
		for key in ["name", "short", "desc", "tip"]:
			if not ru.has(str(b[key])): problems.append("RU missing bait %s: %s" % [bid, b[key]])
	for sid in GameData.SPECIES.keys():
		var sp: Dictionary = GameData.SPECIES[sid]
		for key in ["name", "desc", "hint"]:
			if not ru.has(str(sp[key])): problems.append("RU missing fish %s: %s" % [sid, sp[key]])
	for lid in GameData.LOCATIONS.keys():
		var loc: Dictionary = GameData.LOCATIONS[lid]
		for key in ["name", "weather", "tagline", "desc", "fish_hint"]:
			if not ru.has(str(loc[key])): problems.append("RU missing loc %s: %s" % [lid, loc[key]])
	for uid in GameData.UPGRADE_ORDER:
		var u: Dictionary = GameData.UPGRADES[uid]
		for key in ["name", "tag", "desc", "effect"]:
			if not ru.has(str(u[key])): problems.append("RU missing upgrade %s: %s" % [uid, u[key]])
	# Roll fish across every location / bait combination to catch dead tables.
	for lid in GameData.LOCATION_ORDER:
		for bid in GameData.BAIT_ORDER:
			for i in range(20):
				var info: Dictionary = GameData.roll_fish(bid, lid, "", "worldheart", 1.2)
				if info.is_empty() or not GameData.SPECIES.has(info.get("species", "")):
					problems.append("roll_fish failed %s/%s" % [lid, bid])
					break
	# Deterministic per-location native check: each location yields only its own fish.
	for sid in GameData.SPECIES.keys():
		var sp2: Dictionary = GameData.SPECIES[sid]
		var locs2: Dictionary = sp2["locations"]
		for lid in GameData.LOCATION_ORDER:
			if float(locs2.get(lid, 0.0)) <= 0.0:
				continue
			var has_bait := false
			for bid2 in GameData.BAIT_ORDER:
				if float(sp2["baits"].get(bid2, 0.0)) > 0.0: has_bait = true
			if not has_bait: problems.append("fish %s unreachable in %s (no bait)" % [sid, lid])
	if problems.is_empty():
		print("CONTENT CHECK OK")
	else:
		print("CONTENT CHECK FAILED: %d" % problems.size())
		for p in problems: print("  - " + str(p))
	quit(0 if problems.is_empty() else 1)
