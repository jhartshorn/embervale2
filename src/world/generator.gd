extends RefCounted

const VERSION = 1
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

static func make(seed_text: String, force_fallback: bool = false) -> Dictionary:
	var seed = canonical_seed(seed_text)
	if seed.is_empty():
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
	return manifest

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
	return errors
