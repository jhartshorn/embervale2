extends RefCounted

# A stage can expose multiple physical answers or outcomes. Only the current
# stage's options respond. The chapter ledger stays independent of this record.
const QUESTS := {
	"missing_rung": {
		"title": "The Missing Rung",
		"outcomes": {"done": "Saltfen’s punt is lashed to the high-water rung again."},
		"steps": [
			{"site": "mirecross", "action": "Ask Nole Reedcutter about the Saltfen ferry.",
				"options": {"region_mirecross": {
					"prompt": "Offer to help with the Saltfen ferry", "speaker": "Nole Reedcutter",
					"message": "I tie the punt high so the current can't lift the tether. The flood took the upper rung. At Saltfen, look for the cleat with the white reed tied around it. See if the old iron socket will still take a pin."}}},
			{"site": "saltfen_causeway", "action": "Examine the white-reed mooring cleat at Saltfen Causeway.",
				"options": {"side_saltfen_socket": {
					"prompt": "Check the high-water cleat", "speaker": "The high-water cleat",
					"message": "The socket is empty. Fresh drag marks lead along the raised ground to a wicker rack. The flood left a new reed line lower on the post."}}},
			{"site": "saltfen_causeway", "action": "Look for a replacement pin in the wicker rack near the Saltfen cleat.",
				"options": {"side_saltfen_pin": {
					"prompt": "Take the spare iron pin", "speaker": "The reed rack",
					"message": "A square iron pin is tied into a bundle of dry ferryman's reeds. It fits the empty socket."}}},
			{"site": "saltfen_causeway", "action": "Fit the pin and raise the punt’s tether at the white-reed cleat.",
				"options": {"side_saltfen_socket": {
					"prompt": "Fit the pin and raise the tether", "speaker": "The high-water cleat",
					"message": "The pin drops into the socket. The wet rope holds it against the white reed, clear of the last flood line."}}},
			{"site": "mirecross", "action": "Tell Nole that the punt is secure.",
				"options": {"region_mirecross": {
					"prompt": "Tell Nole the punt is secure", "speaker": "Nole Reedcutter",
					"message": "Then I can leave the punt on this side overnight. I used to wake up at every splash and walk Saltfen in the dark. Tomorrow I'll have time to show the children how to use it."}}},
		],
	},
	"living_boundary": {
		"title": "A Living Boundary",
		"outcomes": {
			"public": "The old survey was corrected. A public cairn marks the safe walk through Larchglass.",
			"quiet": "The old survey was corrected. Briarstead’s foresters will keep the grove path quiet.",
		},
		"steps": [
			{"site": "briarstead", "action": "Ask Sella Ashhand about the disputed Larchglass survey.",
				"options": {"region_briarstead": {
					"prompt": "Offer to settle the grove boundary", "speaker": "Sella Ashhand",
					"message": "Someone saw three cuts in a larch and sent a saw crew. The old cutters always set copper below the cut. Visit the grove and look for the newest scar first. I’ve left two places for the corrected tally."}}},
			{"site": "larchglass_grove", "action": "Inspect the pale scar at the edge of Larchglass Grove.",
				"options": {"side_larch_scar": {
					"prompt": "Look for copper under the fresh cuts", "speaker": "The pale scar",
					"message": "The pale cuts are dry and have no pin. Three broad marks in the stone nearby point to the darker stand. The true cut should be dark with resin."}}},
			{"site": "larchglass_grove", "action": "Find the older resin seam and verify Sella’s copper witness.",
				"options": {"side_larch_witness": {
					"prompt": "Trace the resin seam to the copper pin", "speaker": "The copper witness",
					"message": "A green pin under dark resin confirms the boundary. Head south. The west cairn marks the public path. The covered tally to the east is for Sella’s crew."}}},
			{"site": "larchglass_grove", "action": "Head south from the copper pin. Record the boundary at the cairn to the west or the covered tally to the east.",
				"options": {
					"side_larch_public": {
						"prompt": "Mark the public walkers’ path", "speaker": "The public cairn", "result": "public",
						"message": "You set Sella’s tally upright. The resin mark will be easy to see from the path. Walkers can find the boundary themselves."},
					"side_larch_quiet": {
						"prompt": "Leave the tally for Briarstead’s foresters", "speaker": "The covered tally", "result": "quiet",
						"message": "The tally fits under the capstone. Sella’s crew can read the original mark without drawing more boots into the grove."},
				}},
		],
	},
	"wind_holds": {
		"title": "Wind Holds the Road",
		"outcomes": {"done": "Bellwether can signal a wagon shelter from across the plains."},
		"steps": [
			{"site": "windmere", "action": "Ask Jori Wheelwright why Bellwether is silent.",
				"options": {"region_windmere": {
					"prompt": "Offer to mend the Bellwether shelter bell", "speaker": "Jori Wheelwright",
					"message": "We put the bell’s old clapper on a ram when its strap broke. Emry keeps it at the Brackenfold fold. If you bring it to Bellwether, follow the shelter rope first. The crank hangs under an iron pennant."}}},
			{"site": "brackenfold", "action": "Collect the old bell clapper from Emry Fell in Brackenfold.",
				"options": {"region_brackenfold": {
					"prompt": "Ask Emry for the old clapper", "speaker": "Emry Fell",
					"message": "Here it is. The ram has a little tin bell now and complains just as loudly. The old one has a square pin. Lower the Bellwether cradle before you try to fit it."}}},
			{"site": "bellwether", "action": "Lower the shelter bell with the iron-pennant crank at Bellwether.",
				"options": {"side_bellwether_crank": {
					"prompt": "Crank the bell cradle down", "speaker": "The shelter crank",
					"message": "The cradle lowers to the foot of the shelter. There is a square hole in the lower bracket."}}},
			{"site": "bellwether", "action": "Fit the old clapper to the lowered bracket.",
				"options": {"side_bellwether_bracket": {
					"prompt": "Fit the clapper", "speaker": "The bell carriage",
					"message": "The clapper settles into the square bracket. Its pull rope runs to a short post beyond the shelter wall. Try it from there."}}},
			{"site": "bellwether", "action": "Test the shelter bell at the pull post on the other side of the shelter.",
				"options": {"side_bellwether_rope": {
					"prompt": "Pull the shelter bell twice", "speaker": "Bellwether", "sound": "bell",
					"message": "The cradle locks and the bell rings twice. Its note carries away across the grass toward Windmere."}}},
		],
	},
	"cold_shift": {
		"title": "The Cold Shift",
		"outcomes": {"done": "Glasswell’s firing schedule and Dunewatch’s caravan signals now agree."},
		"steps": [
			{"site": "glasswell", "action": "Ask Suri Glazier what the Broken Sundial tells the town.",
				"options": {"region_glasswell": {
					"prompt": "Offer to check the firing clock", "speaker": "Suri Glazier",
					"message": "The furnace is strongest when the cool wind comes over the morning dunes. The sundial's sockets face opposite horizons. Read the weathered arrows, line up the blade, and bring what it tells you to Hadi in Dunewatch."}}},
			{"site": "broken_sundial", "action": "Read both weathered arrows at the Broken Sundial.",
				"options": {"side_sundial_chart": {
					"prompt": "Compare the weathered arrows", "speaker": "The firing chart",
					"message": "The shorter arrow points to the evening furnaces in Glasswell. A deep arrow crosses it and points toward the morning dunes. The stone reads, “Let the blade drink the cold wind.”"}}},
			{"site": "broken_sundial", "action": "Set the sundial blade using the firing chart’s clue.",
				"options": {
					"side_sundial_morning": {
						"prompt": "Set the blade toward the morning dunes", "speaker": "The morning socket",
						"message": "The blade settles into a deep groove. At first light its shadow will cross the painted firing line. The caravan can leave before the sand heats."},
					"side_sundial_evening": {
						"prompt": "Set the blade toward the evening furnaces", "speaker": "The evening socket", "stay": true,
						"message": "The blade rocks in a shallow cut and falls back. The shorter arrow points home. The workshop note was about following the cold wind."},
				}},
			{"site": "dunewatch", "action": "Take the firing time to Hadi Bannerwarden at Dunewatch.",
				"options": {"region_dunewatch": {
					"prompt": "Give Hadi the dawn firing time", "speaker": "Hadi Bannerwarden",
					"message": "I can hang the copper banner before dawn. The teams with glass orders will leave together and reach the well before the air turns. Tell the next wagon you pass to listen for the early horn."}}},
		],
	},
	"knot_at_outlook": {
		"title": "A Knot at the Outlook",
		"outcomes": {"done": "Elen’s three-holed net weight is back at Reedharbor’s drying rack."},
		"steps": [
			{"site": "reedharbor", "action": "Ask Kest Netmender about the three-holed weight.",
				"options": {"region_reedharbor_mender": {
					"prompt": "Offer to look for Elen’s net weight", "speaker": "Kest Netmender",
					"message": "Elen took her nets out of the lake years ago. A weight went overboard below the outlook. She taught me her knot on the pier. A walker hauled a torn net up to the path after the storm. Look for the old drying hook where the walkers stop."}}},
			{"site": "stillmere_outlook", "action": "Follow the old drying hook at Stillmere Outlook.",
				"options": {"side_stillmere_hook": {
					"prompt": "Check the tangle on the drying hook", "speaker": "The old drying hook",
					"message": "A strip of net is draped over the hook. Three loops remain. The frayed edge points to the stones where the walkers spread out the torn net to dry."}}},
			{"site": "stillmere_outlook", "action": "Search the tangled net beyond the old drying hook.",
				"options": {"side_stillmere_weight": {
					"prompt": "Free the three-holed clay weight", "speaker": "The old drying net",
					"message": "A clay weight is caught between two stones. The cord follows three holes in a pattern you can still make out through the silt."}}},
			{"site": "reedharbor", "action": "Take the recovered weight to Kest in Reedharbor.",
				"options": {"region_reedharbor_mender": {
					"prompt": "Return Elen’s net weight", "speaker": "Kest Netmender",
					"message": "Her last loop tucks in from the other side. That's it. I've been trying to teach the children that knot from memory. I'll hang this at the rack where they can see her hands for themselves."}}},
		],
	},
	"high_road_voices": {
		"title": "Voices of the High Road",
		"outcomes": {"done": "Three names have been restored to the Highwater watch memorial."},
		"steps": [
			{"site": "highwater", "action": "Ask Ina Gaugekeeper about the unlettered watch memorial.",
				"options": {"region_highwater": {
					"prompt": "Offer to restore the watch memorial", "speaker": "Ina Gaugekeeper",
					"message": "The old memorial plaque split under ice. One of our apprentices sheltered survey books at the Headworks trail turnout. Find the old watch register there. I can mend the plaque if I know which names were on it."}}},
			{"site": "headworks", "action": "Find the watch register at the Headworks trail turnout, outside the entrance.",
				"options": {"side_headworks_register": {
					"prompt": "Take a rubbing of the watch register", "speaker": "The watch register",
					"message": "The three names are Tavi, Orsa, and Renn. In the margin: “Left the high gate open for the late flock.” INA is carved beside a child's picture of the road keeper."}}},
			{"site": "highwater", "action": "Return the names to Ina at Highwater.",
				"options": {"region_highwater": {
					"prompt": "Read the watch register to Ina", "speaker": "Ina Gaugekeeper",
					"message": "I was waiting for that flock. I drew the road keeper so they would know where I was. Here are the replacement strips. Put them into the blank stone, in the thumb-wide slot under the old nail."}}},
			{"site": "highwater", "action": "Fit the repaired name strips to the watch memorial at Highwater.",
				"options": {"side_highwater_memorial": {
					"prompt": "Restore the names to the memorial", "speaker": "The watch memorial",
					"message": "Tavi, Orsa, and Renn sit flush in the stone. On the other side the lettering still reads, “Look back before closing the gate.”"}}},
		],
	},
	"last_graft": {
		"title": "The Last Graft",
		"outcomes": {
			"west": "The abbey apple grows in the west bed. Travellers can pick it from the lane.",
			"east": "The abbey apple grows in the east bed, sheltered from the wind for next year’s grafts.",
		},
		"steps": [
			{"site": "thornapple", "action": "Take the Saltfen road from Wayfarer’s Rest. Look in the grafting basket at Thornapple Press.",
				"options": {"region_thornapple": {
					"prompt": "Take the last apple graft", "speaker": "A note in the basket",
					"message": "The old tree at Orra’s finally split. This graft took. Please plant it back at the cloister. The west bed feeds passers-by. The east bed keeps tender wood out of the wind. Take the first right on the road west."}}},
			{"site": "orra", "action": "Plant the graft at Orra’s Cloister. Choose the roadside bed on the west or the sheltered bed on the east.",
				"options": {
					"region_orra": {
						"prompt": "Plant for travellers in the west bed", "speaker": "The roadside bed", "result": "west",
						"message": "You tuck the roots into the compost. Even a child on the lane will be able to reach over the low wall for a windfall."},
					"region_orra_east": {
						"prompt": "Plant for grafts in the east bed", "speaker": "The sheltered bed", "result": "east",
						"message": "The wall holds the day’s warmth. A row of old grafting knives hangs above the bed, ready for the first spring cuttings."},
				}},
		],
	},
	"blue_channel": {
		"title": "A Channel of Blue",
		"outcomes": {"done": "Rainvault’s blue channel fills the hill trough again. Drovers can take the short road to Stillmere."},
		"steps": [
			{"site": "mosslight", "action": "Follow the forest road northwest from Mirecross. Look for a tile order at Mosslight Kilns.",
				"options": {"region_mosslight": {
					"prompt": "Pack the blue channel tiles", "speaker": "The kiln order",
					"message": "Six blue tiles, curved to carry water. A muddy thumb has underlined the last line. “No more cracked loads. Get Bren to fit a cradle at Hewn Pine.” Go southeast to the fork, then north across the forest road."}}},
			{"site": "hewn_pine", "action": "From Mosslight, head southeast to the fork, then north across the forest road. Ask Bren at Hewn Pine Camp to cut a cradle.",
				"options": {"region_hewn_pine": {
					"prompt": "Have Bren cut a cradle", "speaker": "Bren",
					"message": "I made the first one the width of the gap. Forgot the weight of the water. This time we’ll run the ends right over the piers. Take it north to Rainvault. The dry trough is on the right."}}},
			{"site": "rainvault", "action": "Fit the channel beside the dry trough on the east side of Rainvault Aqueduct.",
				"options": {"region_rainvault": {
					"prompt": "Fit the tiled channel", "speaker": "Rainvault Aqueduct",
					"message": "The first trickle tastes of clay. Then the spring runs clear and the trough begins to fill. Someone has scratched a line for the smallest lamb."}}},
		],
	},
	"glass_freight": {
		"title": "A Light for the Shoals",
		"outcomes": {"done": "Gullfire’s light marks the shoals. The glass caravan can unload below the headland again."},
		"steps": [
			{"site": "gullfire", "action": "East of Brine Head, take the lower coast road. Inspect the empty lens stand at Gullfire Beacon.",
				"options": {"region_gullfire": {
					"prompt": "Read the beacon keeper’s order", "speaker": "The beacon keeper’s order",
					"message": "“One sea-glass lens, paid in full.” The receipt is two months old. No lens, just a splinter of blue glass in the straw. Lale’s mark is on the seal. Follow the coast road east, then turn north for Sunspoke Court."}}},
			{"site": "sunspoke", "action": "Show the order to Lale at Sunspoke Court, north of the coast road.",
				"options": {"region_sunspoke": {
					"prompt": "Show Lale the receipt", "speaker": "Lale",
					"message": "Our glass came in this morning. Your lens is still at Prism Quarry, up the road north. We left it on the hoist when the rope slipped. Take this spare handle and mind the catch."}}},
			{"site": "prism_quarry", "action": "Use the spare handle on the winch at Prism Quarry, north of Sunspoke.",
				"options": {"region_prism_quarry": {
					"prompt": "Winch up the lens", "speaker": "The quarry hoist",
					"message": "The catch takes the weight. Inside a padded sling is a blue disc, thick as your wrist. The chips along its rim match the splinter at Gullfire. Take it back to the beacon on the lower coast road."}}},
			{"site": "gullfire", "action": "Return south past Sunspoke, then west to the lower road. Fit the lens at Gullfire Beacon.",
				"options": {"region_gullfire": {
					"prompt": "Fit the glass and light Gullfire", "speaker": "Gullfire Beacon", "sound": "bell",
					"message": "A bright edge appears along the shoal. Out beyond it a boat rings twice, then takes the deeper channel."}}},
		],
	},
	"first_frost": {
		"title": "Before the First Frost",
		"outcomes": {"done": "Edda has opened the old fold and hung the windbreak along the lambing pens."},
		"steps": [
			{"site": "star_ring", "action": "Follow the upper road west from Highwater. Look for the shepherds’ dial at the Star Ring.",
				"options": {"region_star_ring": {
					"prompt": "Set the crescent to the frost mark", "speaker": "The shepherds’ dial", "sound": "bell",
					"message": "The little stars settle into a crooked V. Someone has drawn the same V on the rim beside a lamb under a roof. A wool tag asks the next traveller west to warn Edda at Cloudfold."}}},
			{"site": "cloudfold", "action": "Go west along the high road and tell Edda at Cloudfold about the frost mark.",
				"options": {"region_cloudfold": {
					"prompt": "Give Edda the frost warning", "speaker": "Edda",
					"message": "Already? My father set those stones by the year he lost twelve lambs. Here, take this end of the cloth. We can get the little ones out of the wind before dark."}}},
		],
	},
}


static func valid(record: Variant) -> bool:
	if not record is Dictionary: return false
	for quest_id in record:
		if not QUESTS.has(quest_id): return false
		var progress = record[quest_id]
		if not progress is Dictionary: return false
		var index = progress.get("step")
		if not (index is int or index is float): return false
		var quest: Dictionary = QUESTS[quest_id]
		var terminal: int = quest.steps.size()
		if not is_finite(float(index)) or index < 1 or index > terminal: return false
		if index != int(index): return false
		var ending = progress.get("result", "")
		if not ending is String: return false
		if index == terminal:
			if not quest.outcomes.has(ending): return false
		elif not ending.is_empty():
			return false
	return true


static func step(record: Dictionary, quest_id: String) -> int:
	var progress: Dictionary = record.get(quest_id, {})
	return int(progress.get("step", 0))


static func restore(record: Dictionary) -> Dictionary:
	var restored := {}
	for quest_id: String in record:
		restored[quest_id] = {"step": step(record, quest_id), "result": result(record, quest_id)}
	return restored


static func result(record: Dictionary, quest_id: String) -> String:
	var progress: Dictionary = record.get(quest_id, {})
	return progress.get("result", "")


static func target(record: Dictionary, id: String) -> Dictionary:
	for quest_id: String in QUESTS:
		var quest: Dictionary = QUESTS[quest_id]
		var index := step(record, quest_id)
		if index >= quest.steps.size(): continue
		var stage: Dictionary = quest.steps[index]
		if stage.options.has(id):
			return {"id": id, "prompt": stage.options[id].prompt, "site": stage.site,
				"quest": quest_id}
	return {}


static func act(record: Dictionary, id: String) -> Dictionary:
	var contact := target(record, id)
	if contact.is_empty(): return {}
	var quest: Dictionary = QUESTS[contact.quest]
	var index := step(record, contact.quest)
	var option: Dictionary = quest.steps[index].options[id]
	var reply := {"speaker": option.speaker, "message": option.message, "changed": false,
		"complete": false, "sound": option.get("sound", "")}
	if option.get("stay", false): return reply
	index += 1
	var completed: bool = index == quest.steps.size()
	record[contact.quest] = {"step": index, "result": option.get("result", "done") if completed else ""}
	reply.changed = true
	reply.complete = completed
	return reply


# Leads can be mapped before a first visit. Looking at one never starts a
# story or writes to the save. Once accepted, the story moves to the journal.
static func leads(record: Dictionary) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for id in ["last_graft", "blue_channel", "glass_freight", "first_frost"]:
		if record.has(id): continue
		var start: Dictionary = QUESTS[id].steps.front()
		entries.append({"id": id, "title": QUESTS[id].title, "site": start.site, "action": start.action, "complete": false})
	return entries


static func journal(record: Dictionary) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for quest_id: String in QUESTS:
		var index := step(record, quest_id)
		if index == 0: continue
		var quest: Dictionary = QUESTS[quest_id]
		var completed: bool = index >= quest.steps.size()
		if completed:
			entries.append({"id": quest_id, "title": quest.title,
				"action": quest.outcomes[result(record, quest_id)], "site": "", "complete": true})
		else:
			var stage: Dictionary = quest.steps[index]
			entries.append({"id": quest_id, "title": quest.title,
				"action": stage.action, "site": stage.site, "complete": false})
	return entries
