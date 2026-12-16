class_name SaveManager
extends RefCounted
## JSON save/load with defaults merging so old saves keep working after updates.


static func has_save() -> bool:
	return FileAccess.file_exists(GameData.SAVE_PATH)


static func load_save() -> Dictionary:
	var data: Dictionary = GameData.new_save()
	if not FileAccess.file_exists(GameData.SAVE_PATH):
		return data
	var f := FileAccess.open(GameData.SAVE_PATH, FileAccess.READ)
	if f == null:
		return data
	var txt := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		return data
	_deep_merge(data, parsed)
	_validate(data)
	return data


static func write_save(data: Dictionary) -> void:
	var f := FileAccess.open(GameData.SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data, "\t"))
	f.close()


static func erase_save() -> void:
	if FileAccess.file_exists(GameData.SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(GameData.SAVE_PATH))


static func _deep_merge(base: Dictionary, incoming: Dictionary) -> void:
	for k in base.keys():
		if not incoming.has(k):
			continue
		if typeof(base[k]) == TYPE_DICTIONARY and typeof(incoming[k]) == TYPE_DICTIONARY:
			_deep_merge(base[k], incoming[k])
		else:
			base[k] = incoming[k]


static func _validate(save: Dictionary) -> void:
	# Rods
	var rods_clean: Array = []
	for r in save["rods"]:
		if GameData.RODS.has(r) and not (r in rods_clean):
			rods_clean.append(r)
	if not ("bamboo" in rods_clean):
		rods_clean.push_front("bamboo")
	save["rods"] = rods_clean
	if not (save["rod"] in rods_clean):
		save["rod"] = "bamboo"
	# Baits
	for b in GameData.BAIT_ORDER:
		if not save["baits"].has(b):
			save["baits"][b] = 0
		save["baits"][b] = maxi(0, int(save["baits"][b]))
	if not GameData.BAITS.has(save["bait"]):
		save["bait"] = "worm"
	if not bool(GameData.BAITS[save["bait"]]["infinite"]) and int(save["baits"].get(save["bait"], 0)) <= 0:
		save["bait"] = "worm"
	# Toggleable gear (boats, lanterns, backpacks, groundbaits)
	var gear = save.get("gear", null)
	if typeof(gear) != TYPE_DICTIONARY:
		gear = {}
	if typeof(gear.get("owned", null)) != TYPE_ARRAY:
		gear["owned"] = []
	if typeof(gear.get("active", null)) != TYPE_DICTIONARY:
		gear["active"] = {}
	var gear_owned: Array = []
	for uid in ContentGear.DEFAULT_OWNED:
		if not (uid in gear_owned):
			gear_owned.append(uid)
	for uid in gear["owned"]:
		if ContentGear.GEAR.has(uid) and not (uid in gear_owned):
			gear_owned.append(uid)
	# Keep catalogue order for a stable inventory list.
	var gear_sorted: Array = []
	for uid in ContentGear.GEAR.keys():
		if uid in gear_owned:
			gear_sorted.append(uid)
	gear["owned"] = gear_sorted
	var active_clean: Dictionary = {}
	for slot in ContentGear.SLOT_ORDER:
		var cur: String = str(gear["active"].get(slot, ""))
		var valid: bool = cur != "" and ContentGear.GEAR.has(cur) and str(ContentGear.GEAR[cur]["slot"]) == slot and (cur in gear_sorted)
		active_clean[slot] = cur if valid else ""
	gear["active"] = active_clean
	save["gear"] = gear
	# Keepnet (caught fish waiting to be sold)
	var net_clean: Array = []
	var raw_net = save.get("keepnet", [])
	if typeof(raw_net) == TYPE_ARRAY:
		for e in raw_net:
			if typeof(e) != TYPE_DICTIONARY:
				continue
			var sid: String = str(e.get("species", ""))
			if not GameData.SPECIES.has(sid):
				continue
			net_clean.append({
				"species": sid,
				"kg": maxf(0.0, float(e.get("kg", 0.0))),
				"cm": maxf(0.0, float(e.get("cm", 0.0))),
				"coins": maxi(0, int(e.get("coins", 0))),
			})
	save["keepnet"] = net_clean
	# Location & journal
	if not GameData.LOCATIONS.has(save["location"]):
		save["location"] = "pinewood"
	# Upgrades (boat / backpack / lantern levels)
	if typeof(save.get("upgrades", null)) != TYPE_DICTIONARY:
		save["upgrades"] = {"boat": 0, "backpack": 0, "lantern": 0}
	for uid in GameData.UPGRADE_ORDER:
		var lvl: int = clampi(int(save["upgrades"].get(uid, 0)), 0, int(GameData.UPGRADES[uid]["max_level"]))
		save["upgrades"][uid] = lvl
	for k in save["upgrades"].keys():
		if not GameData.UPGRADES.has(k):
			save["upgrades"].erase(k)
	var journal := save["journal"] as Dictionary
	for sid in journal.keys():
		if not GameData.SPECIES.has(sid):
			journal.erase(sid)
	# Quests
	var done_clean: Array = []
	for qid in save["quests_done"]:
		if not (qid in done_clean):
			done_clean.append(qid)
	save["quests_done"] = done_clean
	var qprog: Dictionary = save["quests"]
	for qid in qprog.keys():
		var valid := false
		for q in GameData.QUESTS:
			if q["id"] == qid and not (qid in done_clean):
				valid = true
				break
		if not valid:
			qprog.erase(qid)
		else:
			qprog[qid] = clampi(int(qprog[qid]), 0, 99)
	# Settings
	var s: Dictionary = save["settings"]
	s["music"] = clampf(float(s["music"]), 0.0, 1.0)
	s["sfx"] = clampf(float(s["sfx"]), 0.0, 1.0)
	s["ambience"] = clampf(float(s["ambience"]), 0.0, 1.0)
	s["sensitivity"] = clampf(float(s["sensitivity"]), 0.0, 1.0)
	if not (str(s.get("language", "en")) in Loc.LANGS):
		s["language"] = "en"
	if not s.has("quality") or not (str(s["quality"]) in GameData.GRAPHIC_QUALITY_ORDER):
		s["quality"] = "high"
	# Numbers
	save["coins"] = maxi(0, int(save["coins"]))
	save["xp"] = maxi(0, int(save["xp"]))
	var st: Dictionary = save["stats"]
	for k in ["catches", "released", "kept", "casts", "snapped"]:
		st[k] = maxi(0, int(st.get(k, 0)))
	for k in ["total_kg", "biggest_kg", "play_seconds"]:
		st[k] = maxf(0.0, float(st.get(k, 0.0)))
	if typeof(st.get("biggest_fish", "")) != TYPE_STRING:
		st["biggest_fish"] = ""
