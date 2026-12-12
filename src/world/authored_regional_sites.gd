extends Node3D

const Works := preload("res://src/world/authored_trade_sites.gd")
const Waystations := preload("res://src/world/authored_waystation_yards.gd")
const Yards := preload("res://src/world/authored_village_yards.gd")
const Art := preload("res://src/world/authored_settlement_art.gd")
const CoastalPlan := preload("res://src/world/coastal_plan.gd")
const Evidence := preload("res://src/world/evidence_props.gd")
const LOAD_RADIUS := 112.0
const RELEASE_RADIUS := 156.0
const SAMPLE_SPACING := float(CoastalPlan.TERRAIN_SAMPLE_SPACING)
const SITE_PREFIX := "region_"
const CLOTH := Color("bd744f")
const POLES := Color("524638")

# Footprints are measured offsets from the shared atlas landmarks. Residents
# stand on the courtyard edges where arriving players can see and approach.
const TOWNS := {
	"mirecross": {
		"palette": [Color("65705b"), Color("49483a"), Color("384f44"), Color("998561")],
		"houses": [[Vector2(12, -10), Vector3(7, 2.8, 5), "stilt", -0.12],
			[Vector2(7, 16), Vector3(5, 2.5, 6), "stilt", -0.34],
			[Vector2(-17, -3), Vector3(6, 2.5, 4), "stilt", 0.88]],
		"residents": [["mirecross", Vector2(3.2, 1.4), "Nole Reedcutter", "Rogue_Hooded",
			"Those scratches mark seasons, not inches. The ferry rope used to run through that high notch. After the last flood, I started leaving spare reeds on the causeway so travelers can find the hard ground."]],
	},
	"briarstead": {
		"palette": [Color("72533d"), Color("443e31"), Color("38574b"), Color("b18c60")],
		"houses": [[Vector2(-2, -17), Vector3(7, 3.5, 6), "gable", 0.26],
			[Vector2(11, -9), Vector3(7, 3.3, 5), "gable", -0.11],
			[Vector2(18, -3), Vector3(5, 2.7, 4.5), "gable", 1.32]],
		"residents": [["briarstead", Vector2(2.6, -2.3), "Sella Ashhand", "Ranger",
			"I cut fallen larch and leave the living trunks marked. At Larchglass you can see which trees weathered the same flood. The clear resin collects along the waterline."]],
	},
	"brackenfold": {
		"palette": [Color("cfad76"), Color("88775b"), Color("827d69"), Color("727454")],
		"houses": [[Vector2(8, 15), Vector3(7, 2.9, 6), "slate", -0.26],
			[Vector2(2, -18), Vector3(6, 2.6, 5), "slate", 0.33],
			[Vector2(10, -10), Vector3(6, 2.7, 5), "gable", -0.20]],
		"residents": [["brackenfold", Vector2(-1.6, 3.2), "Emry Fell", "Barbarian",
			"Each terrace feeds a different flock. When one slope goes dry, we open the stone gaps and move the sheep uphill. You can follow those walls into the windbreak."]],
	},
	"windmere": {
		"palette": [Color("ded1a6"), Color("947b58"), Color("9b6148"), Color("786348")],
		"houses": [[Vector2(-6, 16), Vector3(8, 3.9, 7), "barn", 0.15],
			[Vector2(10, 11), Vector3(7, 3.1, 6), "barn", -0.26],
			[Vector2(18, 9), Vector3(5, 2.4, 5), "gable", 1.32]],
		"residents": [["windmere", Vector2(-3.4, 1.4), "Jori Wheelwright", "Rogue",
			"Visitors think the vanes tell us how fast the mill is turning. They tell us how to face our wagons when the plains wind picks up. The road to Bellwether is the only one I can drive into a headwind."],
			["windmere_cooper", Vector2(3.2, 2.6), "Bess the Cooper", "Barbarian",
				"Reedharbor orders its casks in pairs. One for grain, one for sand. The sand stops the ferry rocking while the sacks are unloaded."]],
	},
	"glasswell": {
		"palette": [Color("cf9161"), Color("a96c45"), Color("6c8985"), Color("487b7d")],
		"houses": [[Vector2(-17, 0), Vector3(8, 3.0, 6), "adobe", 0.18],
			[Vector2(-12, -8), Vector3(6, 2.7, 5), "adobe", -0.08],
			[Vector2(6, -19), Vector3(7, 3.0, 6), "adobe", 0.04]],
		"residents": [["glasswell", Vector2(2.8, 2.4), "Suri Glazier", "Mage",
			"Our glass comes from the sands east of the well. Folklore says the broken sundial once aligned the furnaces to the evening wind, when the heat was safest to work."],
			["glasswell_keeper", Vector2(6.7, 0.5), "Ila Wellkeeper", "Rogue_Hooded",
				"Drink while the shade is on the wall. The tall copper spout draws the clean water, and the low stone bowl stays full for the pack animals."]],
	},
	"dunewatch": {
		"palette": [Color("b7774d"), Color("d3a376"), Color("9b654c"), Color("61443b")],
		"houses": [[Vector2(-18, -6), Vector3(7, 3.1, 5), "adobe", 0.08],
			[Vector2(10, 11), Vector3(5, 2.7, 5), "adobe", -0.08]],
		"residents": [["dunewatch", Vector2(2.8, 3.0), "Hadi Bannerwarden", "Knight",
			"A copper pennant means the salt road is open. If I hang the red one, we tether the caravans here and let the drift pass. Sand finds the gaps in a wagon wheel faster than in any wall."]],
	},
	"reedharbor": {
		"palette": [Color("b4aca0"), Color("526365"), Color("4a6474"), Color("8ba3ab")],
		"houses": [[Vector2(-13, -10), Vector3(7, 2.8, 5), "stilt", -0.09],
			[Vector2(-10, 15), Vector3(6, 3.0, 5), "slate", 0.20],
			[Vector2(14, -15), Vector3(6, 2.7, 5), "stilt", 1.22]],
		"residents": [["reedharbor", Vector2(-2.2, 2.8), "Meva Sounder", "Ranger",
			"I measure the lake from the end of the pier. When the white post vanishes, the road around the headwater bank will still carry you to Highwater."],
			["reedharbor_mender", Vector2(3.2, 2.5), "Kest Netmender", "Rogue",
				"The deep nets are drying now. If the water gives up a clay weight with three holes, leave it by the rack. I know whose knot went through it."]],
	},
	"highwater": {
		"palette": [Color("919597"), Color("545e65"), Color("4f5c69"), Color("a5795b")],
		"houses": [[Vector2(-13, -9), Vector3(7, 3.5, 6), "slate", -0.22],
			[Vector2(-1, -18), Vector3(7, 3.5, 6), "slate", -0.10],
			[Vector2(5, 18), Vector3(5, 3.0, 5), "slate", 0.25]],
		"residents": [["highwater", Vector2(-2.8, 2.0), "Ina Gaugekeeper", "Knight",
			"Follow the upper road to the Headworks. It curves behind the shoulder so wagons can make the climb. If you see the copper race above you, keep to its uphill side."]],
	},
}

const DISCOVERIES := {
	"saltfen_causeway": ["Read the river gauge", "Saltfen flood marks",
		"First cut: keep to the causeway. Second cut: fetch the punt. Third cut: ring the Mirecross bell and get the animals to high ground."],
	"larchglass_grove": ["Inspect the resin marker", "Larchglass survey marker",
		"Five marked larches hold a seam of pale resin. The small copper pins follow the old flood line between their trunks."],
	"bellwether": ["Read the waystation plaque", "Bellwether waystation",
		"To travelers on the plains: ring twice if you can see the sails at Windmere. If you can only hear the mill, wait on the lee side of this post."],
	"broken_sundial": ["Read the sundial inscription", "Broken Sundial inscription",
		"A clay arrow is scratched toward Glasswell. Someone has drawn a second arrow over it, longer than the first, toward the cold morning dunes."],
	"stillmere_outlook": ["Read the lake survey", "Stillmere outlook survey",
		"The lake marks don't add up. Water rises at both shores at once. There is reason to check whether the intake beneath the Headworks is pulling from somewhere besides the lake."],
}

const LANDMARK_FLORA := {
	"mirecross": ["Tree_Bare_1_C_Color1.gltf", [Vector2(-23, -13), Vector2(-19, 13), Vector2(17, 26),
		Vector2(26, 13), Vector2(24, -23), Vector2(31, -15), Vector2(-29, 22), Vector2(-38, 6)]],
	"briarstead": ["Tree_4_A_Color1.gltf", [Vector2(-32, -31), Vector2(-29, -7), Vector2(-21, -22),
		Vector2(-21, 21), Vector2(-32, 29), Vector2(-40, 12), Vector2(-45, -41), Vector2(23, -25),
		Vector2(26, -5), Vector2(32, 9), Vector2(34, 24), Vector2(39, -33), Vector2(46, -11),
		Vector2(48, 36), Vector2(11, 26), Vector2(-8, 31), Vector2(-18, -38), Vector2(4, -45)]],
	"brackenfold": ["Tree_1_C_Color1.gltf", [Vector2(-26, -25), Vector2(-17, 19), Vector2(-22, 27),
		Vector2(26, -15), Vector2(32, 13), Vector2(9, -32), Vector2(14, 33)]],
	"windmere": ["Grass_2_A_Color1.gltf", [Vector2(-17, 22), Vector2(-23, 16), Vector2(-17, -13),
		Vector2(22, -24), Vector2(28, -7), Vector2(18, 19), Vector2(31, 24), Vector2(-26, -17)]],
	"reedharbor": ["Tree_1_C_Color1.gltf", [Vector2(-23, 12), Vector2(-12, 10), Vector2(-13, -20),
		Vector2(19, -15), Vector2(23, 8), Vector2(20, 27), Vector2(-13, 27)]],
	"highwater": ["Tree_4_A_Color1.gltf", [Vector2(-22, 11), Vector2(-31, -13), Vector2(-22, -26),
		Vector2(17, -19), Vector2(23, -26), Vector2(21, 20)]],
	"larchglass_grove": ["Tree_4_A_Color1.gltf", [Vector2(-12, -8), Vector2(-17, -12), Vector2(-20, -4),
		Vector2(-14, 15), Vector2(-23, 15), Vector2(14, 7), Vector2(19, 12), Vector2(23, 9),
		Vector2(13, -13), Vector2(19, -19), Vector2(24, -14), Vector2(-22, -23)]],
}

var geography: RefCounted
var motion := 1.0
# Reuse the same four-metre terrain corners across paths, plants and porches.
# Stored in atlas coordinates, so a floating origin shift changes nothing.
var _corners: Dictionary[Vector2, float] = {}
var _catalogue := {}
var _active := {}
var _replies := {}
var _stories := {}


func _ready() -> void:
	for landmark: Dictionary in geography.landmarks():
		var id: String = landmark.id
		if Works.SITES.has(id):
			_catalogue[id] = landmark
		elif TOWNS.has(id) or DISCOVERIES.has(id):
			_catalogue[id] = landmark
			_index_contact_replies(id)


func set_stories(record: Dictionary) -> void:
	_stories = record
	for id: String in _active.keys():
		if not Works.SITES.has(id) or _active[id].progress == Works.progress(id, record): continue
		_release(id)
		_mount(_catalogue[id])


func _release(id: String) -> void:
	var site: Node3D = _active[id].node
	remove_child(site)
	site.queue_free()
	_active.erase(id)


func update_nearby(point: Vector2, immediate: bool = false) -> void:
	for id: String in _active.keys():
		var centre: Vector2 = _catalogue[id].point
		if centre.distance_squared_to(point) > RELEASE_RADIUS * RELEASE_RADIUS:
			_release(id)
	# Assemble a single site early on an ordinary approach. A checkpoint
	# landing can restore all nearby sites before the player starts moving.
	for id: String in _catalogue:
		if _active.has(id): continue
		var centre: Vector2 = _catalogue[id].point
		if centre.distance_squared_to(point) > LOAD_RADIUS * LOAD_RADIUS: continue
		_mount(_catalogue[id])
		if not immediate: break


func targets() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for entry: Dictionary in _active.values():
		for contact: Dictionary in entry.contacts:
			result.append(_global_target(entry.node, contact))
	return result


func target(id: String) -> Dictionary:
	for entry: Dictionary in _active.values():
		for contact: Dictionary in entry.contacts:
			if contact.id == id: return _global_target(entry.node, contact)
	return {}


func residents(town: String) -> Dictionary:
	var result := {}
	if _active.has(town):
		for contact: Dictionary in _active[town].contacts:
			if contact.has("actor"): result[contact.id] = contact.actor
	return result


func act(id: String) -> Dictionary:
	var reply: Dictionary = _replies.get(id, {})
	for entry: Dictionary in _active.values():
		for contact: Dictionary in entry.contacts:
			if contact.id == id and contact.has("actor") and contact.actor.has_meta("line"):
				return {"speaker": reply.speaker, "message": contact.actor.get_meta("line")}
	return reply


func _global_target(site: Node3D, contact: Dictionary) -> Dictionary:
	var point: Vector3 = contact.actor.global_position + Vector3.UP * 0.10 if contact.has("actor") else site.to_global(contact.position)
	return {"id": contact.id, "prompt": contact.prompt, "position": point}


func _index_contact_replies(id: String) -> void:
	if TOWNS.has(id):
		for resident: Array in TOWNS[id].residents:
			_replies[SITE_PREFIX + resident[0]] = {"speaker": resident[2], "message": resident[4]}
	else:
		var lore: Array = DISCOVERIES[id]
		_replies[SITE_PREFIX + id] = {"speaker": lore[1], "message": lore[2]}


func _mount(landmark: Dictionary) -> void:
	_corners.clear()
	var id: String = landmark.id
	var centre: Vector2 = landmark.point
	var site := Node3D.new()
	site.name = id.capitalize().replace(" ", "")
	site.position = _ground(centre)
	var art := Art.new(site)
	var contacts: Array[Dictionary] = []
	var progress := 0
	if Works.SITES.has(id):
		progress = Works.progress(id, _stories)
		Works.build(id, art, motion, _stories, contacts, _replies)
		if id == "hewn_pine": Waystations.bend_shop(art)
		if id == "sunspoke": Waystations.sunshade(art)
		if id in ["hewn_pine", "sunspoke"]:
			Yards.Paths.build(id, art, func(offset: Vector2): return _local_ground(site, centre, offset))
	elif TOWNS.has(id):
		_build_town(id, centre, site, art, contacts)
	else:
		_build_discovery(id, centre, site, art, contacts)
	_plant_clumps(id, centre, site, art)
	art.finish()
	_active[id] = {"node": site, "contacts": contacts, "progress": progress}
	add_child(site)


func _build_town(id: String, centre: Vector2, site: Node3D, art: Art, contacts: Array[Dictionary]) -> void:
	var town: Dictionary = TOWNS[id]
	var palette: Array = town.palette
	for house: Array in town.houses:
		art.house(_local_ground(site, centre, house[0]), house[1], house[2], palette, house[3])
	for resident: Array in town.residents:
		var at := _local_ground(site, centre, resident[1])
		var actor := Art.resident(site, at, resident[2], resident[3], 0.18)
		contacts.append({"id": SITE_PREFIX + resident[0], "prompt": "Talk to " + resident[2],
			"actor": actor})
	art.pennant(_local_ground(site, centre, Vector2(-3.7, -2.8)), palette[1], palette[3])
	_build_signature(id, centre, site, art, palette)
	var yards := Yards.new(art, func(offset: Vector2): return _local_ground(site, centre, offset))
	yards.courtyard(id, motion)


func _build_signature(id: String, centre: Vector2, site: Node3D, art: Art, palette: Array) -> void:
	match id:
		"mirecross":
			var dock := _local_ground(site, centre, Vector2(-7, 12))
			art.porch(dock + Vector3.UP * 0.39, Vector2(2.6, 7.0), 0.0, palette[1], palette[3])
			for x in [-1.22, 1.22]:
				art.box(dock + Vector3(x, 0.58, 0), Vector3(0.13, 0.15, 6.9), palette[1])
				for z in [-3.15, -1.05, 1.05, 3.15]:
					art.box(dock + Vector3(x, 0.26, z), Vector3(0.16, 0.88, 0.16), palette[1])
			art.prop(dock + Vector3(0.55, 0.42, 2.47), "Barrel.gltf", -0.6, 0.64)
			_reeds(centre, site, art, [Vector2(15, 17), Vector2(17, 12), Vector2(-13, 13), Vector2(-9, 16),
				Vector2(-18, 7), Vector2(18, -10), Vector2(11, -18), Vector2(-19, -15)], "Mire Rushes")
		"briarstead":
			var saw := _local_ground(site, centre, Vector2(-10, 8))
			art.porch(saw + Vector3.UP * 0.23, Vector2(5.2, 3.1), 0.0, palette[1], palette[3])
			for p in [Vector3(-2, 1.16, -1), Vector3(2, 1.16, -1), Vector3(-2, 1.16, 1), Vector3(2, 1.16, 1)]:
				art.box(saw + p, Vector3(0.18, 2.30, 0.18), palette[1])
			art.pitch_roof(saw + Vector3.UP * 2.26, 5.3, 3.2, 1.2, palette[2])
			for layer in [0.26, 0.54, 0.82]:
				for z in [-0.60, -0.27, 0.06, 0.39]:
					art.box(saw + Vector3(0, layer, z), Vector3(3.83, 0.23, 0.24), palette[3])
			art.prop(saw + Vector3(2.5, 0.5, 0.5), "Crate_Wooden.gltf", -0.18, 0.72)
		"brackenfold":
			var hedge := _local_ground(site, centre, Vector2(10, -14))
			for n in 9:
				var p := hedge + Vector3((n - 4.0) * 0.65, 0.30, sin(n * 0.32))
				art.box(p, Vector3(0.58, 0.61, 0.58), palette[1], Basis(Vector3.UP, n * 0.12))
				art.box(p + Vector3.UP * 0.38, Vector3(0.61, 0.22, 0.61), palette[0], Basis(Vector3.UP, n * 0.18))
			art.prop(_local_ground(site, centre, Vector2(-8.1, 8.7)), "Grain_Bag.glb", 0.1, 0.85)
		"windmere":
			var mill := _local_ground(site, centre, Vector2(-13, -9))
			art.tower(mill, 3.8, 6.9, palette)
			art.pitch_roof(mill + Vector3.UP * 7.07, 4.6, 4.6, 1.4, palette[2])
			_mill_sails(site, mill + Vector3(0, 5.46, 2.42), palette)
			art.awning(_local_ground(site, centre, Vector2(3, 10)), 3.2, 2.4, CLOTH, POLES)
			art.prop(_local_ground(site, centre, Vector2(3.7, 10.8)), "Grain_Bag.glb", 0.34, 0.78)
		"glasswell":
			art.cistern(_local_ground(site, centre, Vector2(9, 6)), palette)
			art.awning(_local_ground(site, centre, Vector2(-6, -9)), 4.5, 3.1, palette[3], POLES)
			art.prop(_local_ground(site, centre, Vector2(-6.9, -7.8)), "Crate_Wooden.gltf", 0.23, 0.8)
			_succulents(centre, site, art, [Vector2(-16, 12), Vector2(-19, 0), Vector2(6, -17), Vector2(17, 14),
				Vector2(-23, -21), Vector2(23, -17), Vector2(22, 22), Vector2(-18, 25)])
		"dunewatch":
			for pocket: Vector2 in [Vector2(-17, -12), Vector2(8, -10)]:
				var fort := _local_ground(site, centre, pocket)
				art.tower(fort, 3.85, 7.55, palette)
				art.box(fort + Vector3(0, 8.99, 0), Vector3(0.11, 2.82, 0.11), palette[3])
				art.box(fort + Vector3(0.62, 9.77, 0), Vector3(1.3, 0.70, 0.08), CLOTH)
			art.prop(_local_ground(site, centre, Vector2(-20.1, -12.9)), "Prop_Wagon.gltf", -0.84, 0.87)
			_succulents(centre, site, art, [Vector2(-20, -13), Vector2(20, -17), Vector2(13, 18), Vector2(-19, 19)])
		"reedharbor":
			var rack := _local_ground(site, centre, Vector2(17, 8))
			art.porch(rack + Vector3.UP * 0.26, Vector2(5.4, 3.2), 0.0, palette[1], palette[3])
			for x in [-2.4, 2.4]:
				art.box(rack + Vector3(x, 1.45, 0.0), Vector3(0.20, 2.5, 0.21), palette[1])
			art.box(rack + Vector3(0, 2.51, 0), Vector3(5.3, 0.14, 0.14), palette[1])
			for index in 14:
				art.box(rack + Vector3((index - 6.5) * 0.30, 1.68, 0),
					Vector3(0.035, 1.61, 0.04), palette[3], Basis(Vector3.FORWARD, 0.14))
			for index in 6:
				art.box(rack + Vector3(0, 1.09 + index * 0.24, 0.03), Vector3(4.21, 0.034, 0.039), palette[3])
			_build_lake_pier(centre, site, art, palette)
			_reeds(centre, site, art, [Vector2(-17, -16), Vector2(-9, -17), Vector2(15, -14), Vector2(15, 17)], "Lake Reeds")
		"highwater":
			var gate := _local_ground(site, centre, Vector2(-9, -16))
			art.tower(gate, 4.31, 7.6, palette)
			art.pitch_roof(gate + Vector3.UP * 7.59, 5.28, 5.28, 1.86, palette[2])
			art.box(gate + Vector3(0.85, 5.90, 2.27), Vector3(0.61, 2.10, 0.10), palette[3])
			art.box(gate + Vector3(0.85, 6.94, 2.32), Vector3(1.18, 0.12, 0.18), palette[1])
			art.prop(_local_ground(site, centre, Vector2(-8.4, -15.0)), "Barrel.gltf", -0.2, 0.75)


func _mill_sails(site: Node3D, hub: Vector3, palette: Array) -> void:
	var wheel := Node3D.new()
	wheel.name = "MillSails"
	wheel.position = hub
	site.add_child(wheel)
	var sails := Art.new(wheel)
	for index in 4:
		var spin := Basis(Vector3.FORWARD, 0.40 + (TAU * index / 4.0))
		sails.box(spin * Vector3(0, 1.58, 0), Vector3(0.13, 3.43, 0.18), palette[1], spin)
		sails.box(spin * Vector3(0.42, 2.18, 0.04), Vector3(0.76, 2.12, 0.09), palette[0], spin)
		for n in 5:
			sails.box(spin * Vector3(0.36, 1.15 + n * 0.51, 0.1), Vector3(0.92, 0.06, 0.07), palette[1], spin)
	sails.box(Vector3(0, 0, -0.22), Vector3(0.45, 0.45, 0.76), palette[1])
	sails.finish()
	if motion <= 0.0: return
	wheel.ready.connect(func():
		var turn := wheel.create_tween().set_loops()
		turn.tween_property(wheel, "rotation:z", -TAU, 15.0 / motion).from(0.0)
	, CONNECT_ONE_SHOT)


func _build_lake_pier(centre: Vector2, site: Node3D, art: Art, palette: Array) -> void:
	var shore := _local_ground(site, centre, Vector2(-19.0, -18.0)) + Vector3.UP * 0.05
	var landing := Vector3(shore.x, 53.8 - site.position.y, shore.z - 5.3)
	var far_end := landing - Vector3(0, 0, 10.1)
	art.pier_span(shore, landing, 2.8, palette[1], palette[0])
	art.pier_span(landing, far_end, 2.8, palette[1], palette[0])
	for side in [-1, 1]:
		for z in [0.24, 3.5, 6.8, 9.9]:
			var post := landing + Vector3(side * 1.32, -1.02, -z)
			art.box(post, Vector3(0.19, 3.40, 0.19), palette[1])
		art.box(landing + Vector3(side * 1.31, 0.54, -5.08), Vector3(0.15, 0.14, 10.1), palette[1])
	art.box(far_end + Vector3(0, 0.71, 0.25), Vector3(0.19, 1.41, 0.19), palette[1])
	art.box(far_end + Vector3(0, 1.37, 0.25), Vector3(0.43, 0.09, 0.13), Color("e1d3b6"))


func _build_discovery(id: String, centre: Vector2, site: Node3D, art: Art, contacts: Array[Dictionary]) -> void:
	var lore: Array = DISCOVERIES[id]
	var fieldstone := Color("706e65")
	var at := _local_ground(site, centre, Vector2(3.1, 1.9))
	match id:
		"saltfen_causeway":
			art.box(at + Vector3.UP * 0.94, Vector3(0.40, 1.89, 0.37), Color("4b5243"))
			for y in [0.39, 0.80, 1.21]:
				art.box(at + Vector3(0, y, 0.195), Vector3(0.36, 0.07, 0.049), Color("d6ba80"))
			_reeds(centre, site, art, [Vector2(-7, 9), Vector2(-9, 5), Vector2(9, 7), Vector2(7, -7)], "SaltfenReeds")
		"larchglass_grove":
			art.box(at + Vector3.UP * 0.59, Vector3(0.8, 1.17, 0.94), fieldstone)
			art.box(at + Vector3.UP * 1.24, Vector3(0.92, 0.22, 1.00), Color("c29b67"))
		"bellwether":
			for x in [-1.44, 1.44]:
				art.box(at + Vector3(x, 1.36, 0), Vector3(0.21, 2.71, 0.21), POLES)
			art.pitch_roof(at + Vector3.UP * 2.51, 3.7, 1.55, 0.68, Color("9b6148"))
			art.box(at + Vector3.UP * 2.13, Vector3(0.44, 0.57, 0.39), Color("b6a36e"))
		"broken_sundial":
			art.box(at + Vector3.UP * 0.22, Vector3(4.1, 0.43, 3.7), Color("c78853"))
			art.box(at + Vector3.UP * 0.51, Vector3(3.4, 0.20, 3.25), Color("b98055"))
			art.box(at + Vector3.UP * 0.84, Vector3(1.30, 0.13, 0.30), fieldstone, Basis(Vector3.FORWARD, 0.58))
			art.box(at + Vector3(-0.88, 0.73, 0.32), Vector3(0.48, 0.17, 0.44), fieldstone)
		"stillmere_outlook":
			for n in 5:
				art.box(at + Vector3((n - 2) * 0.59, 0.29, -0.84), Vector3(0.58, 0.58, 0.51), fieldstone)
				art.box(at + Vector3((n - 2) * 0.59, 0.64, -0.84), Vector3(0.62, 0.19, 0.57), Color("a6a296"))
			art.box(at + Vector3.UP * 0.36, Vector3(0.92, 0.71, 0.68), POLES)
	if id in ["larchglass_grove", "stillmere_outlook"]:
		Evidence.build(site, at + Vector3.UP * (1.36 if id == "larchglass_grove" else 0.75), "order")
	contacts.append({"id": SITE_PREFIX + id, "prompt": lore[0], "position": at + Vector3(0, 0.17, 0.46)})


func _plant_clumps(id: String, centre: Vector2, site: Node3D, art: Art) -> void:
	if not LANDMARK_FLORA.has(id): return
	var flora: Array = LANDMARK_FLORA[id]
	var transforms: Array[Transform3D] = []
	for n in flora[1].size():
		var point: Vector2 = centre + flora[1][n]
		if geography.road_weight(point.x, point.y) > 0.22: continue
		var sample := _ground(point)
		if geography.water_level(point.x, point.y) > sample.y + 0.12: continue
		var size: float = 1.13 + n % 4 * 0.15
		if id == "briarstead" or id == "larchglass_grove": size += 0.40
		var basis := Basis(Vector3.UP, n * 1.41).scaled_local(Vector3.ONE * size)
		transforms.append(Transform3D(basis, sample - site.position))
	art.foliage("LandmarkPlanting", flora[0], transforms)


func _reeds(centre: Vector2, site: Node3D, art: Art, beds: Array, title: String) -> void:
	var transforms: Array[Transform3D] = []
	for bed: Vector2 in beds:
		for n in 4:
			var offset := bed + Vector2.from_angle(n * 2.4) * n * 0.21
			var point := centre + offset
			if geography.road_weight(point.x, point.y) > 0.25: continue
			var at := _local_ground(site, centre, offset)
			var basis := Basis(Vector3.UP, n * 1.4).scaled_local(Vector3(0.61, 1.32 + n * 0.20, 0.61))
			transforms.append(Transform3D(basis, at))
	art.foliage(title, "Grass_2_A_Color1.gltf", transforms)


func _succulents(centre: Vector2, site: Node3D, art: Art, clumps: Array) -> void:
	for n in clumps.size():
		var offset: Vector2 = clumps[n]
		var point := centre + offset
		if geography.road_weight(point.x, point.y) > 0.20: continue
		var at := _local_ground(site, centre, offset)
		var height := 1.0 + n % 3 * 0.21
		var green := Color("788458").lerp(Color("505f47"), 0.22 * (n % 3))
		art.box(at + Vector3.UP * (height * 0.45), Vector3(0.22, height, 0.25), green, Basis(Vector3.FORWARD, 0.09))
		for side in [-1, 1]:
			var arm := Basis(Vector3.FORWARD, side * 0.64)
			art.box(at + Vector3(side * 0.21, height * 0.43, 0.02), Vector3(0.14, height * 0.48, 0.17), green, arm)


func _local_ground(site: Node3D, centre: Vector2, offset: Vector2) -> Vector3:
	return _ground(centre + offset) - site.position


func _height(at: Vector2) -> float:
	if not _corners.has(at): _corners[at] = geography.height_at(at.x, at.y)
	return _corners[at]


func _ground(point: Vector2) -> Vector3:
	# Match the streamed collision triangle so porch and actor anchors land
	# directly on the same floor the player's capsule uses.
	var corner := (point / SAMPLE_SPACING).floor() * SAMPLE_SPACING
	var fraction := (point - corner) / SAMPLE_SPACING
	var east: float = _height(corner + Vector2.RIGHT * SAMPLE_SPACING)
	var south: float = _height(corner + Vector2.DOWN * SAMPLE_SPACING)
	var y: float
	if fraction.x + fraction.y <= 1.0:
		var nw: float = _height(corner)
		y = nw * (1.0 - fraction.x - fraction.y) + east * fraction.x + south * fraction.y
	else:
		var se: float = _height(corner + Vector2.ONE * SAMPLE_SPACING)
		y = se * (fraction.x + fraction.y - 1.0) + east * (1.0 - fraction.y) + south * (1.0 - fraction.x)
	return Vector3(point.x, y, point.y)
