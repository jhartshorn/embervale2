extends RefCounted

const VERSION = 1
const DISTRICT_GEOGRAPHY = "streamed-district-v1"
const CAMPAIGN_GEOGRAPHY = "campaign-district-v1"
const REFERENCE_SEEDS = ["00000000", "00000001"]
const ROLE_NAMES = ["Edren", "Mara", "Oswin", "Tessa", "Bren", "Hale", "Ilyra", "Sera"]
const ROLES = ["innkeeper", "carter", "reeve", "miller", "ferryman", "officer", "keeper", "recipient"]

static func canonical_seed(text: String) -> String:
	var value = text.strip_edges().to_upper()
	if value.length() != 8:
		return ""
	for character in value:
		if not character in "0123456789ABCDEF":
			return ""
	return value

static func fnv(text: String) -> int:
	var result: int = 2166136261
	for byte in text.to_utf8_buffer():
		result = ((result ^ byte) * 16777619) & 0xFFFFFFFF
	return result

static func draw(seed: String, stream: String, id: String, ordinal: int = 0) -> int:
	return fnv("ev2/world/1|%s|%s|%s|0|%d" % [seed, stream, id, ordinal])

static func make(seed_text: String, force_fallback: bool = false, geography_recipe: String = "") -> Dictionary:
	var seed = canonical_seed(seed_text)
	if seed.is_empty() or geography_recipe not in ["", DISTRICT_GEOGRAPHY, CAMPAIGN_GEOGRAPHY]:
		return {}
	var profile = draw(seed, "route", "river_march") % 2
	var shift = int(draw(seed, "terrain", "river") % 17) - 8
	if force_fallback:
		shift = 0
	var positions = {
		"inn": [-10600, 0, -3500], "innkeeper": [-10700, 0, -3300],
		"carter": [-9000, 0, -2600], "reeve": [-7500, 0, -5700],
		"miller": [-7800, 0, -1200], "ferryman": [-3000, 0, 6100],
		"officer": [-2700, 0, -8000], "keeper": [4800, 0, 7000],
		"recipient": [11100, 0, -3500], "fane": [5500, 0, 8700],
		"stone": [-9500, 0, -3900], "cart_staging": [-9200, 0, -2700],
		"cart_approach": [-2300, 0, shift * 100],
		"bridge": [0, 0, shift * 100], "causeway": [0, 0, -8000],
		"footbridge": [0, 0, 8500 + shift * 100],
	}
	if profile == 1:
		positions.bridge = [0, 0, -5000 + shift * 100]
		positions.cart_approach = [-2300, 0, -5000 + shift * 100]
	if seeded_layout({"seed": seed, "fallback": force_fallback, "geography_recipe": geography_recipe}):
		_place_seeded_sites(positions, seed, profile)
	var routes = []
	for route in ["bridge", "causeway", "footbridge"]:
		var position: Array = positions[route]
		for direction in ["east", "west"]:
			routes.append({"id": "route/%s/%s" % [route, direction], "crossing": route,
				"direction": direction, "foot": route == "footbridge", "cart": false,
				"position_cm": position.duplicate(), "duration": 1200})
	var names = {}
	var name_shift = draw(seed, "names", "cast") % ROLE_NAMES.size()
	for index in ROLES.size():
		names[ROLES[index]] = ROLE_NAMES[(index + name_shift) % ROLE_NAMES.size()]
	var village_names = ["Alderwick", "Brackenford", "Hearthmere", "Willowfen", "Greyhollow"]
	var manifest = {"version": VERSION, "seed": seed, "profile": profile,
		"fallback": force_fallback, "positions": positions, "routes": routes,
		"names": names, "home": village_names[draw(seed, "names", "home") % village_names.size()],
		"destination": "Mere's End", "case_version": 1,
		"rooms": [{"id": "entry", "x": 0, "z": 0}, {"id": "lantern", "x": 0, "z": -18},
			{"id": "mechanism", "x": 0, "z": -36}, {"id": "court", "x": 0, "z": -54},
			{"id": "archive", "x": 0, "z": -72}, {"id": "shortcut", "x": 18 if draw(seed, "sites", "fane_shortcut") % 2 == 0 else -18, "z": -36}],
		"clue_sources": {"shipment": ["tally", "testimony"], "signature": ["ledger", "signature"],
			"authority": ["order", "register"], "rule": ["keeper", "stone"]}}
	if not geography_recipe.is_empty(): manifest.geography_recipe = geography_recipe
	return manifest

static func seeded_layout(manifest: Dictionary) -> bool:
	return (manifest.get("geography_recipe") in [DISTRICT_GEOGRAPHY, CAMPAIGN_GEOGRAPHY] and not manifest.get("fallback", false)
		and manifest.get("seed") not in REFERENCE_SEEDS)

static func _place_seeded_sites(positions: Dictionary, seed: String, profile: int) -> void:
	# Shift the western commons as a group so doors, yard, residents and cart
	# staging maintain their clearances. Keep the two settlements on dry banks.
	_shift_sites(positions, ["inn", "innkeeper", "carter", "reeve", "miller", "stone", "cart_staging"],
		_layout_draw(seed, "hearths/x", -9, 8), _layout_draw(seed, "hearths/z", -10, 11))
	_shift_sites(positions, ["recipient"], _layout_draw(seed, "village/x", -5, 10),
		_layout_draw(seed, "village/z", -6, 8))
	var bridge_z := _layout_draw(seed, "bridge/z", -23, 26) if profile == 0 else _layout_draw(seed, "bridge/z", -62, -34)
	var causeway_z := _layout_draw(seed, "causeway/z", -108, -84)
	var footbridge_z := _layout_draw(seed, "footbridge/z", 69, 111)
	positions.bridge = [0, 0, bridge_z * 100]
	positions.causeway = [0, 0, causeway_z * 100]
	positions.footbridge = [0, 0, footbridge_z * 100]
	# The road to the north causeway stays west of the widest river bend.
	positions.cart_approach = [-3400, 0, bridge_z * 100]
	positions.officer = [-2700, 0, causeway_z * 100]
	positions.ferryman = [-3200, 0, (footbridge_z - _layout_draw(seed, "ferryman/walk", 19, 26)) * 100]
	_shift_sites(positions, ["keeper", "fane"], _layout_draw(seed, "marsh/x", -5, 11),
		roundi(float(footbridge_z - 85) * 0.55) + _layout_draw(seed, "marsh/z", -4, 5))

static func _shift_sites(positions: Dictionary, ids: Array, x: int, z: int) -> void:
	for id in ids:
		positions[id][0] += x * 100
		positions[id][2] += z * 100

static func _layout_draw(seed: String, id: String, minimum: int, maximum: int) -> int:
	return minimum + draw(seed, "district-layout-v1", id) % (maximum - minimum + 1)

static func position(manifest: Dictionary, id: String) -> Vector3:
	var value: Array = manifest.positions[id]
	return Vector3(value[0], value[1], value[2]) / 100.0

static func digest(manifest: Dictionary) -> String:
	return JSON.stringify(manifest, "", true).sha256_text()

static func validate(manifest: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	if manifest.is_empty():
		errors.append("Invalid seed")
		return errors
	if manifest.has("geography_recipe") and manifest.geography_recipe not in [DISTRICT_GEOGRAPHY, CAMPAIGN_GEOGRAPHY]:
		errors.append("Unknown district geography recipe")
		return errors
	for field in ["positions", "names", "clue_sources"]:
		if not manifest.get(field) is Dictionary:
			errors.append("Invalid manifest field " + field)
			return errors
	if not manifest.get("routes") is Array or not manifest.get("rooms") is Array:
		errors.append("Invalid manifest routes or rooms")
		return errors
	if not manifest.get("home") is String or not manifest.get("destination") is String or not manifest.get("profile") in [0, 1]:
		errors.append("Invalid district identity")
	if manifest.rooms.size() != 6: errors.append("Missing dungeon recipe")
	for room in manifest.rooms:
		if not room is Dictionary or not room.get("id") is String or not room.get("x") is int or not room.get("z") is int:
			errors.append("Invalid dungeon room")
	for anchor in manifest.positions:
		var value: Variant = manifest.positions[anchor]
		if not value is Array or value.size() != 3:
			errors.append("Invalid anchor " + str(anchor))
			continue
		for coordinate in value:
			if not coordinate is int or abs(coordinate) > 1000000: errors.append("Invalid anchor coordinate")
	for role in ROLES:
		if not manifest.positions.has(role) or not manifest.names.get(role) is String:
			errors.append("Missing role " + role)
	for id in ["inn", "fane", "stone", "bridge", "causeway", "footbridge", "cart_staging", "cart_approach"]:
		if not manifest.positions.has(id):
			errors.append("Missing anchor " + id)
	var route_ids = {}
	for edge in manifest.routes:
		if not edge is Dictionary or not edge.get("id") is String or not edge.get("crossing") in ["bridge", "causeway", "footbridge"] or not edge.get("duration") is int:
			errors.append("Invalid route")
			continue
		if route_ids.has(edge.id):
			errors.append("Duplicate route ID")
		route_ids[edge.id] = true
		if edge.duration < 1:
			errors.append("Invalid travel duration")
	for inference in ["shipment", "signature", "authority", "rule"]:
		if not manifest.clue_sources.get(inference) is Array or manifest.clue_sources[inference].size() < 2:
			errors.append("Missing independent evidence source")
	if not manifest.profile in [0, 1]:
		errors.append("Invalid crossing profile")
	if errors.is_empty() and manifest.has("geography_recipe"):
		if not manifest.get("seed") is String or not manifest.get("fallback") is bool:
			errors.append("Invalid seeded district identity")
		else:
			var recipe := make(manifest.seed, manifest.fallback, manifest.geography_recipe)
			if recipe.is_empty() or manifest.profile != recipe.profile or manifest.positions != recipe.positions or manifest.routes != recipe.routes:
				errors.append("Geography does not match the saved seeded recipe")
	return errors
