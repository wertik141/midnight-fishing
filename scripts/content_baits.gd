class_name ContentBaits
extends RefCounted
## Additional baits merged into GameData.BAITS. Each bait biases the catch roll toward specific fish.
## Fields: name, short, price, infinite, color, glyph, desc, tip, plus optional "wait" (bite wait modifier in seconds)
## and "size" (size/luck nudge multiplier).

const BAIT_ORDER := [
	"leech", "cheese", "cricket", "shrimp", "fly", "beetle", "bloodworm", "crab", "squid",
	"feather", "pearl", "coral", "ember", "iceworm", "star", "void",
]

const BAITS := {
	"leech": {
		"name": "Blood Leech", "short": "Leech", "price": 9, "infinite": false,
		"color": Color("9A3348"), "glyph": "worm",
		"desc": "A fat crimson leech that thrashes on the hook. Eels, catfish and bottom dwellers adore it.",
		"tip": "Best for eels, catfish and other bottom feeders.",
	},
	"cheese": {
		"name": "Aged Cheese", "short": "Cheese", "price": 8, "infinite": false,
		"color": Color("F2D675"), "glyph": "dough",
		"desc": "A pungent cube of cave-aged cheese. Carp, bream and bold scavengers follow the smell.",
		"tip": "Great for carp, bream and cave scavengers.",
	},
	"cricket": {
		"name": "Night Cricket", "short": "Cricket", "price": 10, "infinite": false,
		"color": Color("9BCB5A"), "glyph": "beetle",
		"desc": "A chirping surface bait that drives panfish and trout into a feeding frenzy.",
		"tip": "Excellent for perch, trout and surface feeders.",
	},
	"shrimp": {
		"name": "Bay Shrimp", "short": "Shrimp", "price": 14, "infinite": false,
		"color": Color("FFA07A"), "glyph": "shrimp",
		"desc": "A translucent pink shrimp that twitches delicately. Saltwater and fjord fish cannot resist.",
		"tip": "Ideal for fjord, lighthouse and reef species.",
	},
	"fly": {
		"name": "Royal Fly", "short": "Fly", "price": 16, "infinite": false,
		"color": Color("E05A8A"), "glyph": "fly",
		"desc": "A hand-tied feather fly that skims the surface like a living insect.",
		"tip": "Trout, salmon and char rise for it.",
	},
	"beetle": {
		"name": "Amber Beetle", "short": "Beetle", "price": 20, "infinite": false,
		"color": Color("E0A020"), "glyph": "beetle",
		"desc": "A glossy amber-shelled beetle. Predatory fish strike it without hesitation.",
		"tip": "Good for bass-like hunters, pike and snappers.",
	},
	"bloodworm": {
		"name": "Bloodworm Cluster", "short": "Bloodworm", "price": 26, "infinite": false,
		"color": Color("D83A3A"), "glyph": "worm",
		"desc": "A writhing knot of red larvae. Their scent clouds spread far in cold water.",
		"tip": "Cold-water favourite: trout, char, smelt and sturgeon.",
	},
	"crab": {
		"name": "Soft Crab", "short": "Crab", "price": 32, "infinite": false,
		"color": Color("F08A5A"), "glyph": "crab",
		"desc": "A freshly moulted soft-shell crab. Big coastal hunters treat it as a feast.",
		"tip": "Lures groupers, cod and other heavy saltwater fish.",
	},
	"squid": {
		"name": "Glow Squid", "short": "Squid", "price": 38, "infinite": false,
		"color": Color("7AD8FF"), "glyph": "squid",
		"desc": "A pale squid that glows faintly blue whenever it is moved. Deep fish track its light.",
		"tip": "Top bait for abyssal and deep-cave species.",
	},
	"feather": {
		"name": "Storm Feather", "short": "Feather", "price": 44, "infinite": false,
		"color": Color("8FA8FF"), "glyph": "fly",
		"desc": "A crackling electric-blue plume from a storm petrel. It draws fast, aggressive hunters.",
		"tip": "Fast-striking predators in fjords and lakes.",
	},
	"pearl": {
		"name": "Moon Pearl", "short": "Pearl", "price": 55, "infinite": false,
		"color": Color("E8F0FF"), "glyph": "dough",
		"desc": "A cold silver pearl that glows softly under moonlight. Rare nocturnal fish are drawn to it.",
		"tip": "Boosts rare and epic catches on calm nights.",
	},
	"coral": {
		"name": "Coral Nectar", "short": "Coral", "price": 62, "infinite": false,
		"color": Color("FF7A9A"), "glyph": "glowbug",
		"desc": "Sweet glowing nectar gathered from living reef coral. Colourful and luminous fish love it.",
		"tip": "Favoured by koi, bright reef fish and glow dwellers.",
	},
	"ember": {
		"name": "Ember Grub", "short": "Ember", "price": 74, "infinite": false,
		"color": Color("FF7A2A"), "glyph": "worm",
		"desc": "A hot little grub that smoulders like a coal. Volcanic and storm fish rise for the warmth.",
		"tip": "Attracts aggressive ember and storm species.",
	},
	"iceworm": {
		"name": "Frost Worm", "short": "Iceworm", "price": 86, "infinite": false,
		"color": Color("A8E8FF"), "glyph": "worm",
		"desc": "A crystalline worm that never melts. Frozen-lake giants consider it a delicacy.",
		"tip": "Best bait on the Frozen Lake and in icy caves.",
	},
	"star": {
		"name": "Stardust Bait", "short": "Stardust", "price": 110, "infinite": false,
		"color": Color("FFE08A"), "glyph": "glowbug",
		"desc": "A pinch of glittering stardust pressed into a glowing paste. Legends stir when it touches water.",
		"tip": "The best all-round bait for legendary and mythic fish.",
	},
	"void": {
		"name": "Abyss Spawn", "short": "Void", "price": 150, "infinite": false,
		"color": Color("B07CFF"), "glyph": "squid",
		"desc": "Something pale and impossible that pulses with dark light. Only the deepest nightmares answer.",
		"tip": "The only bait that reliably draws mythic abyss creatures.",
	},
}
