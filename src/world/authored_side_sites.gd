extends Node3D

const Art := preload("res://src/world/authored_settlement_art.gd")
const SideQuests := preload("res://src/game/authored_side_quests.gd")
const CoastalPlan := preload("res://src/world/coastal_plan.gd")

const LOAD_RADIUS := 112.0
const RELEASE_RADIUS := 156.0
const SAMPLE_SPACING := float(CoastalPlan.TERRAIN_SAMPLE_SPACING)
const WOOD := Color("55503d")
const SAND := Color("b39369")
const ROCK := Color("6b6d63")
const IRON := Color("474f4d")
const COPPER := Color("bd8259")
const CLOTH := Color("bcc097")
const ROPE := Color("a79665")
const TEAL := Color("6caaa0")

# Each offset is measured from an atlas landmark. Set pieces stay small and
# outside the critical path. The current task names the same objects as their signs.
const PROPS := {
	"side_saltfen_socket": ["saltfen_causeway", Vector2(8, -4), "High-water cleat"],
	"side_saltfen_pin": ["saltfen_causeway", Vector2(18, -9), "Ferryman’s reed rack"],
	"side_larch_scar": ["larchglass_grove", Vector2(7, -6), "Fresh-cut larch"],
	"side_larch_witness": ["larchglass_grove", Vector2(13, 3), "Resin-marked larch"],
	"side_larch_public": ["larchglass_grove", Vector2(8, 13), "Public cairn"],
	"side_larch_quiet": ["larchglass_grove", Vector2(20, 13), "Covered tally"],
	"side_bellwether_crank": ["bellwether", Vector2(7, 7), "Iron-pennant crank"],
	"side_bellwether_bracket": ["bellwether", Vector2(-4, 7), "Bell carriage"],
	"side_bellwether_rope": ["bellwether", Vector2(-9, -1), "Shelter pull post"],
	"side_sundial_chart": ["broken_sundial", Vector2(1, 5), "Firing chart"],
	"side_sundial_morning": ["broken_sundial", Vector2(11, 4), "Morning socket"],
	"side_sundial_evening": ["broken_sundial", Vector2(-6, 5), "Evening socket"],
	"side_stillmere_hook": ["stillmere_outlook", Vector2(-8, 6), "Old drying hook"],
	"side_stillmere_weight": ["stillmere_outlook", Vector2(-7, 17), "Old drying net"],
	"side_headworks_register": ["headworks", Vector2(7, 23), "Watch register turnout"],
	"side_highwater_memorial": ["highwater", Vector2(9, 3), "Watch memorial"],
	"reedharbor_net_mended": ["reedharbor", Vector2(16, 9.0), ""],
	"dunewatch_copper_banner": ["dunewatch", Vector2(8, -7.5), ""],
}

var geography: RefCounted
var _record := {}
var _catalogue := {}
var _active := {}


func _ready() -> void:
	var landmarks := {}
	for landmark: Dictionary in geography.landmarks():
		landmarks[landmark.id] = landmark.point
	for id: String in PROPS:
		var spec: Array = PROPS[id]
		var point: Vector2 = landmarks[spec[0]] + spec[1]
		_catalogue[id] = point


func set_state(record: Dictionary) -> void:
	_record = record
	for id: String in _active.keys():
		var entry: Dictionary = _active[id]
		var appearance := _appearance(id)
		if appearance != entry.appearance:
			_unmount(id)
			_mount(id, appearance)
		else:
			entry.sign.visible = not SideQuests.target(_record, id).is_empty()


func update_nearby(point: Vector2, immediate: bool = false) -> void:
	for id: String in _active.keys():
		var centre: Vector2 = _catalogue[id]
		if centre.distance_squared_to(point) > RELEASE_RADIUS * RELEASE_RADIUS:
			_unmount(id)
	# At most a few static pieces are built per stream update. Checkpoint
	# spawns can mount the whole cluster before the player leaves the road.
	var count := 0
	for id: String in _catalogue:
		if _active.has(id): continue
		var centre: Vector2 = _catalogue[id]
		if centre.distance_squared_to(point) > LOAD_RADIUS * LOAD_RADIUS: continue
		_mount(id, _appearance(id))
		count += 1
		if not immediate and count == 2: break


func targets() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id: String in _active:
		var contact := target(id)
		if not contact.is_empty(): result.append(contact)
	return result


func target(id: String) -> Dictionary:
	if not _active.has(id): return {}
	var contact := SideQuests.target(_record, id)
	if contact.is_empty(): return {}
	var site: Node3D = _active[id].node
	contact.position = site.to_global(Vector3(0, 0.12, 0.0))
	return contact


func _mount(id: String, appearance: int) -> void:
	var point: Vector2 = _catalogue[id]
	var site := Node3D.new()
	site.name = id.to_pascal_case()
	site.position = _ground(point)
	var art := Art.new(site)
	_build_prop(id, art, appearance)
	art.finish()
	var sign := Label3D.new()
	sign.position = Vector3.UP * 1.65
	sign.text = PROPS[id][2]
	sign.font_size = 30
	sign.pixel_size = 0.019
	sign.outline_size = 6
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.modulate = Color("deede0")
	# Culling uses camera distance. The outdoor camera sits roughly 25 m
	# above and behind the player before the player approaches the object.
	sign.visibility_range_end = 39.0
	sign.visible = not SideQuests.target(_record, id).is_empty()
	site.add_child(sign)
	add_child(site)
	_active[id] = {"node": site, "sign": sign, "appearance": appearance}


func _unmount(id: String) -> void:
	var site: Node3D = _active[id].node
	remove_child(site)
	site.queue_free()
	_active.erase(id)


func _appearance(id: String) -> int:
	match id:
		"side_saltfen_socket": return int(SideQuests.step(_record, "missing_rung") >= 4)
		"side_saltfen_pin": return int(SideQuests.step(_record, "missing_rung") >= 3)
		"side_larch_public":
			return int(SideQuests.result(_record, "living_boundary") == "public")
		"side_larch_quiet":
			return int(SideQuests.result(_record, "living_boundary") == "quiet")
		"side_bellwether_crank", "side_bellwether_bracket", "side_bellwether_rope":
			return maxi(SideQuests.step(_record, "wind_holds") - 2, 0)
		"side_sundial_morning": return int(SideQuests.step(_record, "cold_shift") >= 3)
		"dunewatch_copper_banner": return int(SideQuests.result(_record, "cold_shift") == "done")
		"side_stillmere_weight": return int(SideQuests.step(_record, "knot_at_outlook") >= 3)
		"reedharbor_net_mended": return int(SideQuests.result(_record, "knot_at_outlook") == "done")
		"side_highwater_memorial":
			return int(SideQuests.result(_record, "high_road_voices") == "done")
	return 0


func _build_prop(id: String, art: Art, appearance: int) -> void:
	match id:
		"side_saltfen_socket":
			art.box(Vector3(0, 0.65, 0), Vector3(0.35, 1.44, 0.37), WOOD)
			for y in [0.35, 0.78, 1.12]:
				art.box(Vector3(0, y, 0.19), Vector3(0.31, 0.03, 0.02), CLOTH)
			art.box(Vector3(0, 1.29, -0.02), Vector3(0.39, 0.18, 0.40), IRON)
			if appearance > 0:
				art.box(Vector3(-0.02, 1.30, 0.11), Vector3(0.84, 0.09, 0.10), COPPER)
			var tether_height := 1.30 if appearance > 0 else 0.39
			art.box(Vector3(0.44, tether_height - 0.11, 0.05), Vector3(1.0, 0.07, 0.07), ROPE,
				Basis(Vector3.FORWARD, -0.38))
		"side_saltfen_pin":
			art.box(Vector3(0, 0.27, 0), Vector3(0.98, 0.09, 0.62), WOOD)
			for x in [-0.44, 0.44]:
				art.box(Vector3(x, 0.23, 0), Vector3(0.08, 0.52, 0.62), WOOD)
			for n in 9:
				art.box(Vector3(0, 0.33, (n - 4.0) * 0.043), Vector3(0.82, 0.03, 0.033), ROPE)
			if appearance == 0:
				art.box(Vector3(0, 0.39, 0), Vector3(0.42, 0.085, 0.09), COPPER,
					Basis(Vector3.UP, -0.42))
		"side_larch_scar", "side_larch_witness":
			var old := id == "side_larch_witness"
			art.box(Vector3(0, 0.87, 0), Vector3(0.58, 1.85, 0.59), WOOD,
				Basis(Vector3.UP, -0.05))
			art.box(Vector3(-0.22, 1.26, 0), Vector3(0.16, 0.87, 0.17), WOOD,
				Basis(Vector3.FORWARD, 0.60))
			art.box(Vector3(0.23, 1.05, 0), Vector3(0.19, 0.75, 0.19), ROCK,
				Basis(Vector3.FORWARD, -0.63))
			art.box(Vector3(0.0, 1.21, 0.295), Vector3(0.25, 0.29, 0.03), COPPER if old else CLOTH,
				Basis(Vector3.FORWARD, -0.16))
			if old:
				art.box(Vector3(0.0, 1.04, 0.334), Vector3(0.10, 0.10, 0.08), TEAL)
		"side_larch_public", "side_larch_quiet":
			var tall := id == "side_larch_public"
			for n in 3:
				art.box(Vector3(0, 0.12 + n * 0.23, 0),
					Vector3(0.91 - n * 0.14, 0.24, 0.67 - n * 0.12), ROCK,
					Basis(Vector3.UP, 0.18 * n))
			if tall:
				art.box(Vector3(0, 0.85, 0.02), Vector3(0.13, 0.44, 0.11), WOOD)
				if appearance > 0:
					art.box(Vector3(0, 1.00, 0.09), Vector3(0.29, 0.36, 0.045), TEAL)
			else:
				art.box(Vector3(0, 0.74, 0.02), Vector3(0.69, 0.15, 0.58), IRON)
				if appearance > 0:
					art.box(Vector3(0.11, 0.64, 0.314), Vector3(0.22, 0.12, 0.044), TEAL)
		"side_bellwether_crank":
			art.box(Vector3(0, 0.72, 0), Vector3(0.20, 1.56, 0.20), WOOD)
			art.box(Vector3(0.23, 1.46, 0), Vector3(0.36, 0.17, 0.05), IRON)
			var grip := Basis(Vector3.FORWARD, -0.45 if appearance > 0 else 0.72)
			art.box(Vector3(0.14, 0.71, 0.145), Vector3(0.47, 0.067, 0.08), COPPER, grip)
			art.box(Vector3(0.17, 0.74, 0.19), Vector3(0.11, 0.10, 0.21), IRON)
		"side_bellwether_bracket":
			for x in [-0.66, 0.66]:
				art.box(Vector3(x, 0.85, 0), Vector3(0.13, 1.78, 0.18), WOOD)
			art.box(Vector3(0, 1.71, 0), Vector3(1.52, 0.13, 0.19), WOOD)
			var height := 1.35 if appearance in [0, 3] else 0.71
			art.box(Vector3(0, height, 0), Vector3(0.47, 0.25, 0.45), COPPER)
			art.box(Vector3(0, height - 0.14, 0), Vector3(0.62, 0.08, 0.56), COPPER)
			if appearance >= 2:
				art.box(Vector3(0.04, height - 0.24, 0.01), Vector3(0.11, 0.25, 0.11), IRON,
					Basis(Vector3.FORWARD, 0.19))
		"side_bellwether_rope":
			art.box(Vector3(0, 0.51, 0), Vector3(0.15, 1.22, 0.19), WOOD)
			art.box(Vector3(0.30, 0.96, 0), Vector3(0.56, 0.08, 0.10), IRON)
			var pitch := 0.0 if appearance == 3 else 0.16
			art.box(Vector3(0.49, 0.65, 0.03), Vector3(0.055, 0.61, 0.05), ROPE,
				Basis(Vector3.FORWARD, pitch))
		"side_sundial_chart":
			art.box(Vector3(0, 0.40, 0), Vector3(0.91, 0.83, 0.61), ROCK)
			var slope := Basis(Vector3.RIGHT, 0.28)
			art.box(Vector3(0, 0.84, 0), Vector3(0.96, 0.12, 0.64), SAND, slope)
			_arrow(art, Vector3(0.03, 0.924, 0.12), 0.74, -0.34)
			_arrow(art, Vector3(0.03, 0.91, -0.09), 0.40, 2.71)
		"side_sundial_morning", "side_sundial_evening":
			art.box(Vector3(0, 0.14, 0), Vector3(1.25, 0.31, 1.12), ROCK)
			art.box(Vector3(-0.26, 0.35, 0), Vector3(0.42, 0.18, 0.41), SAND)
			art.box(Vector3(0.26, 0.35, 0), Vector3(0.42, 0.18, 0.41), SAND)
			if appearance > 0:
				art.box(Vector3(0.0, 0.68, 0), Vector3(0.13, 0.68, 0.54), COPPER,
					Basis(Vector3.RIGHT, 0.41))
		"side_stillmere_hook":
			art.box(Vector3(0, 0.51, 0), Vector3(0.38, 1.16, 0.32), ROCK)
			art.box(Vector3(0.22, 1.04, 0), Vector3(0.47, 0.09, 0.09), IRON)
			art.box(Vector3(0.46, 0.98, 0), Vector3(0.085, 0.19, 0.095), IRON)
			_net(art, Vector3(0.28, 0.75, 0.07), 0.53, 0.62)
		"side_stillmere_weight":
			for n in 3:
				art.box(Vector3((n - 1.0) * 0.54, 0.18, 0), Vector3(0.52, 0.39, 0.65), ROCK,
					Basis(Vector3.UP, n * 0.28))
			_net(art, Vector3(0.05, 0.22, 0.35), 1.15, 0.35)
			if appearance == 0: _net_weight(art, Vector3(0.32, 0.29, 0.36))
		"reedharbor_net_mended":
			if appearance > 0: _net_weight(art, Vector3(0.0, 1.65, 0.0))
		"side_headworks_register":
			for x in [-0.57, 0.57]:
				art.box(Vector3(x, 0.54, 0.0), Vector3(0.15, 1.12, 0.16), WOOD)
			art.box(Vector3(0, 1.03, 0), Vector3(1.42, 0.09, 0.86), IRON,
				Basis(Vector3.RIGHT, 0.23))
			art.box(Vector3(0, 0.98, 0.38), Vector3(0.55, 0.09, 0.30), IRON)
			for x in [-0.15, 0.15]:
				art.box(Vector3(x, 1.05, 0.38), Vector3(0.27, 0.025, 0.25), CLOTH,
					Basis(Vector3.RIGHT, 0.13))
		"side_highwater_memorial":
			art.box(Vector3(0, 0.15, 0), Vector3(1.13, 0.35, 0.74), ROCK)
			art.box(Vector3(0, 0.70, 0), Vector3(0.81, 1.2, 0.49), IRON)
			art.box(Vector3(0, 1.32, 0), Vector3(0.86, 0.15, 0.51), ROCK)
			for n in 3:
				art.box(Vector3(0, 0.68 + n * 0.19, 0.25), Vector3(0.65, 0.13, 0.05),
					COPPER if appearance > 0 else ROCK)
		"dunewatch_copper_banner":
			if appearance == 0: return
			art.box(Vector3(0, 1.0, 0), Vector3(0.11, 2.1, 0.11), WOOD)
			art.box(Vector3(0.36, 1.71, 0), Vector3(0.65, 0.43, 0.049), COPPER)


func _arrow(art: Art, at: Vector3, length: float, angle: float) -> void:
	var direction := Basis(Vector3.UP, angle)
	art.box(at, Vector3(length, 0.025, 0.048), IRON, direction)
	for sign in [-1, 1]:
		var bar := direction.rotated(Vector3.UP, sign * 0.59)
		art.box(at + direction * Vector3(length * 0.5 - 0.068, 0, sign * 0.057),
			Vector3(0.18, 0.025, 0.045), IRON, bar)


func _net(art: Art, at: Vector3, width: float, height: float) -> void:
	for n in 6:
		art.box(at + Vector3((n / 5.0 - 0.5) * width, 0, 0), Vector3(0.027, height, 0.03),
			ROPE, Basis(Vector3.FORWARD, 0.17))
	for n in 4:
		art.box(at + Vector3(0, (n / 3.0 - 0.5) * height, 0), Vector3(width, 0.027, 0.028), ROPE)


func _net_weight(art: Art, at: Vector3) -> void:
	art.box(at, Vector3(0.33, 0.19, 0.072), COPPER, Basis(Vector3.FORWARD, 0.09))
	for x in [-0.09, 0.0, 0.09]:
		art.box(at + Vector3(x, 0.009, 0.044), Vector3(0.047, 0.06, 0.021), IRON)


func _ground(point: Vector2) -> Vector3:
	# Use the same diagonals and sample spacing as surface collision.
	var corner := (point / SAMPLE_SPACING).floor() * SAMPLE_SPACING
	var fraction := (point - corner) / SAMPLE_SPACING
	var east: float = geography.height_at(corner.x + SAMPLE_SPACING, corner.y)
	var south: float = geography.height_at(corner.x, corner.y + SAMPLE_SPACING)
	var y: float
	if fraction.x + fraction.y <= 1.0:
		var nw: float = geography.height_at(corner.x, corner.y)
		y = nw * (1.0 - fraction.x - fraction.y) + east * fraction.x + south * fraction.y
	else:
		var se: float = geography.height_at(corner.x + SAMPLE_SPACING, corner.y + SAMPLE_SPACING)
		y = se * (fraction.x + fraction.y - 1.0) + east * (1.0 - fraction.y) + south * (1.0 - fraction.x)
	return Vector3(point.x, y, point.y)
