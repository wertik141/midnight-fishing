extends SceneTree
## Dumps the full game content as JSON (Russian + English) for the website.
## Run: Godot --headless --path . --script res://tests/site_dump.gd

func _ru(en) -> String:
	var s := str(en)
	return str(Loc.RU.get(s, s))

func _hex(c) -> String:
	if c is Color:
		return "#" + c.to_html(false).to_upper()
	return ""

func _init() -> void:
	var out := {}

	# --- Rarities -----------------------------------------------------------
	var rar := {}
	for k in GameData.RARITIES.keys():
		var r: Dictionary = GameData.RARITIES[k]
		rar[k] = {
			"name_en": str(r["name"]),
			"name": _ru(r["name"]),
			"color": _hex(r["color"]),
			"tier": int(r["tier"]),
		}
	out["rarities"] = rar
	out["rarity_order"] = ["common", "uncommon", "rare", "epic", "legendary", "mythic"]

	# --- Species ------------------------------------------------------------
	var fish := []
	for sid in GameData.SPECIES.keys():
		var sp: Dictionary = GameData.SPECIES[sid]
		var locs: Array = []
		for lid in GameData.LOCATION_ORDER:
			if float(sp.get("locations", {}).get(lid, 0.0)) > 0.0:
				locs.append(lid)
		var baits: Array = []
		for bid in GameData.BAIT_ORDER:
			if float(sp.get("baits", {}).get(bid, 0.0)) > 0.0:
				baits.append(bid)
		fish.append({
			"id": sid,
			"name": _ru(sp["name"]),
			"name_en": str(sp["name"]),
			"latin": str(sp.get("latin", "")),
			"rarity": str(sp["rarity"]),
			"min_kg": float(sp.get("min_kg", 0.0)),
			"max_kg": float(sp.get("max_kg", 0.0)),
			"min_cm": float(sp.get("min_cm", 0.0)),
			"max_cm": float(sp.get("max_cm", 0.0)),
			"value": float(sp.get("value", 0.0)),
			"fight": float(sp.get("fight", 1.0)),
			"speed": float(sp.get("speed", 1.0)),
			"stamina": float(sp.get("stamina", 1.0)),
			"jump": float(sp.get("jump", 0.0)),
			"desc": _ru(sp.get("desc", "")),
			"hint": _ru(sp.get("hint", "")),
			"locations": locs,
			"baits": baits,
			"shape": str(sp.get("shape", "")),
			"pattern": int(sp.get("pattern", 0)),
			"pattern_scale": float(sp.get("pattern_scale", 1.0)),
		})
	out["fish"] = fish

	# --- Rods ---------------------------------------------------------------
	var rods := []
	for rid in GameData.ROD_ORDER:
		if not GameData.RODS.has(rid):
			continue
		var r: Dictionary = GameData.RODS[rid]
		rods.append({
			"id": rid,
			"name": _ru(r["name"]),
			"name_en": str(r["name"]),
			"tag": _ru(r.get("tag", "")),
			"price": int(r.get("price", 0)),
			"power": float(r.get("power", 1.0)),
			"reel": float(r.get("reel", 1.0)),
			"cast": float(r.get("cast", 1.0)),
			"line": float(r.get("line", 1.0)),
			"luck": float(r.get("luck", 1.0)),
			"desc": _ru(r.get("desc", "")),
			"blank": _hex(r.get("blank", Color.WHITE)),
			"grip": _hex(r.get("grip", Color.WHITE)),
			"wrap": _hex(r.get("wrap", Color.WHITE)),
			"accent": _hex(r.get("accent", Color.WHITE)),
		})
	out["rods"] = rods

	# --- Baits --------------------------------------------------------------
	var baits := []
	for bid in GameData.BAIT_ORDER:
		if not GameData.BAITS.has(bid):
			continue
		var b: Dictionary = GameData.BAITS[bid]
		baits.append({
			"id": bid,
			"name": _ru(b["name"]),
			"name_en": str(b["name"]),
			"short": _ru(b.get("short", b["name"])),
			"short_en": str(b.get("short", b["name"])),
			"price": int(b.get("price", 0)),
			"infinite": bool(b.get("infinite", false)),
			"color": _hex(b.get("color", Color.WHITE)),
			"glyph": str(b.get("glyph", "")),
			"desc": _ru(b.get("desc", "")),
			"tip": _ru(b.get("tip", "")),
			"wait": float(b.get("wait", 1.0)),
			"size": float(b.get("size", 1.0)),
		})
	out["baits"] = baits

	# --- Locations ----------------------------------------------------------
	var locs := []
	for lid in GameData.LOCATION_ORDER:
		if not GameData.LOCATIONS.has(lid):
			continue
		var l: Dictionary = GameData.LOCATIONS[lid]
		var native: Array = []
		for f in fish:
			if lid in f["locations"]:
				native.append(f["id"])
		locs.append({
			"id": lid,
			"name": _ru(l["name"]),
			"name_en": str(l["name"]),
			"weather": _ru(l.get("weather", "")),
			"temp": str(l.get("temp", "")),
			"start_hour": float(l.get("start_hour", 21.0)),
			"tagline": _ru(l.get("tagline", "")),
			"desc": _ru(l.get("desc", "")),
			"fish_hint": _ru(l.get("fish_hint", "")),
			"accent": _hex(l.get("accent", Color.WHITE)),
			"sky_top": _hex(l.get("sky_top", Color.BLACK)),
			"sky_horizon": _hex(l.get("sky_horizon", Color.BLACK)),
			"sky_glow": _hex(l.get("sky_glow", Color.BLACK)),
			"water_deep": _hex(l.get("water_deep", Color.BLACK)),
			"water_shallow": _hex(l.get("water_shallow", Color.BLACK)),
			"water_sky": _hex(l.get("water_sky", Color.BLACK)),
			"aurora_a": _hex(l.get("aurora_a", Color.WHITE)),
			"aurora_b": _hex(l.get("aurora_b", Color.WHITE)),
			"aurora": float(l.get("aurora", 0.0)),
			"rain": float(l.get("rain", 0.0)),
			"fireflies": int(l.get("fireflies", 0)),
			"mist": int(l.get("mist", 0)),
			"wave": float(l.get("water_wave", 0.5)),
			"glitter": float(l.get("water_glitter", 0.5)),
			"stars": float(l.get("star_intensity", 0.5)),
			"clouds": float(l.get("cloud_amount", 0.0)),
			"native": native,
		})
	out["locations"] = locs

	# --- Gear ---------------------------------------------------------------
	var gear := []
	for gid in ContentGear.GEAR.keys():
		var g: Dictionary = ContentGear.GEAR[gid]
		var bonus := {}
		for bk in g.get("bonus", {}).keys():
			bonus[str(bk)] = float(g["bonus"][bk])
		gear.append({
			"id": gid,
			"slot": str(g["slot"]),
			"name": _ru(g["name"]),
			"name_en": str(g["name"]),
			"tag": _ru(g.get("tag", "")),
			"price": int(g.get("price", 0)),
			"desc": _ru(g.get("desc", "")),
			"effect": _ru(g.get("effect", "")),
			"bonus": bonus,
			"color": _hex(g.get("color", Color.WHITE)),
			"starter": gid in ContentGear.DEFAULT_OWNED,
		})
	out["gear"] = gear
	var slots := []
	for sid in ContentGear.SLOT_ORDER:
		var s: Dictionary = ContentGear.SLOTS[sid]
		slots.append({"id": sid, "name": _ru(s["name"]), "name_en": str(s["name"]), "color": _hex(s.get("color", Color.WHITE))})
	out["gear_slots"] = slots

	# --- Upgrades -----------------------------------------------------------
	var ups := []
	for uid in GameData.UPGRADE_ORDER:
		var u: Dictionary = GameData.UPGRADES[uid]
		var costs: Array = []
		for c in u.get("costs", []):
			costs.append(int(c))
		ups.append({
			"id": uid,
			"name": _ru(u["name"]),
			"name_en": str(u["name"]),
			"tag": _ru(u.get("tag", "")),
			"max_level": int(u.get("max_level", 1)),
			"costs": costs,
			"desc": _ru(u.get("desc", "")),
			"effect": _ru(u.get("effect", "")),
			"color": _hex(u.get("color", Color.WHITE)),
		})
	out["upgrades"] = ups

	# --- Quests -------------------------------------------------------------
	var quests := []
	for q in GameData.QUESTS:
		var title_en := str(q["title"])
		var desc_en := str(q["desc"])
		quests.append({
			"id": str(q["id"]),
			"title": _ru(title_en),
			"title_en": title_en,
			"desc": _ru(desc_en),
			"desc_en": desc_en,
			"kind": str(q["kind"]),
			"arg": str(q["arg"]),
			"goal": int(q["goal"]),
			"reward": int(q["reward"]),
			"xp": int(q["xp"]),
		})
	out["quests"] = quests

	# --- Level titles -------------------------------------------------------
	var titles := []
	for t in GameData.LEVEL_TITLES:
		titles.append({"en": str(t), "ru": _ru(t)})
	out["level_titles"] = titles
	out["version"] = str(GameData.VERSION)

	var f := FileAccess.open("res://tests/site_data.json", FileAccess.WRITE)
	if f == null:
		print("CANNOT WRITE site_data.json")
		quit(1)
		return
	f.store_string(JSON.stringify(out, "  "))
	f.close()
	print("DUMP OK: fish=%d rods=%d baits=%d locations=%d gear=%d upgrades=%d quests=%d" % [fish.size(), rods.size(), baits.size(), locs.size(), gear.size(), ups.size(), quests.size()])
	quit(0)
