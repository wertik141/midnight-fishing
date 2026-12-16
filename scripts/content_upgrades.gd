class_name ContentUpgrades
extends RefCounted
## Permanent gear upgrades sold in the Boat / Upgrades shop tab.

const ORDER := ["boat", "backpack", "lantern"]

const UPGRADES := {
	"boat": {
		"name": "Night Skiff", "tag": "Boats", "max_level": 4, "icon": "anchor",
		"color": Color("7FD6FF"),
		"costs": [450, 1200, 2800, 6500],
		"desc": "A steadier, faster skiff that carries your float farther and keeps the line calmer during surges.",
		"effect": "+6% cast range and -4% surge tension per level.",
	},
	"backpack": {
		"name": "Keeper's Pack", "tag": "Backpack", "max_level": 4, "icon": "weight",
		"color": Color("FFD27A"),
		"costs": [350, 950, 2300, 5200],
		"desc": "A waxed canvas keeper's pack with cooling moss. Fish stay fresher and sell for more at the dock.",
		"effect": "+12% coins when you keep a fish per level.",
	},
	"lantern": {
		"name": "Storm Lantern", "tag": "Lantern", "max_level": 4, "icon": "sparkle",
		"color": Color("9BFFF0"),
		"costs": [400, 1100, 2600, 6200],
		"desc": "A brighter, windproof lantern that pushes the darkness back and draws rarer fish to your float.",
		"effect": "+14% lantern glow, +5% rare luck and faster bites per level.",
	},
}
