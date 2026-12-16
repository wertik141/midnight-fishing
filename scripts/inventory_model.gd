class_name InventoryModel
extends RefCounted
## Pure data helpers behind the Inventory overlay: owned items, keepnet storage and sales.
## No UI code lives here so the rules can be reused by the HUD, main and tests.

const MAX_KEEPNET := 60


static func owned_rods(save: Dictionary) -> Array:
	var out: Array = []
	for rid in GameData.ROD_ORDER:
		if rid in save.get("rods", []):
			out.append(rid)
	return out


static func owned_baits(save: Dictionary) -> Array:
	var out: Array = []
	var stock: Dictionary = save.get("baits", {})
	for bid in GameData.BAIT_ORDER:
		var bd: Dictionary = GameData.BAITS[bid]
		if bool(bd.get("infinite", false)) or int(stock.get(bid, 0)) > 0:
			out.append(bid)
	return out


## Returns remaining count, or -1 for unlimited (infinite) baits.
static func stock_of(save: Dictionary, bid: String) -> int:
	var bd: Dictionary = GameData.BAITS.get(bid, {})
	if bd.is_empty():
		return 0
	if bool(bd.get("infinite", false)):
		return -1
	return int(save.get("baits", {}).get(bid, 0))


## Species ids this bait is effective for, strongest affinity first.
static func bait_targets(bid: String, limit: int = 8) -> Array:
	var scored: Array = []
	for sid in GameData.SPECIES.keys():
		var sp: Dictionary = GameData.SPECIES[sid]
		var w: float = float(sp.get("baits", {}).get(bid, 0.0))
		if w > 0.0:
			scored.append([sid, w])
	scored.sort_custom(func(a, b): return float(a[1]) > float(b[1]))
	var out: Array = []
	for i in range(mini(limit, scored.size())):
		out.append(scored[i][0])
	return out


static func bait_target_names(bid: String, limit: int = 8) -> String:
	var names: Array = []
	for sid in bait_targets(bid, limit):
		names.append(Loc.t(GameData.SPECIES[sid]["name"]))
	return " · ".join(names)


static func owned_gear(save: Dictionary) -> Array:
	var out: Array = []
	var owned: Array = save.get("gear", {}).get("owned", [])
	for uid in _gear_order():
		if uid in owned:
			out.append(uid)
	return out


static func _gear_order() -> Array:
	var out: Array = []
	for uid in ContentGear.GEAR.keys():
		out.append(uid)
	return out


## Gear for one slot that the player owns, in catalogue order.
static func owned_gear_for_slot(save: Dictionary, slot: String) -> Array:
	var out: Array = []
	var owned: Array = save.get("gear", {}).get("owned", [])
	for uid in _gear_order():
		var g: Dictionary = ContentGear.GEAR[uid]
		if str(g["slot"]) == slot and uid in owned:
			out.append(uid)
	return out


static func active_gear(save: Dictionary, slot: String) -> String:
	var act: Dictionary = save.get("gear", {}).get("active", {})
	var uid: String = str(act.get(slot, ""))
	if uid == "":
		return ""
	if not ContentGear.GEAR.has(uid):
		return ""
	if str(ContentGear.GEAR[uid]["slot"]) != slot:
		return ""
	return uid


# --- Keepnet ---------------------------------------------------------------

static func keepnet(save: Dictionary) -> Array:
	var kn = save.get("keepnet", [])
	if typeof(kn) != TYPE_ARRAY:
		return []
	return kn


## Coins the player receives for one kept fish (base catch value × backpack/gear bonuses).
static func sale_price(save: Dictionary, entry: Dictionary) -> int:
	return int(round(float(entry.get("coins", 0)) * GameData.upgrade_keep_mult(save)))


static func keepnet_total(save: Dictionary) -> int:
	var total := 0
	for e in keepnet(save):
		total += sale_price(save, e)
	return total


## Adds a caught fish to the keepnet; returns its entry. If the net is full the oldest fish is auto-sold.
static func add_to_keepnet(save: Dictionary, info: Dictionary) -> Dictionary:
	if typeof(save.get("keepnet", null)) != TYPE_ARRAY:
		save["keepnet"] = []
	var entry := {
		"species": str(info.get("species", "perch")),
		"kg": float(info.get("kg", 0.0)),
		"cm": float(info.get("cm", 0.0)),
		"coins": int(info.get("coins", 0)),
	}
	var net: Array = save["keepnet"]
	if net.size() >= MAX_KEEPNET:
		var oldest: Dictionary = net.pop_front()
		save["coins"] = int(save.get("coins", 0)) + sale_price(save, oldest)
	net.append(entry)
	return entry


## Sells one fish (index >= 0) or everything (index < 0). Returns coins gained and removes sold entries.
static func sell_keepnet(save: Dictionary, index: int = -1) -> int:
	var net: Array = keepnet(save)
	if net.is_empty():
		return 0
	var gained := 0
	if index < 0:
		for e in net:
			gained += sale_price(save, e)
		net.clear()
	else:
		var i: int = clampi(index, 0, net.size() - 1)
		gained += sale_price(save, net[i])
		net.remove_at(i)
	save["coins"] = int(save.get("coins", 0)) + gained
	return gained
