extends SceneTree

const Scenery = preload("res://src/world/campaign_scenery.gd")

class Coast extends RefCounted:
	func coast_weight(x: float, z: float) -> float:
		return 1.0 if x > 122.0 and z > 146.0 else 0.0

class TerrainFixture extends Node3D:
	const CHUNK_SIZE = 128.0
	var seed = "00000001"
	var origin_chunk_x = 0
	var origin_chunk_z = 0
	var coastal_plan: RefCounted
	var campaign_coast = Coast.new()
	var district_attachment = RefCounted.new()

	func _global_x(x: float) -> float:
		return float(origin_chunk_x) * CHUNK_SIZE + x

	func _global_z(z: float) -> float:
		return float(origin_chunk_z) * CHUNK_SIZE + z

	func height_at(x: float, z: float) -> float:
		return 7.0 + sin(_global_x(x) * 0.02) + sin(_global_z(z) * 0.03)

	func woodland_at(_x: float, _z: float) -> float:
		return 0.65

	func region_index(_x: float, _z: float) -> int:
		return 0

	func _town_centres(_x: float) -> Array:
		return []

	func river_wetland_at(x: float, _z: float) -> float:
		return 1.0 - smoothstep(8.0, 21.0, absf(_global_x(x) - 63.0))

	func reserved(point: Vector3, margin: float) -> bool:
		return absf(_global_x(point.x) - 32.0) <= 8.0 + margin

var checks := 0
var failures: Array[String] = []

func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)
		printerr("FAIL · " + label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	Scenery._load_nature()
	var terrain := TerrainFixture.new()
	var block := Vector2i(0, 1)
	var start := Vector2(block) * terrain.CHUNK_SIZE
	var sample := Scenery._landscape_accents(terrain, block, start, terrain.reserved)
	check(sample.stones.size() >= 3 and sample.stones.size() <= 24 and sample.stones.size() == sample.tints.size(),
		"seeded outcrops are clustered and bounded")
	check(sample.reeds.size() >= 4 and sample.reeds.size() <= Scenery.REED_BUDGET,
		"reed clumps have a separate visual budget")
	for stone: Transform3D in sample.stones:
		var point := stone.origin
		var radius := Vector2(stone.basis.x.length(), stone.basis.z.length()).length() * Scenery.nature_meshes[3].get_aabb().size.x * 0.55
		check(not terrain.reserved(point, radius) and terrain.river_wetland_at(point.x, point.z) <= 0.28,
			"outcrop extent respects reserved routes and wetland")
		check(point.x > start.x and point.x < start.x + 128.0 and point.z > start.y and point.z < start.y + 128.0,
			"outcrop piece stays within its global chunk")
	for reed: Transform3D in sample.reeds:
		check(not terrain.reserved(reed.origin, 0.5) and terrain.river_wetland_at(reed.origin.x, reed.origin.z) >= 0.35,
			"reed clump stays on an eligible bank")
	var repeated := Scenery._landscape_accents(terrain, block, start, terrain.reserved)
	check(repeated.stones == sample.stones and repeated.reeds == sample.reeds and repeated.tints == sample.tints,
		"repeated generation produces the same forms and tints")
	terrain.seed = "00000002"
	var varied := Scenery._landscape_accents(terrain, block, start, terrain.reserved)
	check(varied.stones != sample.stones and varied.reeds != sample.reeds,
		"another seed changes outcrops and reeds")
	terrain.seed = "00000001"
	terrain.origin_chunk_x = 1
	terrain.origin_chunk_z = -1
	var rebased := Scenery._landscape_accents(terrain, block - Vector2i(1, -1), start - Vector2(128.0, -128.0), terrain.reserved)
	check(rebased.stones.size() == sample.stones.size() and rebased.reeds.size() == sample.reeds.size()
		and rebased.tints == sample.tints, "floating-origin changes preserve counts and colour")
	for layer: String in ["stones", "reeds"]:
		for index in mini(rebased[layer].size(), sample[layer].size()):
			var original: Transform3D = sample[layer][index]
			var shifted: Transform3D = rebased[layer][index]
			shifted.origin += Vector3(128.0, 0.0, -128.0)
			check(shifted.is_equal_approx(original), "floating origin preserves world-space " + layer)
	terrain.origin_chunk_x = 0
	terrain.origin_chunk_z = 0
	terrain.district_attachment = null
	terrain.campaign_coast = null
	var legacy := Node3D.new()
	Scenery.build(terrain, legacy, block, start, terrain.reserved)
	check(legacy.get_node_or_null("LandscapeOutcrops") == null and legacy.get_node_or_null("LandscapeReeds") == null,
		"legacy and standalone terrain keep the original dressing")
	legacy.free()
	terrain.campaign_coast = Coast.new()
	terrain.district_attachment = RefCounted.new()
	var decorated := Node3D.new()
	Scenery.build(terrain, decorated, block, start, terrain.reserved)
	var outcrops: MultiMeshInstance3D = decorated.get_node_or_null("LandscapeOutcrops")
	var reeds: MultiMeshInstance3D = decorated.get_node_or_null("LandscapeReeds")
	check(outcrops != null and outcrops.multimesh.use_colors and outcrops.multimesh.instance_count == sample.stones.size(),
		"one colour-instanced batch draws the outcrops")
	check(reeds != null and reeds.multimesh.mesh == Scenery.reed_mesh and reeds.multimesh.instance_count == sample.reeds.size(),
		"one batch draws the shared reed mesh")
	check(decorated.find_children("*", "CollisionObject3D", true, false).is_empty(),
		"scenic additions do not add route-blocking physics")
	decorated.free()
	terrain.free()
	print("SCENIC_DRESSING_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
