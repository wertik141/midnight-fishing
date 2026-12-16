extends SceneTree
## Runtime verification for the interactive inventory, quick switching, gear and keepnet.
## Run: Godot --headless --path . --script res://tests/inventory_check.gd

var failures: Array = []


func _check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)
		print("FAIL: ", msg)


func _initialize() -> void:
	_run.call_deferred()


func _open_all_overlays(main) -> void:
	for tab in ["rods", "baits", "upgrades", "gear"]:
		main.hud.shop_tab = tab
		main.hud.open_overlay("shop")
		await process_frame
	for tab in ["rods", "baits", "gear", "keepnet"]:
		main.hud.inventory_tab = tab
		main.hud.open_overlay("inventory")
		await process_frame
	main.hud.open_overlay("travel")
	await process_frame
	main.hud.open_overlay("journal")
	await process_frame
	main.hud.open_overlay("settings")
	await process_frame
	main.hud.close_overlay()
	await process_frame


func _run() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var save: Dictionary = main.save

	# --- Owned rods only + equip updates the 3D rig ------------------------
	save["rods"] = ["bamboo"]
	save["rod"] = "bamboo"
	main.current_rod = "bamboo"
	_check(InventoryModel.owned_rods(save) == ["bamboo"], "owned_rods should only list owned rods")
	var owned_ids := InventoryModel.owned_rods(save)
	for rid in GameData.ROD_ORDER:
		if not (rid in save["rods"]):
			save["rods"].append(rid)
	_check(InventoryModel.owned_rods(save).size() == GameData.ROD_ORDER.size(), "owned_rods count after unlock")
	_check(owned_ids.size() == 1, "owned_ids sanity")

	main.hud.open_overlay("inventory")
	await process_frame
	for tab in ["rods", "baits", "gear", "keepnet"]:
		main.hud.inventory_tab = tab
		main.hud.open_overlay("inventory")
		await process_frame

	var target_rod: String = GameData.ROD_ORDER[GameData.ROD_ORDER.size() - 1]
	main.equip_rod(target_rod, "inventory")
	await process_frame
	_check(str(save["rod"]) == target_rod and main.current_rod == target_rod, "equip_rod should equip target")
	_check(str(main.rod.rod_id) == target_rod if "rod_id" in main.rod else true, "rod rig should be rebuilt for target")
	_check(main.hud.current_overlay == "inventory", "equip from inventory reopens inventory")
	# Quick switch cycles only through owned rods
	for i in range(3):
		main._cycle_rod(1)
		_check(main.current_rod in save["rods"], "cycle rod stays within owned rods")

	# --- Baits: exact stock, depletion notification, no unavailable pick ---
	save["coins"] = 100000
	save["baits"]["dough"] = 2
	_check(main._select_bait("dough"), "select owned bait")
	save["baits"]["dough"] = 1
	main.hud.set_quickbar(save)
	_check(main.hud.bait_now_count.text == "x1", "HUD selected bait stock shows x1")
	save["baits"]["dough"] = 0
	main._notify_if_bait_depleted()
	_check(main.current_bait != "dough" and main._bait_available(main.current_bait), "depleted bait auto-switches to available bait")
	_check(not main._select_bait("dough"), "cannot select bait with zero stock")
	_check(not InventoryModel.owned_baits(save).has("dough"), "empty bait disappears from owned list")
	var avail_before: Array = InventoryModel.owned_baits(save)
	_check(avail_before.has("worm"), "worm is always available")
	main._cycle_bait(1)
	_check(main._bait_available(main.current_bait), "cycle bait only picks available bait")

	# --- Gear purchase, toggle and real bonus changes ----------------------
	save["gear"] = {"owned": ["dory", "tin_lantern", "creel", "herb_pack"], "active": {"boat": "dory", "lantern": "tin_lantern", "backpack": "creel", "groundbait": "herb_pack"}}
	main.hud.inventory_tab = "gear"
	main.hud.open_overlay("inventory")
	await process_frame
	var base_cast: float = GameData.upgrade_cast_mult(save)
	var base_glow: float = GameData.upgrade_lantern_mult(save)
	main.buy_gear("cedar_skiff")
	await process_frame
	_check("cedar_skiff" in save["gear"]["owned"], "bought gear is owned")
	_check(GameData.gear_active_id(save, "boat") == "cedar_skiff", "bought gear auto-activates")
	_check(GameData.upgrade_cast_mult(save) > base_cast, "boat gear raises cast range")
	main.toggle_gear("cedar_skiff")
	_check(GameData.gear_active_id(save, "boat") == "", "toggle off clears slot")
	_check(absf(GameData.upgrade_cast_mult(save) - base_cast) < 0.0001, "toggle off restores cast bonus")
	main.toggle_gear("cedar_skiff")
	_check(GameData.gear_active_id(save, "boat") == "cedar_skiff", "toggle on re-equips gear")
	main.buy_gear("star_beacon")
	await process_frame
	_check(GameData.upgrade_lantern_mult(save) > base_glow, "lantern gear raises world lantern boost")
	main.buy_gear("moon_chum")
	await process_frame
	_check(GameData.gear_active_id(save, "groundbait") == "moon_chum", "groundbait gear active")
	_check(InventoryModel.owned_gear(save).size() >= 7, "owned gear inventory grew")
	main.toggle_gear("moon_chum")
	_check(GameData.gear_active_id(save, "groundbait") == "", "groundbait toggled off")
	main.toggle_gear("moon_chum")

	# Keepnet sale value uses backpack / gear keep multiplier.
	save["keepnet"] = []
	save["coins"] = 0
	var entry: Dictionary = InventoryModel.add_to_keepnet(save, {"species": "perch", "kg": 0.5, "cm": 22.0, "coins": 100})
	var expected_price: int = InventoryModel.sale_price(save, entry)
	_check(expected_price == int(round(100.0 * GameData.upgrade_keep_mult(save))), "sale price uses keep multiplier")
	main.hud.inventory_tab = "keepnet"
	main.hud.open_overlay("inventory")
	await process_frame
	main.sell_keepnet(-1)
	await process_frame
	_check(int(save["coins"]) == expected_price, "sell all adds keepnet value to coins")
	_check(InventoryModel.keepnet(save).is_empty(), "keepnet empty after sell all")

	# Full overlay render on both languages (including expanded inventory).
	await _open_all_overlays(main)
	main.hud.inventory_tab = "gear"
	main.hud.open_overlay("inventory")
	await process_frame
	Loc.set_language("ru")
	main.hud.rebuild_for_language()
	await process_frame
	_check(main.hud.current_overlay == "inventory", "language rebuild preserves inventory overlay")
	await _open_all_overlays(main)
	Loc.set_language("en")
	main.hud.rebuild_for_language()
	await process_frame

	# Russian coverage for every string added by the inventory / quick switch UI.
	var ru_keys := [
		"INVENTORY", "GEAR & UPGRADES", "KEEPNET (CAUGHT FISH)", "OPEN INVENTORY  [I]",
		"Your tackle box, your rules. Only items you own are shown here.",
		"EQUIPPED", "EQUIP", "SELECT", "ACTIVE", "ACTIVATE", "DEACTIVATE", "OWNED",
		"Stock: x%d", "Works for:", "No fish in the keepnet yet. Keep a catch to store it here until you sell it.",
		"SELL ALL  ·  +%d", "SELL  ·  +%d", "KEEPNET", "Keepnet value: %d coins", "%d fish  ·  %s",
		"Sold %d fish for %d coins.", "The keepnet is empty.", "Current bonuses", "Upgrade levels",
		"Gear for sale", "GEAR FOR SALE", "All gear is already owned.",
		"Slot cleared. Its bonuses are no longer active.",
		"The lantern, boat, pack and groundbait you toggle here change your real bonuses immediately.",
		"Only items you own or have in stock are listed here.", "LINE %.2f  ·  LUCK %.2f",
		"Cast range %.2f  ·  Line durability %.2f  ·  Rarity luck x%.2f", "Rarity bonus x%.2f",
		"This rod is in your hands.", "New gear: %s", "Gear equipped: %s", "Gear disabled: %s",
		"Your last %s was used up. Pick another bait from your inventory ([I]).",
		"Pick another bait in your inventory ([I]) or restock in the Tackle Shop ([B]).",
		"Switched to %s.", "You have no other rods yet. Visit the Tackle Shop ([B]).",
		"No other bait in stock. Restock in the Tackle Shop ([B]).",
		"Kept in the keepnet  ·  +%d XP",
		"%s is waiting in your keepnet. Sell fish from your inventory ([I]).",
		"The last %s is gone. Switched to %s — pick another bait in your inventory ([I]).",
		"Keep it in the keepnet, or release it for +25% coins and XP.",
		"BOATS", "BACKPACK", "LANTERN",
		"+%d%% cast range  ·  -%d%% surge tension", "+%d%% coins when keeping fish",
		"+%d%% glow  ·  +%d%% rare luck",
		"Total bonuses: +%d%% cast range  ·  -%d%% surge tension  ·  +%d%% glow  ·  +%d%% rare luck  ·  +%d%% coins from keepnet  ·  -%d%% bite wait",
		"[WASD] Walk   [SHIFT] Run   [Q] Bait   [R] Rod   [I] Inventory",
		"R  —  switch to the next owned rod     MOUSE WHEEL  —  cycle owned baits     SHIFT + WHEEL  —  cycle owned rods",
		"I  —  inventory: owned rods, baits, gear and keepnet",
		"TAB  —  journal     B  —  tackle shop     M  —  travel map     I  —  inventory     ESC  —  pause",
	]
	for k in ru_keys:
		if not Loc.RU.has(k) or str(Loc.RU[k]) == k:
			failures.append("RU missing: " + k)
	for uid in ContentGear.GEAR.keys():
		var g: Dictionary = ContentGear.GEAR[uid]
		for f in ["name", "tag", "desc", "effect"]:
			if not Loc.RU.has(str(g[f])):
				failures.append("RU missing gear %s: %s" % [uid, g[f]])
	for slot in ContentGear.SLOTS.keys():
		if not Loc.RU.has(str(ContentGear.SLOTS[slot]["name"])):
			failures.append("RU missing gear slot: " + str(slot))

	if failures.is_empty():
		print("INVENTORY CHECK OK")
	else:
		print("INVENTORY CHECK FAILED: %d" % failures.size())
		for f in failures:
			print("  - " + str(f))
	quit(0 if failures.is_empty() else 1)
