class_name ContentGear
extends RefCounted
## Toggleable equipment shown in the Inventory "Gear & Upgrades" tab.
## One item per slot can be active; bonuses are multipliers applied on top of upgrade levels.
## Bonus keys: cast (range), surge (tension < 1), glow (lantern), luck (rare fish), keep (coins), wait (bite time < 1).

const SLOT_ORDER := ["boat", "lantern", "backpack", "groundbait"]

const SLOTS := {
	"boat": {"name": "Boat", "icon": "anchor", "color": Color("7FD6FF")},
	"lantern": {"name": "Lantern", "icon": "sparkle", "color": Color("9BFFF0")},
	"backpack": {"name": "Backpack & Keepnet", "icon": "weight", "color": Color("FFD27A")},
	"groundbait": {"name": "Groundbait", "icon": "fish", "color": Color("FF9A6A")},
}

const DEFAULT_OWNED := ["dory", "tin_lantern", "creel", "herb_pack"]

const GEAR := {
	# --- Boats -------------------------------------------------------------
	"dory": {
		"slot": "boat", "name": "Patched Dory", "tag": "Starter Boat", "price": 0,
		"icon": "anchor", "color": Color("8FA6BC"),
		"desc": "A humble patched rowboat. She creaks, she leaks a little, she always brings you home.",
		"effect": "No bonus.",
		"bonus": {},
	},
	"cedar_skiff": {
		"slot": "boat", "name": "Cedar Skiff", "tag": "Boat", "price": 900,
		"icon": "anchor", "color": Color("7FD6FF"),
		"desc": "Light cedar planks and a keen bow. Casts fly further and the hull rides out surges calmly.",
		"effect": "+6% cast range, -5% surge tension.",
		"bonus": {"cast": 1.06, "surge": 0.95},
	},
	"moon_cruiser": {
		"slot": "boat", "name": "Moonlit Cruiser", "tag": "Luxury Boat", "price": 2800,
		"icon": "anchor", "color": Color("B5A6FF"),
		"desc": "A long silver cruiser with moonstone runners. It slices through the swell like a blade.",
		"effect": "+12% cast range, -10% surge tension.",
		"bonus": {"cast": 1.12, "surge": 0.90},
	},
	# --- Lanterns ----------------------------------------------------------
	"tin_lantern": {
		"slot": "lantern", "name": "Tin Lantern", "tag": "Starter Lantern", "price": 0,
		"icon": "sparkle", "color": Color("FFC978"),
		"desc": "A dented tin lamp with a steady little flame. It has seen every dock on the lake.",
		"effect": "No bonus.",
		"bonus": {},
	},
	"storm_glass": {
		"slot": "lantern", "name": "Storm Glass", "tag": "Lantern", "price": 800,
		"icon": "sparkle", "color": Color("9BFFF0"),
		"desc": "Thick sea-glass panes that keep a bright flame alive through rain and gale.",
		"effect": "+12% lantern glow, +4% rare fish luck.",
		"bonus": {"glow": 1.12, "luck": 1.04},
	},
	"star_beacon": {
		"slot": "lantern", "name": "Starlight Beacon", "tag": "Lantern", "price": 2600,
		"icon": "sparkle", "color": Color("FFE0A0"),
		"desc": "A shard of fallen star burns inside this lamp, painting the water in pale gold.",
		"effect": "+25% lantern glow, +8% rare fish luck.",
		"bonus": {"glow": 1.25, "luck": 1.08},
	},
	# --- Backpacks / keepnets ---------------------------------------------
	"creel": {
		"slot": "backpack", "name": "Woven Creel", "tag": "Starter Pack", "price": 0,
		"icon": "weight", "color": Color("C9A36A"),
		"desc": "A simple wicker creel lined with damp reeds. It keeps a day's catch fresh enough.",
		"effect": "No bonus.",
		"bonus": {},
	},
	"oilskin_pack": {
		"slot": "backpack", "name": "Oilskin Pack", "tag": "Backpack", "price": 700,
		"icon": "weight", "color": Color("FFD27A"),
		"desc": "Waxed canvas and cedar shavings keep your fish cold, firm and ready for a better price.",
		"effect": "+8% coins from fish sold from the keepnet.",
		"bonus": {"keep": 1.08},
	},
	"deep_cooler": {
		"slot": "backpack", "name": "Deep Cooler Pack", "tag": "Backpack", "price": 2400,
		"icon": "weight", "color": Color("A8E6FF"),
		"desc": "A lined cooler-pack with river-ice pockets. Market fish arrive as fresh as the moment they left the water.",
		"effect": "+16% coins from fish sold from the keepnet.",
		"bonus": {"keep": 1.16},
	},
	# --- Groundbaits (прикормки) ------------------------------------------
	"herb_pack": {
		"slot": "groundbait", "name": "Herb Groundbait", "tag": "Starter Mix", "price": 0,
		"icon": "fish", "color": Color("9BE06A"),
		"desc": "A modest pouch of crushed herbs and grain. Scattered before a cast, it draws fish in a little sooner.",
		"effect": "-5% bite wait, +2% rare fish luck.",
		"bonus": {"wait": 0.95, "luck": 1.02},
	},
	"sweetseed_mix": {
		"slot": "groundbait", "name": "Sweetseed Mix", "tag": "Groundbait", "price": 600,
		"icon": "fish", "color": Color("FFD27A"),
		"desc": "Roasted seeds and honey dust. The scent cloud spreads wide and brings curious fish running.",
		"effect": "-10% bite wait, +5% rare fish luck.",
		"bonus": {"wait": 0.90, "luck": 1.05},
	},
	"moon_chum": {
		"slot": "groundbait", "name": "Moonlit Chum", "tag": "Groundbait", "price": 2000,
		"icon": "fish", "color": Color("C48BFF"),
		"desc": "Silver shavings and glowmoss ground into a luminous chum. Legends notice the shimmer.",
		"effect": "-16% bite wait, +10% rare fish luck.",
		"bonus": {"wait": 0.84, "luck": 1.10},
	},
}
