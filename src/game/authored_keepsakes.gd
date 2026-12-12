extends RefCounted
## Little public works still tended by strangers. The flags are physical
## landmarks, independent of the survey, quest compass and story checklist.

const SITES := {
	"pinwheel": {
		"point": Vector2(18, -7), "verge": Vector2(16, -1),
		"title": "The flour wind", "prompt": "Free the little mill",
		"note": "A child’s windmill beside the inn. Flour stiffened the bearing. A little oil sets the sails turning and a wooden spoon starts tapping the porridge pot.",
	},
	"apiary": {
		"point": Vector2(111, 36), "verge": Vector2(106, 43),
		"title": "A wedding by the Alder", "prompt": "Hang the wedding ribbon",
		"note": "The hives wear ribbons for every household wedding. Someone has left a strip of blue silk for the smallest colony. It gets a bow, too.",
	},
	"chimes": {
		"point": Vector2(321, -168), "verge": Vector2(325, -162),
		"title": "The pass choir", "prompt": "Untie the copper chimes",
		"note": "Seven copper pipes, each engraved with a mule’s name. The shortest is Buttercup. Her clear high note carries furthest down the pass.",
	},
	"mirror": {
		"point": Vector2(507, -33), "verge": Vector2(505, -29),
		"title": "A second sky", "prompt": "Polish the basin mirror",
		"note": "Rubbing the soot off the old Fane glass reveals an evening sky. A flock passes overhead in the silver. The air above me is empty.",
	},
	"sail": {
		"point": Vector2(770, 136), "verge": Vector2(766, 138),
		"title": "Safe on dry land", "prompt": "Hoist the patched sail",
		"note": "The Tidewatch children practise knots in a boat that will never put to sea. Under the seat a logbook records nine voyages and an encounter with a very large duck.",
	},
	"lamps": {
		"point": Vector2(-818, 279), "verge": Vector2(-822, 288),
		"title": "Borrowed stars", "prompt": "Open the fen lanterns",
		"note": "I lift the shutters. Tiny green lights glow through the reeds. The lanterns have no wicks, just moss and a few drops of marsh water.",
	},
	"loft": {
		"point": Vector2(-1886, -993), "verge": Vector2(-1877, -990),
		"title": "The forest post", "prompt": "Open the pigeon loft",
		"note": "A pigeon slips out with a scrap of paper around one leg. The message on the duplicate slip reads ‘Still cross with you. Come to supper.’",
	},
	"loom": {
		"point": Vector2(-1420, -1485), "verge": Vector2(-1428, -1494),
		"title": "A hill in wool", "prompt": "Weave the last stripe",
		"note": "One row for each day of the lambing season. Grey for rain, cream for cloud, gold for sun. The finished cloth has a golden hem a handspan deep.",
	},
	"kite": {
		"point": Vector2(-1219, -2623), "verge": Vector2(-1216, -2611),
		"title": "The red kestrel", "prompt": "Let out the kite string",
		"note": "A patchwork bird climbs above the Windward grass. Below it a tally is carved into the reel. Thirty-seven patches, five strings and the same two willow spars.",
	},
	"wheel": {
		"point": Vector2(288, -1202), "verge": Vector2(288, -1196),
		"title": "A fair turn", "prompt": "Release the paddle wheel",
		"note": "A model of the Stillmere works, small enough for a child to reach. Each scoop tips a bead into a different cup. Even the cracked cup gets its share.",
	},
	"orrery": {
		"point": Vector2(2668, -1765), "verge": Vector2(2661, -1775),
		"title": "The glass heavens", "prompt": "Wind the glass orrery",
		"note": "Sand has scoured the little planets almost white. Inside the largest, a glassworker has trapped a single grain of bright red sand. It rises like a sun with every turn.",
	},
	"harp": {
		"point": Vector2(857, -2670), "verge": Vector2(851, -2670),
		"title": "Snow harp", "prompt": "Tighten the harp strings",
		"note": "The watch stretched old lift cables across this frame. On a clear day the wind plays a low chord. Before a snowfall the highest wire sings alone.",
	},
}


static func valid(record: Variant) -> bool:
	if not record is Dictionary: return false
	for key in record:
		if not SITES.has(key) or not record[key] is bool or not record[key]: return false
	return true
