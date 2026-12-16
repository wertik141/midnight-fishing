class_name ContentRods
extends RefCounted
## Additional rods merged into GameData.RODS. Every rod has its own stats, colors and visual style.
## Stats: power (strength), reel (reel speed), cast (cast range), line (line durability), luck (rarity luck).

const ROD_ORDER := [
	"oak", "fiber", "ice", "tide", "ember", "reed", "lantern", "crystal", "abyss",
	"thorn", "shark", "aurora", "thunderbend", "glacier", "tidebreaker", "phoenix",
	"selenite", "starforge", "crown", "voidwhisper", "worldheart",
]

const RODS := {
	"oak": {
		"name": "Rustic Oak Rod", "tag": "Woodland", "price": 130,
		"power": 1.07, "reel": 1.04, "cast": 1.08, "line": 1.06, "luck": 1.00, "style": "wood",
		"desc": "A hand-carved oak blank with a broad cork grip and brass ferrules. Simple, honest and tough.",
		"blank": Color("6B4A2B"), "grip": Color("C79A5B"), "wrap": Color("3E6B4F"), "accent": Color("E8C26A"),
	},
	"fiber": {
		"name": "Marsh Fiberglass", "tag": "Balanced", "price": 240,
		"power": 1.14, "reel": 1.10, "cast": 1.18, "line": 1.10, "luck": 1.02, "style": "carbon",
		"desc": "Olive fiberglass that bends deep without complaint. A dependable step up for marsh country.",
		"blank": Color("3A5A40"), "grip": Color("8A6B45"), "wrap": Color("A6D96A"), "accent": Color("D7F08A"),
	},
	"ice": {
		"name": "Frostbite Spire", "tag": "Cold Cast", "price": 480,
		"power": 1.22, "reel": 1.16, "cast": 1.28, "line": 1.20, "luck": 1.06, "style": "ice",
		"desc": "Cut from pale glacial crystal and bound in silver thread. Sings softly when the line runs out.",
		"blank": Color("BFEAFF"), "grip": Color("D9F2FF"), "wrap": Color("4FC3F7"), "accent": Color("E8FBFF"),
	},
	"tide": {
		"name": "Tidecaller", "tag": "Sea Reel", "price": 640,
		"power": 1.28, "reel": 1.30, "cast": 1.26, "line": 1.18, "luck": 1.08, "style": "coral",
		"desc": "Wrapped in coral spines and sea-glass rings. Its fast reel was built for long, surging runs.",
		"blank": Color("1E5C6B"), "grip": Color("D9B88A"), "wrap": Color("4FE0D0"), "accent": Color("FFE08A"),
	},
	"ember": {
		"name": "Emberforge Rod", "tag": "Hot Streak", "price": 880,
		"power": 1.34, "reel": 1.24, "cast": 1.30, "line": 1.24, "luck": 1.10, "style": "volcano",
		"desc": "Forged around a live ember core. Glowing bands along the blank pulse brighter as the fight heats up.",
		"blank": Color("3A1A12"), "grip": Color("5A2A1A"), "wrap": Color("FF6A2B"), "accent": Color("FFC44D"),
	},
	"reed": {
		"name": "Whispering Reed", "tag": "Swamp Guide", "price": 1050,
		"power": 1.32, "reel": 1.28, "cast": 1.34, "line": 1.34, "luck": 1.12, "style": "wood",
		"desc": "A bundle of bog-hardened reed and swamp oak. It bends like grass and holds like iron.",
		"blank": Color("6F7A3A"), "grip": Color("8C7B4A"), "wrap": Color("9BE06A"), "accent": Color("D9F26A"),
	},
	"lantern": {
		"name": "Lantern Tender", "tag": "Lucky", "price": 1500,
		"power": 1.42, "reel": 1.36, "cast": 1.36, "line": 1.30, "luck": 1.22, "style": "storm",
		"desc": "A warm amber rod with a lighthouse lens set into the reel. Its glow draws curious fish closer.",
		"blank": Color("2A2620"), "grip": Color("B07A3A"), "wrap": Color("FFC857"), "accent": Color("FFF0A8"),
	},
	"crystal": {
		"name": "Crystal Echo", "tag": "Resonant", "price": 1950,
		"power": 1.46, "reel": 1.42, "cast": 1.40, "line": 1.34, "luck": 1.26, "style": "crystal",
		"desc": "Faceted violet crystal that rings with every strike. The sound carries far through still water.",
		"blank": Color("7A5AC8"), "grip": Color("3A2A6A"), "wrap": Color("9BE8FF"), "accent": Color("E0D0FF"),
	},
	"abyss": {
		"name": "Abyssal Tether", "tag": "Deep Luck", "price": 2500,
		"power": 1.50, "reel": 1.44, "cast": 1.42, "line": 1.42, "luck": 1.32, "style": "abyss",
		"desc": "A trench-dark rod threaded with bioluminescent veins. Something deep always seems to answer it.",
		"blank": Color("0F1E33"), "grip": Color("1A3344"), "wrap": Color("3BE8C8"), "accent": Color("9BFFF0"),
	},
	"thorn": {
		"name": "Thornback Rod", "tag": "Brawler", "price": 3200,
		"power": 1.58, "reel": 1.40, "cast": 1.38, "line": 1.38, "luck": 1.28, "style": "wood",
		"desc": "Barbed hardwood built for close-quarters brawls. It refuses to break, even when the fish is winning.",
		"blank": Color("4A3A2A"), "grip": Color("7A5A3A"), "wrap": Color("C04A2A"), "accent": Color("F0A050"),
	},
	"shark": {
		"name": "Tidefang Rod", "tag": "Predator", "price": 3900,
		"power": 1.56, "reel": 1.50, "cast": 1.46, "line": 1.44, "luck": 1.32, "style": "coral",
		"desc": "Armoured with shark-tooth serrations along the grip. Made to hunt the hunters of the deep.",
		"blank": Color("2A4A5A"), "grip": Color("5A7A8A"), "wrap": Color("E0E8F0"), "accent": Color("6FE0FF"),
	},
	"aurora": {
		"name": "Aurora Spindle", "tag": "Luminous", "price": 4800,
		"power": 1.62, "reel": 1.52, "cast": 1.50, "line": 1.46, "luck": 1.42, "style": "phantom",
		"desc": "Woven from ribbons of green and violet light. It glows in time with the northern sky.",
		"blank": Color("142A3A"), "grip": Color("1E4A4A"), "wrap": Color("6AFFC0"), "accent": Color("B08CFF"),
	},
	"thunderbend": {
		"name": "Thunderbend", "tag": "Storm Master", "price": 5800,
		"power": 1.68, "reel": 1.62, "cast": 1.50, "line": 1.48, "luck": 1.36, "style": "storm",
		"desc": "Lightning caught in a graphite coil. The reel screams like a squall and stops for nothing.",
		"blank": Color("1E2430"), "grip": Color("6B4B2E"), "wrap": Color("FFD23F"), "accent": Color("FFF6C0"),
	},
	"glacier": {
		"name": "Glacier Monarch", "tag": "Ice Master", "price": 7000,
		"power": 1.74, "reel": 1.58, "cast": 1.60, "line": 1.56, "luck": 1.46, "style": "ice",
		"desc": "A crowned spire of ancient blue ice. Its cast reaches across the widest frozen lake.",
		"blank": Color("8FD8FF"), "grip": Color("E8F8FF"), "wrap": Color("2A7FD4"), "accent": Color("FFFFFF"),
	},
	"tidebreaker": {
		"name": "Tidebreaker", "tag": "Heavy", "price": 8400,
		"power": 1.82, "reel": 1.66, "cast": 1.56, "line": 1.62, "luck": 1.42, "style": "abyss",
		"desc": "A deep-sea beast of a rod with a reinforced spine. When it pulls, the tide listens.",
		"blank": Color("102A44"), "grip": Color("1E4A5A"), "wrap": Color("54E8FF"), "accent": Color("A0FFFF"),
	},
	"phoenix": {
		"name": "Phoenix Ash Rod", "tag": "Reborn", "price": 10000,
		"power": 1.88, "reel": 1.70, "cast": 1.60, "line": 1.60, "luck": 1.55, "style": "volcano",
		"desc": "Charred ashwood shot through with living flame. Every cast ends in a shower of golden sparks.",
		"blank": Color("4A1A10"), "grip": Color("8A3A1A"), "wrap": Color("FF8A2B"), "accent": Color("FFE066"),
	},
	"selenite": {
		"name": "Selenite Rod", "tag": "Moon Touched", "price": 12000,
		"power": 1.94, "reel": 1.74, "cast": 1.66, "line": 1.66, "luck": 1.65, "style": "crystal",
		"desc": "A moonstone shaft that drinks moonlight and gives it back as a soft silver aura.",
		"blank": Color("3A4A8A"), "grip": Color("6A7AC0"), "wrap": Color("E8F0FF"), "accent": Color("BFD8FF"),
	},
	"starforge": {
		"name": "Starforge Rod", "tag": "Celestial", "price": 14500,
		"power": 2.00, "reel": 1.80, "cast": 1.70, "line": 1.70, "luck": 1.72, "style": "phantom",
		"desc": "Hammered from a fallen star. Tiny constellations drift along the blank as you cast.",
		"blank": Color("141430"), "grip": Color("2A2455"), "wrap": Color("9B8CFF"), "accent": Color("7EF4E0"),
	},
	"crown": {
		"name": "Angler's Crown", "tag": "Royal", "price": 17500,
		"power": 2.08, "reel": 1.86, "cast": 1.74, "line": 1.78, "luck": 1.80, "style": "crystal",
		"desc": "Gilded bands and a jeweled pommel fit for a lake monarch. Every fish seems to bow to it.",
		"blank": Color("1A1A2A"), "grip": Color("4A3A1A"), "wrap": Color("FFD24A"), "accent": Color("FFF2B0"),
	},
	"voidwhisper": {
		"name": "Voidwhisper", "tag": "Abyssal", "price": 21500,
		"power": 2.18, "reel": 1.94, "cast": 1.80, "line": 1.86, "luck": 1.95, "style": "abyss",
		"desc": "A rod that seems to swallow the light around it. The void inside hums when legends are near.",
		"blank": Color("08080F"), "grip": Color("1A1026"), "wrap": Color("A05CFF"), "accent": Color("E0B8FF"),
	},
	"worldheart": {
		"name": "Worldheart Rod", "tag": "Mythic", "price": 28000,
		"power": 2.32, "reel": 2.05, "cast": 1.90, "line": 2.00, "luck": 2.15, "style": "phantom",
		"desc": "The lake's own heartbeat shaped into a rod. Myths rise for it; the impossible becomes routine.",
		"blank": Color("0A1424"), "grip": Color("1E2A4A"), "wrap": Color("7EF4E0"), "accent": Color("FFE08A"),
	},
}
