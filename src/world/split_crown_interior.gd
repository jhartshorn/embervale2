extends RefCounted

const Generator = preload("res://src/world/generator.gd")
const FaneArt = preload("res://src/world/fane_art.gd")
const EvidenceProps = preload("res://src/world/evidence_props.gd")
const SupplyChest = preload("res://src/world/campaign_supplies.gd")
const Trial = preload("res://src/game/split_crown_trial.gd")
const ENTRY_POSE := Vector3(0, 0.15, 3)
const ENTRY_YAW := 0.0
const CELL := 12.0
const OPENING := 3.6
const WALL_WIDTH := 0.62
const WALL_HEIGHT := 1.65
const FLOOR := Color("968675")
const STONE := Color("ad9f83")
const BRASS := Color("c29a52")
const IRON := Color("493c33")
const GATE_HEIGHT := 2.75
const SEAL_COLOURS := {"sun": Color("ffd183"), "moon": Color("a5e9f3"), "star": Color("e4b7ff")}
const ROOM_SIZES := {
	"entry": Vector2(10, 11), "practice": Vector2(8.8, 8.8),
	"gallery": Vector2(8, 7.8), "ossuary": Vector2(7.4, 7.6),
	"finale": Vector2(10, 9.6), "return": Vector2(6.6, 6.8),
	"bend": Vector2(7.2, 7.6), "return_bend": Vector2(6.4, 6.4),
}

# Each recipe places the main route before the private return corridor and
# optional ossuary are connected. Paths list intermediate grid cells in
# traversal order. Keep this catalog's order and coordinates stable for saves.
const RECIPES := {
	"wide_loop": {
		"out": [Vector2i(0, -1), Vector2i(2, -1), Vector2i(2, 0)],
		"back": [Vector2i(1, 0)], "branch": ["practice", Vector2i(0, -2)],
	},
	"deep_loop": {
		"out": [Vector2i(0, -2), Vector2i(2, -2), Vector2i(2, 0)],
		"back": [Vector2i(1, 0)], "branch": ["gallery", Vector2i(3, -2)],
	},
	"outer_ossuary": {
		"out": [Vector2i(0, -2), Vector2i(2, -2), Vector2i(2, 0)],
		"back": [Vector2i(1, 0)], "branch": ["finale", Vector2i(3, 0)],
	},
	"stacked_gates": {
		"out": [Vector2i(0, -1), Vector2i(0, -2), Vector2i(2, -2), Vector2i(2, 0)],
		"back": [Vector2i(1, 0)], "branch": ["gallery", Vector2i(-1, -2)],
	},
	"split_gallery": {
		"out": [Vector2i(0, -1), Vector2i(1, -1), Vector2i(2, -1), Vector2i(2, 0)],
		"back": [Vector2i(1, 0)], "branch": ["bend", Vector2i(2, -2)],
	},
	"westward_bend": {
		"out": [Vector2i(0, -1), Vector2i(-2, -1), Vector2i(-2, -2), Vector2i(2, -2)],
		"back": [Vector2i(2, 0)], "branch": ["gallery", Vector2i(-2, 0)],
	},
	"offset_gallery": {
		"out": [Vector2i(0, -2), Vector2i(1, -2), Vector2i(1, -1), Vector2i(3, -1)],
		"back": [Vector2i(3, 0)], "branch": ["practice", Vector2i(-1, -2)],
	},
	"lower_landing": {
		"out": [Vector2i(0, -2), Vector2i(2, -2), Vector2i(2, 1)],
		"back": [Vector2i(1, 1), Vector2i(1, 0)], "branch": ["practice", Vector2i(-1, -2)],
	},
	"reentrant_gallery": {
		"out": [Vector2i(0, -2), Vector2i(3, -2), Vector2i(3, -1)],
		"back": [Vector2i(1, -1), Vector2i(1, 0)], "branch": ["gallery", Vector2i(3, -3)],
	},
	"long_vestibule": {
		"out": [Vector2i(0, -1), Vector2i(3, -1), Vector2i(3, 1)],
		"back": [Vector2i(2, 1), Vector2i(2, 0)], "branch": ["finale", Vector2i(3, 2)],
	},
	"backside_loop": {
		"out": [Vector2i(0, -1), Vector2i(-1, -1), Vector2i(-1, 1), Vector2i(2, 1)],
		"back": [Vector2i(2, 0)], "branch": ["gallery", Vector2i(-1, -2)],
	},
	"return_ossuary": {
		"out": [Vector2i(0, -3), Vector2i(2, -3), Vector2i(2, -1)],
		"back": [Vector2i(2, 0)], "branch": ["return", Vector2i(3, 0)],
	},
}
const LAYOUT_COUNT := 12

static var materials: Dictionary = {}
static var glyph_meshes: Dictionary = {}
static var glyph_materials: Dictionary = {}


static func layout(layout_seed: String, version: int = 2) -> Dictionary:
	if version == 1: return _legacy_layout(layout_seed)
	var draw := Generator.draw(layout_seed, "split-crown-interior-v2", "plan")
	var side := -1 if (draw & 0x10000) == 0 else 1
	var recipe_id: String = RECIPES.keys()[draw % LAYOUT_COUNT]
	var recipe: Dictionary = RECIPES[recipe_id]
	var steps := ["practice", "gallery", "finale"]
	if recipe.out.size() == 4: steps.insert(2, "bend")
	var returning := ["return"]
	if recipe.back.size() == 2: returning.push_front("return_bend")
	var cells := {"entry": Vector2i.ZERO}
	var mirror := Vector2i(side, 1)
	for index in steps.size():
		cells[steps[index]] = recipe.out[index] * mirror
	for index in returning.size():
		cells[returning[index]] = recipe.back[index] * mirror
	cells["ossuary"] = recipe.branch[1] * mirror
	var route := ["entry"] + steps
	var return_path := ["finale"] + returning + ["entry"]
	var links := []
	for path in [route, return_path]:
		for index in range(1, path.size()):
			links.append([path[index - 1], path[index]])
	links.append([recipe.branch[0], "ossuary"])
	var result := _place_rooms(recipe_id, side, cells, links, route, return_path)
	result.recipe_id = recipe_id
	return result


static func _legacy_layout(layout_seed: String) -> Dictionary:
	var draw := Generator.draw(layout_seed, "split-crown-interior-v1", "plan")
	var side := -1 if (draw & 1) == 0 else 1
	var wide := (draw & 2) != 0
	# The outward route wraps around the return spur. The burial chamber
	# opens the short link that the player passed in the vestibule.
	var depth := -1 if wide else -2
	var cells := {
		"entry": Vector2i.ZERO, "practice": Vector2i(0, depth),
		"gallery": Vector2i(2 * side, depth),
		"ossuary": Vector2i(0, -2) if wide else Vector2i(3 * side, depth),
		"finale": Vector2i(2 * side, 0), "return": Vector2i(side, 0),
	}
	var links := [
		["entry", "practice"], ["practice", "gallery"], ["gallery", "finale"],
		["practice" if wide else "gallery", "ossuary"], ["finale", "return"], ["return", "entry"],
	]
	return _place_rooms("wide" if wide else "deep", side, cells, links,
		["entry", "practice", "gallery", "finale"], ["finale", "return", "entry"])


static func _place_rooms(variant: String, side: int, cells: Dictionary, links: Array,
		route: Array, return_path: Array) -> Dictionary:
	var rooms := {}
	for id: String in cells:
		var cell: Vector2i = cells[id]
		rooms[id] = {"center": Vector3(cell.x, 0, cell.y) * CELL, "size": ROOM_SIZES[id]}
	var practice_direction := _direction(rooms.practice.center, rooms.gallery.center)
	var return_direction := _direction(rooms.entry.center, rooms.return.center)
	var practice := Vector3(-side * 2.2, 1.12, -1.7)
	var finale: Vector3 = rooms.finale.center + Vector3(side * 2.3, 1.12, -2.3)
	var ossuary: Vector3 = rooms.ossuary.center + Vector3(0, 1.12, -2.65)
	return {
		"variant": variant,
		"rooms": rooms,
		"links": links,
		"route": route.map(func(id: String) -> Vector3: return rooms[id].center),
		"return_path": return_path.map(func(id: String) -> Vector3: return rooms[id].center),
		"shortcut_threshold": _edge(rooms.finale, _direction(rooms.finale.center, rooms[return_path[1]].center)),
		"gates": {
			"practice": _edge(rooms.practice, practice_direction) + Vector3.UP * (GATE_HEIGHT * 0.5),
			"return": _edge(rooms.entry, return_direction) + Vector3.UP * (GATE_HEIGHT * 0.5),
		},
		"gate_directions": {"practice": practice_direction, "return": return_direction},
		"targets": {
			"ascend": _socket(Vector3(0, 1.12, 4.82), Vector3(0, 0, 2.35)),
			"practice": _socket(rooms.practice.center + practice,
				rooms.practice.center + Vector3(practice.x, 0, practice.z + 2.2)),
			"complete": _socket(finale, Vector3(finale.x, 0, finale.z + 2.2)),
			"ossuary": _socket(ossuary, Vector3(ossuary.x, 0, ossuary.z + 2.1)),
		},
	}


static func trial_sockets(plan: Dictionary) -> Dictionary:
	var gallery: Vector3 = plan.rooms.gallery.center
	var chamber: Vector3 = plan.rooms.finale.center
	var ossuary: Vector3 = plan.rooms.ossuary.center
	var side := float(plan.gate_directions["return"].x)
	# Keep the central walking axes clear. The Star sits on the side opposite
	# the counterweight, beside the tomb rather than in front of it.
	return {
		"inscription": _socket(gallery + Vector3(-side * 2.55, 1.12, -2.20),
			gallery + Vector3(-side * 2.55, 0, -0.30)),
		"seal_sun": _socket(chamber + Vector3(-side * 3.73, 1.12, 2.90),
			chamber + Vector3(-side * 3.44, 0, 1.05)),
		"seal_moon": _socket(chamber + Vector3(side * 3.73, 1.12, 2.90),
			chamber + Vector3(side * 3.44, 0, 1.05)),
		"seal_star": _socket(chamber + Vector3(-side * 3.73, 1.12, -2.65),
			chamber + Vector3(-side * 3.44, 0, -0.75)),
		"cache": _socket(ossuary + Vector3(-2.12, 1.0, -2.50), ossuary + Vector3(-2.12, 0, -0.55)),
	}


static func build(world: Node3D, layout_seed: String, shortcut_open: bool, practice_open: bool = false,
		version: int = 2, site_name: String = "Split Crown", trial: Dictionary = {}) -> Node3D:
	var plan := layout(layout_seed, version)
	var root := Node3D.new()
	root.name = "SplitCrownInterior"
	for id: String in plan.rooms:
		_room(root, id, plan)
	for link: Array in plan.links:
		_corridor(root, plan.rooms[link[0]], plan.rooms[link[1]])
	var practice_gate := _gate(root, "PracticeGate", plan.gates.practice, plan.gate_directions.practice)
	var return_gate := _gate(root, "ReturnGate", plan.gates.return, plan.gate_directions.return)
	var plaque := _sign(root, "ReturnSign", plan.gates.return + Vector3.UP * 1.5, "", 24)
	_sign(root, "ShortcutSign", plan.shortcut_threshold + Vector3.UP * 2.50, "RETURN PASSAGE", 24)
	var return_light: Vector3 = plan.gates.return + plan.gate_directions.return * 1.45 + Vector3.UP * 1.1
	_light(root, return_light, Color("ead8a8"), 0.76, 5.5)

	_build_stair(root)
	var practice: Vector3 = plan.targets.practice.position
	var finale: Vector3 = plan.targets.complete.position
	_counterweight(root, practice)
	_counterweight(root, finale)
	_burial_chamber(root, plan.rooms.finale.center, plan.gate_directions.return)
	_ossuary(root, plan.rooms.ossuary.center)

	_target(root, plan.targets.ascend.position, "ascend", "Climb to the " + site_name, 1.2)
	var practice_target := _target(root, practice, "practice", "Wind the gate counterweight")
	var finale_target := _target(root, finale, "complete", "Release the return counterweight")
	_target(root, plan.targets.ossuary.position, "ossuary", "Read the burial inscription")
	root.set_meta("practice_gate", practice_gate)
	root.set_meta("return_gate", return_gate)
	root.set_meta("return_sign", plaque)
	root.set_meta("practice_target", practice_target)
	root.set_meta("finale_target", finale_target)
	if not trial.is_empty():
		_build_trial(root, plan, trial)
		refresh_trial(root, trial)
	refresh(root, shortcut_open, practice_open)
	world.add_child(root)
	return root


static func refresh(root: Node3D, shortcut_open: bool, practice_open: bool) -> void:
	_set_gate(root.get_meta("practice_gate"), practice_open)
	_set_gate(root.get_meta("return_gate"), shortcut_open)
	var plaque: Label3D = root.get_meta("return_sign")
	plaque.text = "RETURN PASSAGE" if shortcut_open else "RETURN PASSAGE · BARRED"
	root.get_node("ShortcutSign").visible = shortcut_open
	var offering := root.get_node_or_null("TrialFixtures/MasonsOffering/Coins")
	if offering != null: offering.visible = not shortcut_open
	var practice_target: Area3D = root.get_meta("practice_target")
	practice_target.collision_layer = 0 if practice_open else 8
	var finale_target: Area3D = root.get_meta("finale_target")
	finale_target.collision_layer = 0 if shortcut_open else 8


static func refresh_trial(root: Node3D, trial: Dictionary) -> void:
	var fixtures := root.get_node_or_null("TrialFixtures")
	if fixtures == null: return
	var cache: Node3D = fixtures.get_node("SurveyorCache")
	cache.set_opened(trial.get("cache_taken", false))
	if is_instance_valid(cache.target):
		cache.target.collision_layer = 0 if cache.opened else 8
	var cache_sign: Label3D = fixtures.get_node("CacheSign")
	cache_sign.text = "EMPTY CACHE" if cache.opened else "SURVEYOR CACHE"
	var order: Array = trial.get("order", [])
	var progress := clampi(int(trial.get("seal_progress", 0)), 0, order.size())
	var lit_seals := order.slice(0, progress)
	for id: String in SEAL_COLOURS:
		var seal := fixtures.get_node_or_null(id.capitalize())
		if seal == null: continue
		var lit := id in lit_seals
		var glyph: MeshInstance3D = seal.get_node("Glyph")
		var colour: Color = SEAL_COLOURS[id]
		glyph.material_override = _glyph_ink(colour if lit else colour.darkened(0.42))
		var carving: MeshInstance3D = fixtures.get_node("Tomb" + id.capitalize())
		carving.material_override = _glyph_ink(colour if lit else Color("4f4c43"))
		seal.get_node("Glow").visible = lit
		var sign_label: Label3D = seal.get_node("SealSign")
		sign_label.text = id.to_upper() + (" · LIT" if lit else "")
		sign_label.modulate = colour if lit else Color("e5dcc8")
		var target: Area3D = seal.get_node("SealTarget")
		target.collision_layer = 0 if lit else 8


static func _build_trial(root: Node3D, plan: Dictionary, trial: Dictionary) -> void:
	var fixtures := Node3D.new()
	fixtures.name = "TrialFixtures"
	root.add_child(fixtures)
	var sockets := trial_sockets(plan)
	_build_offering(fixtures, plan.targets.complete.position)
	var cache := SupplyChest.new()
	var cache_position: Vector3 = sockets.cache.position
	cache.position = cache_position - Vector3.UP * cache_position.y
	cache.configure("split_crown/cache", false, "the surveyor cache", "split_crown")
	cache.name = "SurveyorCache"
	cache.ready.connect(func(): cache.target.collision_layer = 0 if cache.opened else 8, CONNECT_ONE_SHOT)
	fixtures.add_child(cache)
	_sign(fixtures, "CacheSign", cache_position + Vector3.UP * 0.66, "SURVEYOR CACHE", 22)
	if trial.get("kind") != Trial.SEALS: return
	_build_inscription(fixtures, sockets.inscription.position, trial.get("order", []))
	var tomb := _burial_tomb_position(plan.rooms.finale.center, plan.gate_directions.return)
	# The lid echoes the three emblems without laying out a second sequence.
	var inlays := [Vector3(0, 0.688, -0.45), Vector3(-0.23, 0.688, 0.27), Vector3(0.23, 0.688, 0.27)]
	for index in Trial.GLYPHS.size():
		var id: String = Trial.GLYPHS[index]
		var engraving := _glyph(fixtures, tomb + inlays[index], id, 0.19, Color("4f4c43"))
		engraving.name = "Tomb" + id.capitalize()
	for id: String in SEAL_COLOURS:
		_build_seal(fixtures, sockets["seal_" + id].position, id)


static func _build_inscription(parent: Node3D, socket: Vector3, order: Array) -> void:
	var floor := Vector3(socket.x, 0, socket.z)
	_box(parent, floor + Vector3.UP * 0.35, Vector3(1.62, 0.70, 0.68), STONE, FaneArt.SLUICE_STONE)
	_box(parent, floor + Vector3.UP * 0.77, Vector3(2.04, 0.14, 0.94), Color("504942"), FaneArt.SLUICE_STONE)
	for index in order.size():
		var id: String = order[index]
		if SEAL_COLOURS.has(id):
			var position := floor + Vector3((index - 1) * 0.58, 0.848, 0)
			_glyph(parent, position, id, 0.21, SEAL_COLOURS[id])
	_sign(parent, "InscriptionSign", floor + Vector3.UP * 1.64, "SEAL INSCRIPTION", 22)
	_target(parent, socket, "inscription", "Read the seal inscription")


static func _build_offering(parent: Node3D, socket: Vector3) -> void:
	var dish := Node3D.new()
	dish.name = "MasonsOffering"
	dish.position = Vector3(socket.x - 0.80, 0, socket.z + 0.42)
	parent.add_child(dish)
	_cylinder(dish, Vector3.UP * 0.07, 0.29, 0.14, STONE.darkened(0.25))
	EvidenceProps._torus(dish, Vector3.UP * 0.14, 0.24, 0.30, STONE.darkened(0.14))
	var coins := Node3D.new()
	coins.name = "Coins"
	dish.add_child(coins)
	for index in 5:
		var angle := index * TAU / 5.0
		var point := Vector3(cos(angle) * 0.105, 0.147 + 0.008 * (index % 2), sin(angle) * 0.105)
		_cylinder(coins, point, 0.057, 0.021, BRASS.lightened(0.34))


static func _cylinder(parent: Node3D, point: Vector3, radius: float, height: float, colour: Color) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	var view := MeshInstance3D.new()
	view.mesh = mesh
	view.material_override = _glyph_ink(colour)
	view.position = point
	parent.add_child(view)


static func _build_seal(parent: Node3D, socket: Vector3, id: String) -> void:
	var seal := Node3D.new()
	seal.name = id.capitalize()
	seal.position = Vector3(socket.x, 0, socket.z)
	parent.add_child(seal)
	_box(seal, Vector3.UP * 0.12, Vector3(1.16, 0.24, 1.14), STONE, FaneArt.SLUICE_STONE)
	_box(seal, Vector3.UP * 0.46, Vector3(0.86, 0.54, 0.82), STONE.darkened(0.19), FaneArt.SLUICE_STONE)
	_box(seal, Vector3.UP * 0.77, Vector3(1.12, 0.15, 1.10), Color("474446"), FaneArt.SLUICE_STONE)
	var colour: Color = SEAL_COLOURS[id]
	var glyph := _glyph(seal, Vector3.UP * 0.852, id, 0.34, colour)
	glyph.name = "Glyph"
	var glow := EvidenceProps._torus(seal, Vector3.UP * 0.852, 0.41, 0.50, colour)
	glow.name = "Glow"
	_sign(seal, "SealSign", Vector3.UP * 1.45, id.to_upper(), 27)
	var target := _target(seal, Vector3.UP * socket.y, "seal_" + id, "Touch the " + id.capitalize() + " seal")
	target.name = "SealTarget"


static func _glyph(parent: Node3D, position: Vector3, id: String, size: float, colour: Color) -> MeshInstance3D:
	if not glyph_meshes.has(id):
		var points := _glyph_outline(id)
		var vertices := PackedVector3Array()
		for point in points:
			vertices.append(Vector3(point.x, 0, point.y))
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_INDEX] = Geometry2D.triangulate_polygon(points)
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		glyph_meshes[id] = mesh
	var glyph := MeshInstance3D.new()
	glyph.mesh = glyph_meshes[id]
	glyph.position = position
	glyph.scale = Vector3.ONE * size
	glyph.material_override = _glyph_ink(colour)
	glyph.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(glyph)
	return glyph


static func _glyph_outline(id: String) -> PackedVector2Array:
	if id == "moon":
		return PackedVector2Array([
			Vector2(0.64, -0.86), Vector2(0.03, -0.98), Vector2(-0.54, -0.74), Vector2(-0.86, -0.27),
			Vector2(-0.87, 0.32), Vector2(-0.51, 0.78), Vector2(0.03, 0.97), Vector2(0.64, 0.83),
			Vector2(0.30, 0.52), Vector2(0.14, 0.03), Vector2(0.29, -0.47),
		])
	var points := PackedVector2Array()
	var sides := 24 if id == "sun" else 10
	for index in sides:
		var angle := float(index) / sides * TAU - PI / 2.0
		var radius := 1.0
		if id == "sun" and index % 3 == 2: radius = 0.70
		if id == "star" and index % 2 == 1: radius = 0.43
		points.append(Vector2.from_angle(angle) * radius)
	return points


static func _glyph_ink(colour: Color) -> StandardMaterial3D:
	if not glyph_materials.has(colour):
		var ink := EvidenceProps.unlit(colour)
		ink.cull_mode = BaseMaterial3D.CULL_DISABLED
		glyph_materials[colour] = ink
	return glyph_materials[colour]


static func _socket(position: Vector3, approach: Vector3) -> Dictionary:
	var to_target := position - approach
	return {"position": position, "approach": approach, "yaw": atan2(-to_target.x, -to_target.z)}


static func _direction(from: Vector3, to: Vector3) -> Vector3:
	return (to - from).normalized()


static func _edge(room: Dictionary, direction: Vector3) -> Vector3:
	var size: Vector2 = room.size
	var center: Vector3 = room.center
	return center + direction * (size.x if direction.x != 0 else size.y) * 0.5


static func _room(parent: Node3D, id: String, plan: Dictionary) -> void:
	var room: Dictionary = plan.rooms[id]
	var center: Vector3 = room.center
	var size: Vector2 = room.size
	_floor(parent, center, size)
	var doors: Array[Vector3] = []
	for link: Array in plan.links:
		if id in link:
			var neighbor: Dictionary = plan.rooms[link[1] if link[0] == id else link[0]]
			doors.append(_direction(center, neighbor.center))
	for normal: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		var edge := _edge(room, normal)
		var length := size.y + WALL_WIDTH if normal.x != 0 else size.x + WALL_WIDTH
		var run := Vector3.FORWARD if normal.x != 0 else Vector3.RIGHT
		var faces_stair := id == "entry" and normal == Vector3.BACK
		if normal in doors or faces_stair:
			var segment := (length - OPENING) * 0.5
			for side: float in [-1.0, 1.0]:
				_wall(parent, edge + run * side * (OPENING + segment) * 0.5, run, segment)
			if faces_stair:
				# Cut away the overhead-facing wall at the stair. The physical
				# threshold still keeps the capsule on the vestibule floor.
				_solid(parent, edge + Vector3.UP * WALL_HEIGHT * 0.5, Vector3(OPENING, WALL_HEIGHT, WALL_WIDTH))
		else:
			_wall(parent, edge, run, length)
	if id in ["gallery", "bend", "return", "return_bend"]:
		var light_at := center + Vector3(2.35, 0, 2.08)
		_lantern(parent, light_at, Color("f6bd78"), 0.72)


static func _corridor(parent: Node3D, a: Dictionary, b: Dictionary) -> void:
	var axis := _direction(a.center, b.center)
	var begin := _edge(a, axis)
	var end := _edge(b, -axis)
	var length := begin.distance_to(end)
	var center := (begin + end) * 0.5
	var width := OPENING + WALL_WIDTH
	var size := Vector2(length, width) if axis.x != 0 else Vector2(width, length)
	_floor(parent, center, size)
	var across := Vector3.FORWARD if axis.x != 0 else Vector3.RIGHT
	for side: float in [-1.0, 1.0]:
		_wall(parent, center + across * side * width * 0.5, axis, length)
	if length > 12.0:
		_lantern(parent, center + across * 1.37, Color("ebbe87"), 0.78)


static func _floor(parent: Node3D, center: Vector3, size: Vector2) -> void:
	var slab := _box(parent, center - Vector3.UP * 0.22, Vector3(size.x, 0.44, size.y), FLOOR, FaneArt.ROUND_TILES)
	var body := _solid(slab, Vector3.ZERO, Vector3(size.x, 0.44, size.y))
	body.add_to_group("hard_footstep")


static func _wall(parent: Node3D, center: Vector3, run: Vector3, length: float) -> void:
	var size := Vector3(length, WALL_HEIGHT, WALL_WIDTH) if run.x != 0 else Vector3(WALL_WIDTH, WALL_HEIGHT, length)
	var visual := _box(parent, center + Vector3.UP * WALL_HEIGHT * 0.5, size, STONE)
	_solid(visual, Vector3.ZERO, size)
	FaneArt.dress_wall(visual, size, STONE)


static func _gate(parent: Node3D, gate_name: String, point: Vector3, axis: Vector3) -> Node3D:
	var frame := Node3D.new()
	frame.name = gate_name
	frame.position = Vector3(point.x, 0, point.z)
	frame.rotation.y = PI * 0.5 if axis.x != 0 else 0.0
	parent.add_child(frame)
	for side: float in [-1.0, 1.0]:
		var x := side * OPENING * 0.5
		_box(frame, Vector3(x, 1.18, 0), Vector3(0.32, 2.36, 0.5), STONE, FaneArt.SLUICE_STONE)
		_box(frame, Vector3(x, 1.95, 0), Vector3(0.39, 0.19, 0.56), BRASS)
	_box(frame, Vector3(0, 2.38, 0), Vector3(OPENING + 0.45, 0.25, 0.54), STONE, FaneArt.SLUICE_STONE)
	var leaf := Node3D.new()
	leaf.name = "Bars"
	frame.add_child(leaf)
	for index in 8:
		_box(leaf, Vector3(-1.54 + index * 0.44, 1.10, 0), Vector3(0.11, 2.2, 0.15), IRON)
	for height in [0.30, 1.46, 2.13]:
		_box(leaf, Vector3(0, height, 0), Vector3(OPENING, 0.14, 0.16), IRON)
	var body := _solid(leaf, Vector3.UP * (GATE_HEIGHT * 0.5), Vector3(OPENING, GATE_HEIGHT, 0.28))
	body.name = "Barrier"
	return frame


static func _set_gate(frame: Node3D, open: bool) -> void:
	var leaf := frame.get_node("Bars") as Node3D
	var shape := leaf.get_node("Barrier/BoxCollision") as CollisionShape3D
	leaf.visible = not open
	if shape.is_inside_tree():
		shape.set_deferred("disabled", open)
	else:
		shape.disabled = open


static func _build_stair(parent: Node3D) -> void:
	for index in 5:
		var height := 0.10 + index * 0.15
		_box(parent, Vector3(0, height * 0.5, 3.7 + index * 0.36),
			Vector3(2.68, height, 0.35), STONE.lightened(index * 0.07), FaneArt.SLUICE_STONE)
	_sign(parent, "StairSign", Vector3(0, 1.85, 5.07), "TO THE STONE CIRCLE", 24)
	_light(parent, Vector3(0, 2.7, 4.4), Color("ffe8bc"), 1.65, 8.5)


static func _counterweight(parent: Node3D, socket: Vector3) -> void:
	var floor := Vector3(socket.x, 0, socket.z)
	var pedestal := _box(parent, floor + Vector3.UP * 0.43, Vector3(0.78, 0.86, 0.58), STONE, FaneArt.SLUICE_STONE)
	_solid(pedestal, Vector3.ZERO, Vector3(0.78, 0.86, 0.58))
	_box(parent, floor + Vector3.UP * 0.14, Vector3(1.16, 0.28, 0.9), STONE, FaneArt.SLUICE_STONE)
	var wheel := EvidenceProps._torus(parent, floor + Vector3(0, 0.94, 0.08), 0.28, 0.37, BRASS)
	wheel.rotation.x = PI * 0.5
	for angle in [-PI * 0.25, PI * 0.25]:
		var spoke := _box(parent, floor + Vector3(0, 0.94, 0.08), Vector3(0.58, 0.07, 0.09), BRASS)
		spoke.rotation.z = angle
	_box(parent, floor + Vector3(-0.54, 0.32, 0.1), Vector3(0.28, 0.46, 0.27), IRON)
	_lantern(parent, floor + Vector3(0.82, 0, -0.5), Color("ffc988"), 0.95)


static func _burial_chamber(parent: Node3D, center: Vector3, return_direction: Vector3) -> void:
	_tomb(parent, _burial_tomb_position(center, return_direction), 0.90)
	for x in [-2.8, 2.8]:
		_lantern(parent, center + Vector3(x, 0, 2.55), Color("ffc684"), 0.85)


static func _burial_tomb_position(center: Vector3, return_direction: Vector3) -> Vector3:
	return center - return_direction * 2.3 + Vector3.FORWARD * 2.8


static func _ossuary(parent: Node3D, center: Vector3) -> void:
	for x in [-2.08, 2.08]:
		_tomb(parent, center + Vector3(x, 0, 1.65))
	var inscription := center + Vector3(0, 0, -2.68)
	_box(parent, inscription + Vector3.UP * 0.50, Vector3(1.72, 1.0, 0.44), STONE, FaneArt.SLUICE_STONE)
	_box(parent, inscription + Vector3(0, 0.82, 0.23), Vector3(0.94, 0.035, 0.035), BRASS)
	for x in [-0.26, 0.26]:
		_box(parent, inscription + Vector3(x, 0.65, 0.23), Vector3(0.22, 0.045, 0.035), BRASS)
	_lantern(parent, center + Vector3(1.32, 0, -2.68), Color("f0c591"), 0.72)


static func _tomb(parent: Node3D, point: Vector3, cap_width: float = 0.67) -> void:
	var tomb := _box(parent, point + Vector3.UP * 0.24, Vector3(1.2, 0.48, 2.15), STONE.darkened(0.22), FaneArt.SLUICE_STONE)
	_solid(tomb, Vector3.ZERO, Vector3(1.2, 0.48, 2.15))
	_box(parent, point + Vector3.UP * 0.54, Vector3(1.35, 0.16, 2.25), STONE, FaneArt.SLUICE_STONE)
	_box(parent, point + Vector3.UP * 0.64, Vector3(cap_width, 0.08, 1.75), STONE.darkened(0.12))


static func _lantern(parent: Node3D, point: Vector3, color: Color, energy: float) -> void:
	_box(parent, point + Vector3.UP * 0.22, Vector3(0.43, 0.44, 0.43), IRON)
	var ember := _box(parent, point + Vector3.UP * 0.51, Vector3(0.21, 0.18, 0.2), color)
	ember.material_override = EvidenceProps.unlit(color)
	ember.rotation.y = PI * 0.25
	_light(parent, point + Vector3.UP * 2.1, color, energy, 8.0)


static func _light(parent: Node3D, point: Vector3, color: Color, energy: float, radius: float) -> void:
	var light := OmniLight3D.new()
	light.position = point
	light.light_color = color
	light.light_energy = energy
	light.omni_range = radius
	light.omni_attenuation = 1.5
	parent.add_child(light)


static func _sign(parent: Node3D, sign_name: String, point: Vector3, caption: String, size: int) -> Label3D:
	var label := Label3D.new()
	label.name = sign_name
	label.position = point
	label.text = caption
	label.font_size = size
	label.pixel_size = 0.012
	label.outline_size = 6
	label.modulate = Color("ebd9af")
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.visibility_range_end = 24.0
	parent.add_child(label)
	return label


static func _target(parent: Node3D, point: Vector3, id: String, title: String, radius: float = 0.85) -> Area3D:
	var target := Area3D.new()
	target.name = id.capitalize() + "Target"
	target.position = point
	target.collision_layer = 8
	target.collision_mask = 0
	target.monitoring = false
	target.set_meta("interaction", {"kind": "split_crown", "id": "split_crown/" + id, "title": title})
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	var collision := CollisionShape3D.new()
	collision.shape = sphere
	target.add_child(collision)
	parent.add_child(target)
	return target


static func _box(parent: Node3D, point: Vector3, size: Vector3, color: Color, texture: Texture2D = null) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var visual := MeshInstance3D.new()
	visual.position = point
	visual.mesh = mesh
	var key := [color, texture]
	if not materials.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.albedo_texture = texture
		material.roughness = 0.88
		material.uv1_triplanar = texture != null
		material.uv1_scale = Vector3.ONE * 0.55
		materials[key] = material
	visual.material_override = materials[key]
	parent.add_child(visual)
	return visual


static func _solid(parent: Node3D, point: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = point
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.name = "BoxCollision"
	collision.shape = shape
	body.add_child(collision)
	parent.add_child(body)
	return body
