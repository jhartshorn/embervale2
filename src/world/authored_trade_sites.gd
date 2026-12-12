extends RefCounted
## Keep the working yards in the same stream as the settlements. Their
## appearance comes entirely from the regional story ledger, even on Continue.
const Art := preload("res://src/world/authored_settlement_art.gd")
const Orchard := preload("res://src/world/authored_orchard.gd")
const Eastern := preload("res://src/world/authored_eastern_works.gd")
const Northern := preload("res://src/world/authored_northern_works.gd")
const Western := preload("res://src/world/authored_western_works.gd")
const Stories := preload("res://src/game/authored_side_quests.gd")

# Each entry gives the work that changes this place and what a visitor can
# learn on either side of it. The first reading leads back to the story start.
const SITES := {
	"thornapple": {
		"quest": "last_graft", "step": 1, "art": Orchard,
		"prompt": "Check the press", "speaker": "Thornapple Press",
		"before": "The last of the abbey apples are in the press.",
		"after": "The empty basket still smells of cider. Four generations of grafters have cut their initials into the handle.",
	},
	"orra": {
		"quest": "last_graft", "step": 2, "art": Orchard,
		"prompt": "Inspect the planting bed", "speaker": "Orra’s Cloister",
		"before": "An apple tree once stood here. The brass label reads “Cuttings taken to Thornapple Press.” Head south, then east on the inn road.",
		"after": "A little apple tree is settling into the old garden.",
	},
	"mosslight": {
		"quest": "blue_channel", "step": 1, "art": Western,
		"prompt": "Inspect the firing rack", "speaker": "The firing rack",
		"before": "The glaze is nearly set.",
		"after": "The order book goes back a century. Every winter someone writes a new number after the words “frost damage”.",
	},
	"hewn_pine": {
		"quest": "blue_channel", "step": 2, "art": Western,
		"prompt": "Talk to Bren", "speaker": "Bren",
		"before": "The north trough has run dry again. I’m waiting on blue tiles from Mosslight Kilns. Cross the forest road to the south and take the cart track to its end, then turn northwest.",
		"after": "See the curve in the offcuts? Same shape as the old trough. My father bent the first cradle round a beer barrel.",
	},
	"rainvault": {
		"quest": "blue_channel", "step": 3, "art": Western,
		"prompt": "Inspect the trough", "speaker": "Rainvault Aqueduct",
		"before": "A tile in the broken channel bears the stamp of Mosslight Kilns. Take the cart road south past Hewn Pine Camp. At the end turn northwest.",
		"after": "Clear water spills over the new tiles. The stone lip is worn smooth in two places, one at each end of the trough.",
	},
	"gullfire": {
		"quest": "glass_freight", "step": 4, "art": Eastern,
		"prompt": "Inspect the lens stand", "speaker": "Gullfire Beacon",
		"before": "The stand is empty. The order bears the seal of Sunspoke Court, on the inland branch east of here.",
		"after": "The tower light picks out the shoals. Along the base someone has begun a new tally of boats safely past.",
	},
	"sunspoke": {
		"quest": "glass_freight", "step": 2, "art": Eastern,
		"prompt": "Talk to Lale", "speaker": "Lale",
		"before": "We’ve stopped unloading on the beach. Nobody can see the shoals. Take the road south, then west to Gullfire Beacon. There should be a receipt at the foot of the tower.",
		"after": "We pack the glass in fleece from Cloudfold. The shepherds get their wool back full of sand. I send a comb in every sack.",
	},
	"prism_quarry": {
		"quest": "glass_freight", "step": 3, "art": Eastern,
		"prompt": "Check the quarry winch", "speaker": "The quarry winch",
		"before": "The handle is missing. A ticket on the drum reads “Held for Gullfire Beacon. Enquire at Sunspoke Court to the south.”",
		"after": "The winch is clear. There’s a tiny green rainbow on the rock where the glass rested.",
	},
	"star_ring": {
		"quest": "first_frost", "step": 1, "art": Northern,
		"prompt": "Check the Cloudfold forecast", "speaker": "The shepherds’ dial",
		"before": "The crescent lies on its side.",
		"after": "A shepherd has cut a notch for each winter. There are deeper cuts where the first frost caught the flock up on the hill.",
	},
	"cloudfold": {
		"quest": "first_frost", "step": 2, "art": Northern,
		"prompt": "Talk to Edda", "speaker": "Edda",
		"before": "The lambs still have their summer coats. If you’re heading east towards Highwater, will you look at the frost mark in the Star Ring?",
		"after": "They’d rather nibble the wool than shelter behind it. At least they’re warm.",
	},
}


static func progress(id: String, record: Dictionary) -> int:
	return Stories.step(record, SITES[id].quest)


static func build(id: String, art: Art, motion: float, record: Dictionary,
		contacts: Array[Dictionary], replies: Dictionary) -> void:
	var spec: Dictionary = SITES[id]
	var done := progress(id, record) >= int(spec.step)
	var at: Vector3 = spec.art.build(id, art, done, motion)
	var reading: String = spec.after if done else spec.before
	if id == "orra":
		if done:
			var result := Stories.result(record, spec.quest)
			Orchard.plant(art, result)
			reading = Stories.QUESTS[spec.quest].outcomes[result]
		_contact("orra_east", Orchard.EAST, spec, reading, art, record, contacts, replies)
	# On a return visit during the errand the next job may be elsewhere.
	var step := progress(id, record)
	var steps: Array = Stories.QUESTS[spec.quest].steps
	if step > 0 and step < steps.size() and steps[step].site != id:
		reading = steps[step].action
	_contact(id, at, spec, reading, art, record, contacts, replies)


static func _contact(id: String, at: Vector3, spec: Dictionary, reading: String, art: Art,
		record: Dictionary, contacts: Array[Dictionary], replies: Dictionary) -> void:
	var key := "region_" + id
	contacts.append({"id": key, "prompt": spec.prompt, "position": at + Vector3.UP * 0.12})
	replies[key] = {"speaker": spec.speaker, "message": reading}
	if not Stories.target(record, key).is_empty():
		var offset := Vector3(0, 0, 0.87) if absf(at.x) > absf(at.z) else Vector3(0.87, 0, 0)
		var pole := at + offset + at.direction_to(Vector3.ZERO) * 0.44
		art.pennant(pole, Color("513320"), Color("ffab15"), 1.72)
		art.box(pole + Vector3(0.47, 1.42, 0), Vector3(0.24, 0.24, 0.07), Color("734024"), Basis(Vector3.BACK, PI / 4.0))
