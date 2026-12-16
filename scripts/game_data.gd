class_name GameData
extends RefCounted
## Central design data for Midnight Fishing: fish, baits, rods, locations, orders.

const VERSION := "1.0.0"
const SAVE_PATH := "user://midnight_fishing_save.json"

const GRAPHIC_QUALITY_ORDER := ["low", "medium", "high"]
const GRAPHIC_QUALITY_LABELS := {"low": "Low", "medium": "Medium", "high": "High"}

const RARITIES := {
	"common": {"name": "Common", "color": Color("9DBBCB"), "tier": 1, "glow": 0.08},
	"uncommon": {"name": "Uncommon", "color": Color("79DFB0"), "tier": 2, "glow": 0.18},
	"rare": {"name": "Rare", "color": Color("5AB8FF"), "tier": 3, "glow": 0.38},
	"epic": {"name": "Epic", "color": Color("C48BFF"), "tier": 4, "glow": 0.62},
	"legendary": {"name": "Legendary", "color": Color("FFCE5C"), "tier": 5, "glow": 0.95},
	"mythic": {"name": "Mythic", "color": Color("FF9CF2"), "tier": 6, "glow": 1.0},
}

## Base content lives in the constants below; additional content modules are merged in
## when the class loads, so every lookup (GameData.SPECIES, GameData.RODS, ...) sees everything.
const BASE_BAIT_ORDER := ["worm", "dough", "minnow", "spinner", "frog", "glowbug"]
const BASE_ROD_ORDER := ["bamboo", "carbon", "storm", "phantom"]
const BASE_LOCATION_ORDER := ["pinewood", "mistcove", "emberpier"]

static var BAIT_ORDER: Array = BASE_BAIT_ORDER + ContentBaits.BAIT_ORDER
static var ROD_ORDER: Array = BASE_ROD_ORDER + ContentRods.ROD_ORDER
static var LOCATION_ORDER: Array = BASE_LOCATION_ORDER + ContentLocations.LOCATION_ORDER
static var BAITS: Dictionary = _merge_base(BASE_BAITS, ContentBaits.BAITS)
static var RODS: Dictionary = _build_rods()
static var SPECIES: Dictionary = _merge_base(BASE_SPECIES, ContentFish.SPECIES)
static var LOCATIONS: Dictionary = _merge_base(BASE_LOCATIONS, ContentLocations.LOCATIONS)
static var UPGRADES: Dictionary = ContentUpgrades.UPGRADES
static var UPGRADE_ORDER: Array = ContentUpgrades.ORDER


static func _merge_base(base: Dictionary, extra: Dictionary) -> Dictionary:
	var out: Dictionary = base.duplicate(true)
	for k in extra.keys():
		out[k] = extra[k]
	return out


const ROD_STYLE_BY_ID := {"bamboo": "wood", "carbon": "carbon", "storm": "storm", "phantom": "phantom"}


static func _build_rods() -> Dictionary:
	var out: Dictionary = {}
	for rid in BASE_RODS.keys():
		var r: Dictionary = BASE_RODS[rid].duplicate(true)
		r["line"] = float(r.get("line", 1.0))
		r["luck"] = float(r.get("luck", 1.0))
		r["style"] = str(r.get("style", ROD_STYLE_BY_ID.get(rid, "classic")))
		out[rid] = r
	for rid in ContentRods.RODS.keys():
		out[rid] = ContentRods.RODS[rid]
	return out


const BASE_BAITS := {
	"worm": {
		"name": "Nightcrawler", "short": "Worm", "price": 4, "infinite": true,
		"color": Color("E88A8A"), "glyph": "worm",
		"desc": "A wriggling classic. Perch, bream and tench cannot resist it.",
		"tip": "Reliable all-round bait. Always in your tackle box.",
	},
	"dough": {
		"name": "Honey Dough", "short": "Dough", "price": 7, "infinite": false,
		"color": Color("F0C978"), "glyph": "dough",
		"desc": "Sweet, sticky and beloved by carp, bream and phantom koi.",
		"tip": "Best for calm bottom feeders and colourful koi.",
	},
	"minnow": {
		"name": "Live Minnow", "short": "Minnow", "price": 12, "infinite": false,
		"color": Color("8FC7D9"), "glyph": "minnow",
		"desc": "A lively silver bait that draws the lake's big predators.",
		"tip": "Pike, walleye, catfish and sturgeon hunt this.",
	},
	"spinner": {
		"name": "Firetail Spinner", "short": "Spinner", "price": 18, "infinite": false,
		"color": Color("FF9A4A"), "glyph": "spinner",
		"desc": "A flashing brass blade with a fiery tassel. Built to provoke.",
		"tip": "Great for trout, perch and aggressive pike.",
	},
	"frog": {
		"name": "Rubber Frog", "short": "Frog", "price": 22, "infinite": false,
		"color": Color("7FCB6A"), "glyph": "frog",
		"desc": "A chunky surface lure that sends ripples through the shallows.",
		"tip": "Top choice for monster pike and channel catfish.",
	},
	"glowbug": {
		"name": "Glowbug", "short": "Glowbug", "price": 28, "infinite": false,
		"color": Color("7EF4E0"), "glyph": "glowbug",
		"desc": "A bioluminescent lure that hums softly in the dark water.",
		"tip": "Attracts rare and legendary nocturnal fish.",
	},
}

const BASE_RODS := {
	"bamboo": {
		"name": "Old Willow Rod", "tag": "Starter", "price": 0,
		"power": 1.0, "reel": 1.0, "cast": 1.0,
		"desc": "A trusty cane rod handed down through generations of dock anglers.",
		"blank": Color("8A6A3C"), "grip": Color("C9A36A"), "wrap": Color("2B2620"), "accent": Color("E7B35A"),
	},
	"carbon": {
		"name": "Carbon Nightcaster", "tag": "Balanced", "price": 300,
		"power": 1.2, "reel": 1.15, "cast": 1.22,
		"desc": "Lightweight graphite blank with crisp response and a silky reel.",
		"blank": Color("202733"), "grip": Color("3A4252"), "wrap": Color("5CC8FF"), "accent": Color("8FE3FF"),
	},
	"storm": {
		"name": "Stormcaller", "tag": "Fast Reel", "price": 700,
		"power": 1.36, "reel": 1.42, "cast": 1.32,
		"desc": "A rain-forged rod with a high-speed reel that wins long battles.",
		"blank": Color("2B3340"), "grip": Color("6B4B2E"), "wrap": Color("FF9A4A"), "accent": Color("FFC06A"),
	},
	"phantom": {
		"name": "Phantom Moonwhisper", "tag": "Master", "price": 1400,
		"power": 1.62, "reel": 1.5, "cast": 1.5,
		"desc": "Forged from starlight and deep-water carbon. Tames the untamable.",
		"blank": Color("1B1830"), "grip": Color("2A2545"), "wrap": Color("B58CFF"), "accent": Color("7EF4E0"),
	},
}

## Affinity tables: base weight, bait multipliers, location multipliers.
const BASE_SPECIES := {
	"perch": {
		"name": "River Perch", "latin": "Perca fluviatilis", "rarity": "common",
		"min_kg": 0.08, "max_kg": 0.9, "min_cm": 14.0, "max_cm": 38.0, "value": 40,
		"weight": 27.0, "fight": 0.62, "speed": 0.8, "stamina": 0.88, "jump": 0.12,
		"shape": "perch", "tail": "fork", "dorsal": "spiny", "depth": 0.16, "width": 0.06,
		"belly": 0.65, "head_flat": 0.0, "tail_size": 0.2, "fin_size": 1.0,
		"pattern": 0, "pattern_scale": 1.0,
		"body": Color("D7A53F"), "belly_color": Color("F3E4B8"), "fin": Color("E45D2A"),
		"accent": Color("1E2D25"), "eye": Color("E9B84C"),
		"emission": Color("000000"), "emission_strength": 0.0, "metallic": 0.38, "roughness": 0.28,
		"baits": {"worm": 3.0, "spinner": 1.4, "glowbug": 0.8, "dough": 0.3, "minnow": 0.35, "frog": 0.15},
		"locations": {"pinewood": 1.25, "mistcove": 0.9, "emberpier": 1.0},
		"desc": "Bold dark bars, tangerine fins and plenty of attitude. A dock-side favourite that fights above its weight.",
		"hint": "Try Nightcrawlers near the dock posts at Pinewood.",
	},
	"bream": {
		"name": "Common Bream", "latin": "Abramis brama", "rarity": "common",
		"min_kg": 0.3, "max_kg": 2.8, "min_cm": 25.0, "max_cm": 55.0, "value": 42,
		"weight": 22.0, "fight": 0.68, "speed": 0.62, "stamina": 0.82, "jump": 0.05,
		"shape": "deep", "tail": "fork", "dorsal": "sail", "depth": 0.225, "width": 0.072,
		"belly": 1.0, "head_flat": 0.0, "tail_size": 0.21, "fin_size": 0.9,
		"pattern": 3, "pattern_scale": 1.0,
		"body": Color("8A7B5C"), "belly_color": Color("E9D9A8"), "fin": Color("5D4B3A"),
		"accent": Color("3B3227"), "eye": Color("D8B25C"),
		"emission": Color("000000"), "emission_strength": 0.0, "metallic": 0.5, "roughness": 0.24,
		"baits": {"worm": 2.6, "dough": 2.8, "glowbug": 0.6, "spinner": 0.2, "minnow": 0.2, "frog": 0.1},
		"locations": {"pinewood": 1.3, "mistcove": 0.95, "emberpier": 0.95},
		"desc": "A tall, bronze-flanked scrapper with a deep belly and a surprisingly stubborn pull.",
		"hint": "Honey Dough or Nightcrawlers on calm water work best.",
	},
	"trout": {
		"name": "Brown Trout", "latin": "Salmo trutta", "rarity": "uncommon",
		"min_kg": 0.4, "max_kg": 4.6, "min_cm": 28.0, "max_cm": 72.0, "value": 78,
		"weight": 12.0, "fight": 1.08, "speed": 1.25, "stamina": 0.8, "jump": 0.45,
		"shape": "stream", "tail": "fork", "dorsal": "soft", "depth": 0.13, "width": 0.05,
		"belly": 0.55, "head_flat": 0.0, "tail_size": 0.22, "fin_size": 0.9,
		"pattern": 1, "pattern_scale": 1.0,
		"body": Color("A9803F"), "belly_color": Color("F2DDB0"), "fin": Color("B87436"),
		"accent": Color("2A1E16"), "eye": Color("F0C862"),
		"emission": Color("000000"), "emission_strength": 0.0, "metallic": 0.35, "roughness": 0.26,
		"baits": {"worm": 1.6, "spinner": 3.2, "minnow": 1.4, "glowbug": 0.7, "dough": 0.2, "frog": 0.15},
		"locations": {"pinewood": 1.15, "mistcove": 1.05, "emberpier": 1.25},
		"desc": "Speckled, gold-plated and famous for wild leaps when hooked. Spinners drive it wild.",
		"hint": "Cast far with a Firetail Spinner, especially at Emberfall Pier.",
	},
	"tench": {
		"name": "Golden Tench", "latin": "Tinca tinca", "rarity": "uncommon",
		"min_kg": 0.5, "max_kg": 3.2, "min_cm": 30.0, "max_cm": 56.0, "value": 74,
		"weight": 8.0, "fight": 0.9, "speed": 0.7, "stamina": 0.9, "jump": 0.04,
		"shape": "deep", "tail": "fan", "dorsal": "sail", "depth": 0.19, "width": 0.075,
		"belly": 0.85, "head_flat": 0.0, "tail_size": 0.22, "fin_size": 1.05,
		"pattern": 10, "pattern_scale": 1.0,
		"body": Color("6E7C38"), "belly_color": Color("D8C268"), "fin": Color("3E4B28"),
		"accent": Color("24301A"), "eye": Color("E05A3A"),
		"emission": Color("000000"), "emission_strength": 0.0, "metallic": 0.42, "roughness": 0.27,
		"baits": {"worm": 2.4, "dough": 2.6, "glowbug": 0.7, "spinner": 0.2, "minnow": 0.2, "frog": 0.15},
		"locations": {"pinewood": 1.05, "mistcove": 1.35, "emberpier": 0.9},
		"desc": "Olive-gold scales, crimson eyes and broad paddle fins. A quiet prize of misty shallows.",
		"hint": "Honey Dough in the mist of Mistveil Cove.",
	},
	"pike": {
		"name": "Northern Pike", "latin": "Esox lucius", "rarity": "uncommon",
		"min_kg": 1.2, "max_kg": 9.5, "min_cm": 48.0, "max_cm": 118.0, "value": 86,
		"weight": 8.5, "fight": 1.22, "speed": 1.3, "stamina": 0.78, "jump": 0.4,
		"shape": "torpedo", "tail": "fork", "dorsal": "rear", "depth": 0.115, "width": 0.047,
		"belly": 0.45, "head_flat": 0.0, "tail_size": 0.23, "fin_size": 0.95, "jaw": 1.0,
		"pattern": 2, "pattern_scale": 1.0,
		"body": Color("526F3E"), "belly_color": Color("D5D2A2"), "fin": Color("9A6A2F"),
		"accent": Color("D8E0A6"), "eye": Color("E8C14A"),
		"emission": Color("000000"), "emission_strength": 0.0, "metallic": 0.3, "roughness": 0.3,
		"baits": {"worm": 0.8, "spinner": 2.8, "minnow": 2.6, "frog": 3.0, "glowbug": 0.8, "dough": 0.05},
		"locations": {"pinewood": 1.1, "mistcove": 1.0, "emberpier": 1.3},
		"desc": "A long green ambush predator with a duck-bill jaw and rows of pale spots. All muscle and teeth.",
		"hint": "Spinners, minnows or frogs. Hold on tight.",
	},
	"walleye": {
		"name": "Glasseye Walleye", "latin": "Sander vitreus", "rarity": "uncommon",
		"min_kg": 0.6, "max_kg": 5.4, "min_cm": 35.0, "max_cm": 82.0, "value": 92,
		"weight": 7.0, "fight": 1.02, "speed": 1.1, "stamina": 0.82, "jump": 0.2,
		"shape": "stream", "tail": "fork", "dorsal": "spiny", "depth": 0.145, "width": 0.052,
		"belly": 0.6, "head_flat": 0.0, "tail_size": 0.21, "fin_size": 0.95,
		"pattern": 4, "pattern_scale": 1.0,
		"body": Color("9A8B46"), "belly_color": Color("EFE2B8"), "fin": Color("B58437"),
		"accent": Color("4A3F22"), "eye": Color("F6E27A"),
		"emission": Color("F6E27A"), "emission_strength": 0.35, "metallic": 0.45, "roughness": 0.24,
		"baits": {"minnow": 3.0, "spinner": 1.6, "glowbug": 2.2, "worm": 0.9, "frog": 0.6, "dough": 0.05},
		"locations": {"pinewood": 1.0, "mistcove": 1.25, "emberpier": 1.15},
		"desc": "A marble-flanked night hunter with luminous golden eyes that see straight through the dark.",
		"hint": "Live Minnows or Glowbugs in Mistveil Cove.",
	},
	"carp": {
		"name": "Mirror Carp", "latin": "Cyprinus carpio", "rarity": "rare",
		"min_kg": 2.5, "max_kg": 14.0, "min_cm": 46.0, "max_cm": 98.0, "value": 155,
		"weight": 4.4, "fight": 1.28, "speed": 0.85, "stamina": 0.9, "jump": 0.18,
		"shape": "deep", "tail": "fan", "dorsal": "sail", "depth": 0.235, "width": 0.088,
		"belly": 1.0, "head_flat": 0.0, "tail_size": 0.23, "fin_size": 1.05, "barbels": 2,
		"pattern": 3, "pattern_scale": 1.5,
		"body": Color("A87C42"), "belly_color": Color("E9D29B"), "fin": Color("7A512C"),
		"accent": Color("4A301C"), "eye": Color("D9AE55"),
		"emission": Color("000000"), "emission_strength": 0.0, "metallic": 0.55, "roughness": 0.22,
		"baits": {"dough": 3.4, "worm": 1.2, "glowbug": 0.7, "minnow": 0.2, "spinner": 0.1, "frog": 0.1},
		"locations": {"pinewood": 1.2, "mistcove": 1.05, "emberpier": 1.1},
		"desc": "Armoured in great bronze mirror scales, this heavyweight bulldozes through the water with relentless power.",
		"hint": "Honey Dough at Pinewood Dock. Be ready to loosen the drag.",
	},
	"catfish": {
		"name": "Channel Catfish", "latin": "Ictalurus punctatus", "rarity": "rare",
		"min_kg": 3.0, "max_kg": 18.0, "min_cm": 55.0, "max_cm": 126.0, "value": 148,
		"weight": 3.6, "fight": 1.32, "speed": 0.85, "stamina": 0.92, "jump": 0.12,
		"shape": "catfish", "tail": "fork", "dorsal": "soft", "depth": 0.145, "width": 0.1,
		"belly": 0.8, "head_flat": 0.35, "tail_size": 0.21, "fin_size": 0.95, "barbels": 6,
		"pattern": 6, "pattern_scale": 1.0,
		"body": Color("4B5560"), "belly_color": Color("C8C5B5"), "fin": Color("333A44"),
		"accent": Color("1E252D"), "eye": Color("B8C0A0"),
		"emission": Color("000000"), "emission_strength": 0.0, "metallic": 0.25, "roughness": 0.35,
		"baits": {"minnow": 2.2, "frog": 2.8, "worm": 1.8, "glowbug": 1.1, "spinner": 0.3, "dough": 0.3},
		"locations": {"pinewood": 1.0, "mistcove": 1.2, "emberpier": 1.25},
		"desc": "A broad-headed bottom dweller with six sensitive barbels and dark spotted flanks. Pulls like a freight train.",
		"hint": "Rubber Frogs or Nightcrawlers after the rain at Emberfall Pier.",
	},
	"eel": {
		"name": "Silver Eel", "latin": "Anguilla anguilla", "rarity": "rare",
		"min_kg": 0.8, "max_kg": 4.6, "min_cm": 58.0, "max_cm": 112.0, "value": 160,
		"weight": 3.2, "fight": 1.12, "speed": 1.0, "stamina": 0.86, "jump": 0.05,
		"shape": "eel", "tail": "eel", "dorsal": "eel", "depth": 0.085, "width": 0.042,
		"belly": 0.45, "head_flat": 0.0, "tail_size": 0.16, "fin_size": 0.85,
		"pattern": 7, "pattern_scale": 1.0,
		"body": Color("49554A"), "belly_color": Color("D8D4B0"), "fin": Color("2E3832"),
		"accent": Color("151D19"), "eye": Color("D9C36A"),
		"emission": Color("000000"), "emission_strength": 0.0, "metallic": 0.55, "roughness": 0.2,
		"baits": {"glowbug": 2.6, "worm": 2.2, "minnow": 1.3, "dough": 0.3, "spinner": 0.3, "frog": 0.4},
		"locations": {"pinewood": 0.8, "mistcove": 1.7, "emberpier": 1.1},
		"desc": "A ribbon of moonlight with a whip-like body and a talent for tying knots in your line.",
		"hint": "Nightcrawlers or Glowbugs in the misty waters of Mistveil Cove.",
	},
	"sturgeon": {
		"name": "Lake Sturgeon", "latin": "Acipenser fulvescens", "rarity": "epic",
		"min_kg": 6.0, "max_kg": 36.0, "min_cm": 85.0, "max_cm": 172.0, "value": 330,
		"weight": 1.5, "fight": 1.55, "speed": 0.95, "stamina": 0.95, "jump": 0.25,
		"shape": "sturgeon", "tail": "shark", "dorsal": "soft", "depth": 0.12, "width": 0.084,
		"belly": 0.75, "head_flat": 0.2, "tail_size": 0.22, "fin_size": 0.9, "barbels": 4, "scutes": true,
		"pattern": 8, "pattern_scale": 1.0,
		"body": Color("6B7068"), "belly_color": Color("D4C9A8"), "fin": Color("555A55"),
		"accent": Color("D9CFB0"), "eye": Color("C8B36A"),
		"emission": Color("000000"), "emission_strength": 0.0, "metallic": 0.4, "roughness": 0.32,
		"baits": {"minnow": 2.6, "glowbug": 2.8, "frog": 1.6, "worm": 1.5, "dough": 0.2, "spinner": 0.3},
		"locations": {"pinewood": 0.7, "mistcove": 1.5, "emberpier": 1.45},
		"desc": "An armoured relic from the age of dinosaurs, with jagged bony scutes and a shark-like tail.",
		"hint": "Glowbugs or Live Minnows in mist or rain. Bring a strong rod.",
	},
	"koi": {
		"name": "Phantom Koi", "latin": "Cyprinus rubrofuscus", "rarity": "epic",
		"min_kg": 1.5, "max_kg": 8.5, "min_cm": 48.0, "max_cm": 92.0, "value": 360,
		"weight": 1.2, "fight": 1.1, "speed": 0.9, "stamina": 0.88, "jump": 0.3,
		"shape": "deep", "tail": "flow", "dorsal": "sail", "depth": 0.21, "width": 0.082,
		"belly": 0.9, "head_flat": 0.0, "tail_size": 0.27, "fin_size": 1.35, "barbels": 2,
		"pattern": 5, "pattern_scale": 1.0,
		"body": Color("F2EFE6"), "belly_color": Color("FFFFFF"), "fin": Color("F7E9DA"),
		"accent": Color("FF5B2E"), "eye": Color("2A1A16"),
		"emission": Color("FF7A45"), "emission_strength": 0.22, "metallic": 0.25, "roughness": 0.2,
		"baits": {"dough": 2.8, "glowbug": 2.6, "worm": 0.8, "minnow": 0.1, "spinner": 0.1, "frog": 0.1},
		"locations": {"pinewood": 1.0, "mistcove": 1.65, "emberpier": 0.8},
		"desc": "A drifting ghost of white and ember-orange with long silken fins that glow faintly in the mist.",
		"hint": "Honey Dough or Glowbugs in Mistveil Cove.",
	},
	"leviathan": {
		"name": "Moonfall Leviathan", "latin": "Abyssonyx lunaris", "rarity": "legendary",
		"min_kg": 18.0, "max_kg": 60.0, "min_cm": 135.0, "max_cm": 236.0, "value": 850,
		"weight": 0.22, "fight": 1.85, "speed": 1.15, "stamina": 0.98, "jump": 0.5,
		"shape": "leviathan", "tail": "lunate", "dorsal": "blade", "depth": 0.235, "width": 0.128,
		"belly": 0.85, "head_flat": 0.1, "tail_size": 0.32, "fin_size": 1.25, "barbels": 6, "lure": true, "scutes": true,
		"pattern": 9, "pattern_scale": 1.0,
		"body": Color("152B4A"), "belly_color": Color("4E8EA8"), "fin": Color("1C3E63"),
		"accent": Color("62F5FF"), "eye": Color("8EF8FF"),
		"emission": Color("54E8FF"), "emission_strength": 1.0, "metallic": 0.55, "roughness": 0.2,
		"baits": {"glowbug": 5.0, "frog": 1.8, "minnow": 1.6, "worm": 0.3, "dough": 0.05, "spinner": 0.2},
		"locations": {"pinewood": 0.18, "mistcove": 1.0, "emberpier": 0.45},
		"desc": "A living constellation of the deep. Ancient, luminous and impossibly strong, it rises only when the moon drowns in the lake.",
		"hint": "Only a Glowbug has a real chance of summoning it. Mistveil Cove, after midnight.",
	},
}

const BASE_LOCATIONS := {
	"pinewood": {
		"name": "Pinewood Dock", "weather": "Clear Night", "weather_key": "clear", "temp": "12°C", "start_hour": 21.6,
		"tagline": "Where every ripple catches the moon.",
		"desc": "A weathered timber dock on a quiet pine lake. Gentle water, clear skies and a lantern that never goes out. A fine place for a first cast.",
		"fish_hint": "Perch · Bream · Trout · Mirror Carp · Moonfall Leviathan",
		"accent": Color("F4C56A"),
		"sky_top": Color("02050F"), "sky_horizon": Color("10233F"), "sky_glow": Color("3D639C"),
		"moon_dir": Vector3(-0.32, 0.44, -1.0), "moon_color": Color("DCE9FF"), "moon_size": 0.05,
		"star_intensity": 1.0, "cloud_amount": 0.28, "aurora": 0.0,
		"aurora_a": Color("3BE0B0"), "aurora_b": Color("6A6CFF"),
		"fog_color": Color("0A1830"), "fog_density": 0.0078, "fog_sky_affect": 0.3,
		"ambient_energy": 0.58, "moon_energy": 0.72, "moon_light_color": Color("A9C4FF"),
		"water_deep": Color("030B16"), "water_shallow": Color("07222C"), "water_sky": Color("173253"),
		"water_glitter": 0.95, "water_wave": 0.82, "rain": 0.0, "fireflies": 30, "mist": 12,
		"lantern_color": Color("FFB766"), "lantern_energy": 1.35, "lantern_range": 8.5,
		"tree_tint": Color(0.6, 0.74, 0.95), "wood_tint": Color("5E4230"), "sky_phase": 0.5,
	},
	"mistcove": {
		"name": "Mistveil Cove", "weather": "Thick Mist · Aurora", "weather_key": "mist", "temp": "9°C", "start_hour": 0.8,
		"tagline": "The lake keeps its oldest secrets here.",
		"desc": "A hidden cove wrapped in silver fog, where the aurora bleeds green and violet into the water. Rare fish stir beneath the surface.",
		"fish_hint": "Tench · Walleye · Eel · Sturgeon · Phantom Koi",
		"accent": Color("73F0CF"),
		"sky_top": Color("020D16"), "sky_horizon": Color("0E323B"), "sky_glow": Color("2E8C86"),
		"moon_dir": Vector3(0.3, 0.43, -1.0), "moon_color": Color("D5FFF4"), "moon_size": 0.045,
		"star_intensity": 0.75, "cloud_amount": 0.2, "aurora": 1.0,
		"aurora_a": Color("3BFFC0"), "aurora_b": Color("8B63FF"),
		"fog_color": Color("113039"), "fog_density": 0.018, "fog_sky_affect": 0.62,
		"ambient_energy": 0.46, "moon_energy": 0.48, "moon_light_color": Color("A7EFE4"),
		"water_deep": Color("020F13"), "water_shallow": Color("0A3134"), "water_sky": Color("143F45"),
		"water_glitter": 0.7, "water_wave": 0.62, "rain": 0.0, "fireflies": 42, "mist": 34,
		"lantern_color": Color("7CFFE0"), "lantern_energy": 1.15, "lantern_range": 8.2,
		"tree_tint": Color(0.42, 0.82, 0.78), "wood_tint": Color("586B69"), "sky_phase": 0.92,
	},
	"emberpier": {
		"name": "Emberfall Pier", "weather": "Light Rain", "weather_key": "rain", "temp": "11°C", "start_hour": 4.0,
		"tagline": "Warm lights, cold rain, hungry fish.",
		"desc": "An old iron-and-timber pier lit by amber storm lamps. Rain stitches the surface of the lake while big predators patrol the shadows.",
		"fish_hint": "Pike · Catfish · Trout · Sturgeon · Moonfall Leviathan",
		"accent": Color("FFA45C"),
		"sky_top": Color("04060D"), "sky_horizon": Color("1C1B2E"), "sky_glow": Color("9A5A3E"),
		"moon_dir": Vector3(-0.28, 0.42, -1.0), "moon_color": Color("FFE3C4"), "moon_size": 0.04,
		"star_intensity": 0.22, "cloud_amount": 0.85, "aurora": 0.0,
		"aurora_a": Color("FF8A4C"), "aurora_b": Color("7A4CFF"),
		"fog_color": Color("171823"), "fog_density": 0.016, "fog_sky_affect": 0.5,
		"ambient_energy": 0.44, "moon_energy": 0.38, "moon_light_color": Color("FFC79C"),
		"water_deep": Color("040A12"), "water_shallow": Color("131F28"), "water_sky": Color("2A2734"),
		"water_glitter": 0.38, "water_wave": 1.35, "rain": 1.0, "fireflies": 0, "mist": 16,
		"lantern_color": Color("FF9A4C"), "lantern_energy": 1.65, "lantern_range": 9.5,
		"tree_tint": Color(0.62, 0.5, 0.58), "wood_tint": Color("684636"), "sky_phase": 0.72,
	},
}

const PREDATORS := ["pike", "walleye", "catfish", "sturgeon", "leviathan", "woodpike", "bog_king", "fjord_serpent", "lamplighter", "winter_king", "viper_gulper", "shadow_barracuda", "void_shark", "kraken", "eclipse_serpent", "world_eater"]

const QUESTS := [
	{"id": "first_ripples", "title": "First Ripples", "desc": "Land 3 fish of any kind.", "kind": "any", "arg": "", "goal": 3, "reward": 70, "xp": 45},
	{"id": "perch_patrol", "title": "Perch Patrol", "desc": "Catch 2 River Perch.", "kind": "species", "arg": "perch", "goal": 2, "reward": 65, "xp": 40},
	{"id": "bright_idea", "title": "A Bright Idea", "desc": "Catch a fish on a Firetail Spinner.", "kind": "bait", "arg": "spinner", "goal": 1, "reward": 90, "xp": 55},
	{"id": "tooth_and_tail", "title": "Tooth & Tail", "desc": "Land 2 predators (pike, walleye, catfish, sturgeon or leviathan).", "kind": "predator", "arg": "", "goal": 2, "reward": 160, "xp": 95},
	{"id": "heavyweight", "title": "Heavyweight", "desc": "Catch a fish weighing at least 2.0 kg.", "kind": "min_weight", "arg": "2.0", "goal": 1, "reward": 180, "xp": 110},
	{"id": "rare_find", "title": "A Rare Find", "desc": "Catch a Rare or better fish.", "kind": "min_rarity", "arg": "rare", "goal": 1, "reward": 240, "xp": 150},
	{"id": "cove_call", "title": "The Cove Calls", "desc": "Catch 2 fish in Mistveil Cove.", "kind": "location", "arg": "mistcove", "goal": 2, "reward": 210, "xp": 130},
	{"id": "rain_dance", "title": "Rain Dance", "desc": "Catch 3 fish at Emberfall Pier in the rain.", "kind": "location", "arg": "emberpier", "goal": 3, "reward": 280, "xp": 170},
	{"id": "epic_tale", "title": "An Epic Tale", "desc": "Catch an Epic or Legendary fish.", "kind": "min_rarity", "arg": "epic", "goal": 1, "reward": 450, "xp": 300},
	{"id": "moonfall", "title": "Moonfall", "desc": "Land the legendary Moonfall Leviathan.", "kind": "species", "arg": "leviathan", "goal": 1, "reward": 1500, "xp": 900},
]

const LEVEL_TITLES := [
	"Night Wanderer", "Dock Angler", "Ripple Reader", "Lake Stalker",
	"Moonlit Hunter", "Storm Chaser", "Phantom Angler", "Legend of the Lake",
]


static func new_save() -> Dictionary:
	return {
		"version": VERSION,
		"coins": 45,
		"xp": 0,
		"rods": ["bamboo"],
		"rod": "bamboo",
		"baits": {"worm": 0, "dough": 4, "minnow": 2, "spinner": 2, "frog": 0, "glowbug": 1},
		"bait": "worm",
		"upgrades": {"boat": 0, "backpack": 0, "lantern": 0},
		"gear": {"owned": ["dory", "tin_lantern", "creel", "herb_pack"], "active": {"boat": "dory", "lantern": "tin_lantern", "backpack": "creel", "groundbait": "herb_pack"}},
		"keepnet": [],
		"journal": {},
		"location": "pinewood",
		"quests": {},
		"quests_done": [],
		"stats": {"catches": 0, "released": 0, "kept": 0, "casts": 0, "total_kg": 0.0, "biggest_kg": 0.0, "biggest_fish": "", "snapped": 0, "play_seconds": 0.0},
		"settings": {"music": 0.65, "sfx": 0.8, "ambience": 0.75, "sensitivity": 0.5, "hints": true, "language": "en", "quality": "high"},
		"seen_intro": false,
	}


static func rarity_of(species_id: String) -> Dictionary:
	var sp: Dictionary = SPECIES[species_id]
	return RARITIES[sp["rarity"]]


static func rarity_rank(rarity_name: String) -> int:
	return int(RARITIES[rarity_name]["tier"])


static func level_info(xp: int) -> Dictionary:
	var lvl := 1
	var rem := xp
	var need := 150
	while rem >= need and lvl < 30:
		rem -= need
		lvl += 1
		need = 150 + (lvl - 1) * 130
	var title: String = LEVEL_TITLES[mini(lvl - 1, LEVEL_TITLES.size() - 1)]
	return {"level": lvl, "cur": rem, "need": need, "title": title}


## Roll a fish species, size and value for the given bait/location.
## rod_id and extra_luck scale the odds of rarer species (each rarity tier above common is boosted by `luck` per tier).
static func roll_fish(bait_id: String, loc_id: String, _weather_key: String = "", rod_id: String = "bamboo", extra_luck: float = 1.0) -> Dictionary:
	var rod_luck := 1.0
	if RODS.has(rod_id):
		rod_luck = maxf(1.0, float(RODS[rod_id].get("luck", 1.0)))
	var luck: float = maxf(1.0, rod_luck * maxf(1.0, extra_luck))
	var entries: Array = []
	var total := 0.0
	for sid in SPECIES.keys():
		var sp: Dictionary = SPECIES[sid]
		var bw: float = float(sp["weight"])
		var bait_mult: float = float(sp["baits"].get(bait_id, 0.1))
		var loc_mult: float = float(sp["locations"].get(loc_id, 0.0))
		if loc_mult <= 0.0 or bait_mult <= 0.0:
			continue
		var tier: int = int(RARITIES[sp["rarity"]]["tier"])
		var rarity_mult: float = pow(luck, float(tier - 1)) if tier > 1 else 1.0
		var w: float = bw * bait_mult * loc_mult * rarity_mult
		if w > 0.0:
			entries.append([sid, w])
			total += w
	if entries.is_empty():
		entries.append(["perch", 1.0])
		total = 1.0
	var r := randf() * total
	var chosen: String = entries[0][0]
	for e in entries:
		r -= float(e[1])
		if r <= 0.0:
			chosen = e[0]
			break
	# Size nudge: lucky gear biases toward larger specimens.
	var kg_roll := pow(randf(), 2.15 / (1.0 + (luck - 1.0) * 0.35))
	var kg := lerpf(float(sp_of(chosen)["min_kg"]), float(sp_of(chosen)["max_kg"]), kg_roll)
	var norm: float = clampf((kg - float(sp_of(chosen)["min_kg"])) / maxf(0.001, float(sp_of(chosen)["max_kg"]) - float(sp_of(chosen)["min_kg"])), 0.0, 1.0)
	return make_catch_info(chosen, kg, bait_id, loc_id, norm)


# --- Upgrade helpers ---------------------------------------------------------

static func upgrade_level(save: Dictionary, uid: String) -> int:
	var up: Dictionary = save.get("upgrades", {})
	return clampi(int(up.get(uid, 0)), 0, int(UPGRADES[uid]["max_level"]))


static func upgrade_cost(uid: String, current_level: int) -> int:
	var def: Dictionary = UPGRADES[uid]
	var costs: Array = def["costs"]
	if current_level >= int(def["max_level"]) or current_level < 0 or current_level >= costs.size():
		return -1
	return int(costs[current_level])


## Extra rarity luck from lantern upgrades and active gear (multiplier >= 1.0).
static func upgrade_rarity_luck(save: Dictionary) -> float:
	return 1.0 + 0.05 * float(upgrade_level(save, "lantern"))


## Coins multiplier for fish sold from the keepnet (backpack upgrade × active gear).
static func upgrade_keep_mult(save: Dictionary) -> float:
	return (1.0 + 0.12 * float(upgrade_level(save, "backpack"))) * gear_bonus(save, "keep")


## Cast range multiplier from boat upgrades × active boat.
static func upgrade_cast_mult(save: Dictionary) -> float:
	return (1.0 + 0.06 * float(upgrade_level(save, "boat"))) * gear_bonus(save, "cast")


## Surge tension multiplier from boat upgrades × active boat (< 1.0 means calmer surges).
static func upgrade_surge_mult(save: Dictionary) -> float:
	return maxf(0.4, (1.0 - 0.04 * float(upgrade_level(save, "boat"))) * gear_bonus(save, "surge"))


## Bite wait time multiplier from lantern upgrades × active groundbait.
static func upgrade_wait_mult(save: Dictionary) -> float:
	return maxf(0.4, (1.0 - 0.04 * float(upgrade_level(save, "lantern"))) * gear_bonus(save, "wait"))


## Lantern glow multiplier used by the world light (upgrade × active lantern).
static func upgrade_lantern_mult(save: Dictionary) -> float:
	return (1.0 + 0.14 * float(upgrade_level(save, "lantern"))) * gear_bonus(save, "glow")


## Combined rarity luck: lantern upgrade × all active gear luck bonuses.
static func total_rarity_luck(save: Dictionary) -> float:
	return upgrade_rarity_luck(save) * gear_bonus(save, "luck")


# --- Toggleable gear helpers (ContentGear) -----------------------------------

static func gear_active_id(save: Dictionary, slot: String) -> String:
	var act = save.get("gear", {}).get("active", {}) if typeof(save.get("gear", null)) == TYPE_DICTIONARY else {}
	var uid: String = str(act.get(slot, ""))
	if uid == "" or not ContentGear.GEAR.has(uid):
		return ""
	if str(ContentGear.GEAR[uid]["slot"]) != slot:
		return ""
	return uid


static func gear_bonus(save: Dictionary, key: String) -> float:
	var mult := 1.0
	for slot in ContentGear.SLOT_ORDER:
		var uid: String = gear_active_id(save, slot)
		if uid == "":
			continue
		var bonus: Dictionary = ContentGear.GEAR[uid].get("bonus", {})
		mult *= float(bonus.get(key, 1.0))
	return mult


static func sp_of(sid: String) -> Dictionary:
	return SPECIES[sid]


static func make_catch_info(sid: String, kg: float, bait_id: String, loc_id: String, norm_override: float = -1.0) -> Dictionary:
	var sp: Dictionary = SPECIES[sid]
	var lo := float(sp["min_kg"])
	var hi := float(sp["max_kg"])
	kg = clampf(kg, lo, hi)
	var norm := norm_override
	if norm < 0.0:
		norm = clampf((kg - lo) / max(0.001, hi - lo), 0.0, 1.0)
	var cm := lerpf(float(sp["min_cm"]), float(sp["max_cm"]), pow(norm, 0.36))
	var rarity: Dictionary = RARITIES[sp["rarity"]]
	var coins := int(round(kg * float(sp["value"]) + float(rarity["tier"]) * 4.0))
	var xp := int(round(float(rarity["tier"]) * 18.0 * (1.0 + norm * 0.65) + kg * 0.9))
	var stars := clampi(int(floor(norm * 5.0)) + 1, 1, 5)
	return {
		"species": sid, "kg": kg, "cm": cm, "norm": norm, "stars": stars,
		"coins": coins, "xp": xp, "bait": bait_id, "location": loc_id,
		"rarity": sp["rarity"], "level_mult": 1.0 + norm * 0.75,
	}


static func fish_size_label(kg: float) -> String:
	if kg >= 10.0:
		return "%.1f kg" % kg
	if kg >= 1.0:
		return "%.2f kg" % kg
	return "%.0f g" % (kg * 1000.0)


static func format_time(hour_float: float) -> String:
	var total := int(round(fposmod(hour_float, 24.0) * 60.0))
	var h := int(total / 60) % 24
	var m := total % 60
	return "%02d:%02d" % [h, m]


static func get_active_quests(save: Dictionary) -> Array:
	var active: Array = []
	for q in QUESTS:
		if not (q["id"] in save["quests_done"]):
			active.append(q)
			if active.size() >= 3:
				break
	return active


## Returns progress gained (0 or 1) for a quest for one catch.
static func quest_progress_for(q: Dictionary, info: Dictionary) -> int:
	var kind: String = q["kind"]
	var arg: String = str(q["arg"])
	match kind:
		"any":
			return 1
		"species":
			return 1 if info["species"] == arg else 0
		"predator":
			return 1 if info["species"] in PREDATORS else 0
		"bait":
			return 1 if info["bait"] == arg else 0
		"min_weight":
			return 1 if float(info["kg"]) >= float(arg) else 0
		"min_rarity":
			return 1 if rarity_rank(info["rarity"]) >= rarity_rank(arg) else 0
		"location":
			return 1 if info["location"] == arg else 0
	return 0


static func spawn_from_power(power: float, rod_id: String) -> float:
	var rod: Dictionary = RODS[rod_id]
	return lerpf(7.5, 35.0, clampf(power, 0.0, 1.0)) * float(rod["cast"])
