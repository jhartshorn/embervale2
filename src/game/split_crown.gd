extends RefCounted
## The saved location uses absolute campaign metres. Interior poses are local.

const ID := "split_crown"
const TITLE := "Split Crown"
const LEGACY_VERSION := 1
const VERSION := 2
const Generator = preload("res://src/world/generator.gd")

# Saved names depend on this vocabulary and the dedicated draw stream.
const NAME_STREAM := "stone-circle-name-v1"
const DESCRIPTORS := ["Ashen", "Broken", "Dusk", "Grey", "Lichen", "Mourning",
	"Riven", "Silent", "Slate", "Veiled", "Weathered", "Windworn"]
const FORMS := ["Barrow", "Cairn", "Circle", "Crown", "Stones", "Vault"]


static func generated_name(layout_seed: String) -> String:
	var descriptor := (Generator.draw(layout_seed, NAME_STREAM, "descriptor") >> 16) % DESCRIPTORS.size()
	var form := (Generator.draw(layout_seed, NAME_STREAM, "form") >> 16) % FORMS.size()
	return "%s %s" % [DESCRIPTORS[descriptor], FORMS[form]]


static func site_name(saved: Dictionary) -> String:
	return saved.get("name", TITLE)


static func record(site: Dictionary, arrival: Vector3) -> Dictionary:
	var point: Vector2 = site.position
	var trail: Vector2 = site.get("trail", point)
	var saved := {
		"version": site.get("version", VERSION), "position": [point.x, point.y], "trail": [trail.x, trail.y],
		"yaw": site.yaw, "layout_seed": site.layout_seed,
		"return_position": [arrival.x, arrival.y, arrival.z],
		"practice_open": false, "shortcut_open": false, "ossuary_read": false,
	}
	if saved.version == VERSION:
		saved.name = site.get("name", generated_name(site.layout_seed))
	return saved


static func site(saved: Dictionary) -> Dictionary:
	if saved.is_empty(): return {}
	return {
		"id": ID, "version": int(saved.version), "name": site_name(saved),
		"position": Vector2(saved.position[0], saved.position[1]),
		"trail": Vector2(saved.trail[0], saved.trail[1]),
		"yaw": float(saved.yaw), "layout_seed": saved.layout_seed,
	}


static func valid(saved: Variant) -> bool:
	if not saved is Dictionary: return false
	var version: Variant = saved.get("version")
	if not _number(version, VERSION) or (version != LEGACY_VERSION and version != VERSION): return false
	var seed: Variant = saved.get("layout_seed")
	if not seed is String or seed.is_empty() or seed != Generator.canonical_seed(seed): return false
	var expected_name := generated_name(seed) if version == VERSION else TITLE
	var name: Variant = saved.get("name", TITLE if version == LEGACY_VERSION else null)
	if not name is String or name != expected_name: return false
	if not _number(saved.get("yaw"), TAU): return false
	if not _coordinates(saved.get("position"), 2) or not _coordinates(saved.get("trail"), 2): return false
	if not _coordinates(saved.get("return_position"), 3): return false
	var landing := Vector2(saved.return_position[0], saved.return_position[2])
	var centre := Vector2(saved.position[0], saved.position[1])
	if landing.distance_to(centre) > 12.0 or absf(saved.return_position[1]) > 100.0: return false
	for flag in ["practice_open", "shortcut_open", "ossuary_read"]:
		if not saved.get(flag) is bool: return false
	return not saved.shortcut_open or saved.practice_open


static func _coordinates(value: Variant, count: int) -> bool:
	if not value is Array or value.size() != count: return false
	for coordinate in value:
		if not _number(coordinate, 8192.0): return false
	return true


static func _number(value: Variant, limit: float) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and absf(float(value)) <= limit
